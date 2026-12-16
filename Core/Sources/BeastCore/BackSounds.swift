import Foundation

/// 0.7 (pick 4): the background sounds of a running list, made from plain sound waves (no sound files).
/// Each is a quiet loop of about ten seconds that plays over and over for as long as the list runs,
/// so it must never click where the end runs into the start, and never be harsh.
/// - rain: gently filtered noise that rises and falls a little; the loop's end is cross-faded into its start.
/// - drums: a low kick on every beat and a light hat between, 100 beats a minute, 16 whole beats.
/// - clock: tick … tock, one a second, 10 seconds.
/// - heartbeat: lub-dub, 60 a minute, 10 whole beats.
public enum BackSounds {
    public static let sampleRate = 22_050
    /// The loudest a loop gets (of full scale): the player's own volume makes it quiet.
    static let peak = 0.6

    /// The loop as a WAV, or nil for "None". Pure: the app keeps the result.
    public static func wav(_ sound: BackSound, sampleRate: Int = BackSounds.sampleRate) -> Data? {
        samples(sound, sampleRate: sampleRate).map { Tones.wav(samples: $0, sampleRate: sampleRate) }
    }

    /// The loop's 16-bit samples, or nil for "None".
    public static func samples(_ sound: BackSound, sampleRate sr: Int = BackSounds.sampleRate) -> [Int16]? {
        let raw: [Double]
        switch sound {
        case .none: return nil
        case .rain: raw = rain(sr)
        case .drums: raw = drums(sr)
        case .clock: raw = clock(sr)
        case .heartbeat: raw = heartbeat(sr)
        }
        let top = raw.reduce(0) { max($0, abs($1)) }
        guard top > 0 else { return nil }
        let scale = peak / top
        return raw.map { Int16(($0 * scale * Double(Int16.max)).rounded()) }
    }

    // MARK: - The four sounds

    /// Filtered noise, 10 s, with a slow rise and fall that repeats exactly once per loop.
    static func rain(_ sr: Int) -> [Double] {
        let length = 10 * sr, fade = sr / 2
        var rng = Noise(seed: 0x5EED_4A11)
        func pole(_ hz: Double) -> Double { 1 - exp(-2 * .pi * hz / Double(sr)) }
        let a1 = pole(1800), a2 = pole(1200), aLow = pole(160)
        var l1 = 0.0, l2 = 0.0, low = 0.0
        var raw = [Double](repeating: 0, count: length + fade)
        for i in 0..<raw.count {
            l1 += a1 * (rng.next() - l1)
            l2 += a2 * (l1 - l2)
            low += aLow * (l2 - low)
            let t = Double(i % length) / Double(length)          // the swell repeats with the loop
            let swell = 0.8 + 0.12 * sin(2 * .pi * t) + 0.08 * sin(2 * .pi * 3 * t + 1)
            raw[i] = (l2 - low) * swell                            // no rumble below ~160 Hz
        }
        // Cross-fade the sound that runs on past the end into the start: the last sample is followed by
        // the very sample that came after it, so there is no seam.
        var out = Array(raw[0..<length])
        for i in 0..<fade {
            let w = Double(i) / Double(fade)
            out[i] = raw[i] * w.squareRoot() + raw[length + i] * (1 - w).squareRoot()
        }
        return out
    }

    /// 100 beats a minute: a soft low kick on every beat (stronger on 1 and 3), a light hat between. 16 beats.
    static func drums(_ sr: Int) -> [Double] {
        let beat = Int(0.6 * Double(sr))
        var out = [Double](repeating: 0, count: 16 * beat)
        var rng = Noise(seed: 0xD2C_0FFE)
        for b in 0..<16 {
            add(&out, at: b * beat, kick(sr, strength: b % 2 == 0 ? 1 : 0.7))
            add(&out, at: b * beat + beat / 2, hat(sr, &rng))
        }
        return out
    }

    /// Tick … tock: a short soft click every second at two pitches. 10 seconds.
    static func clock(_ sr: Int) -> [Double] {
        var out = [Double](repeating: 0, count: 10 * sr)
        for s in 0..<10 { add(&out, at: s * sr, click(sr, hz: s % 2 == 0 ? 2100 : 1600)) }
        return out
    }

    /// Lub-dub, 60 a minute: two short low thumps. 10 beats.
    static func heartbeat(_ sr: Int) -> [Double] {
        var out = [Double](repeating: 0, count: 10 * sr)
        for b in 0..<10 {
            add(&out, at: b * sr, thump(sr, hz: 58, seconds: 0.18, strength: 1))
            add(&out, at: b * sr + Int(0.28 * Double(sr)), thump(sr, hz: 68, seconds: 0.15, strength: 0.75))
        }
        return out
    }

    // MARK: - Pieces

    /// A low kick: the pitch falls from ~120 to 50 Hz and the sound dies away in a quarter second.
    static func kick(_ sr: Int, strength: Double) -> [Double] {
        let n = Int(0.3 * Double(sr)); var phase = 0.0
        return (0..<n).map { i in
            let t = Double(i) / Double(sr)
            phase += 2 * .pi * (50 + 70 * exp(-t / 0.03)) / Double(sr)
            return sin(phase) * exp(-t / 0.09) * edges(i, n, sr) * strength
        }
    }

    /// A light hat: a very short burst of bright noise, much quieter than the kick.
    static func hat(_ sr: Int, _ rng: inout Noise) -> [Double] {
        let n = Int(0.06 * Double(sr)); var last = 0.0
        return (0..<n).map { i in
            let x = rng.next(), bright = x - last; last = x             // only the high part of the noise
            return bright * 0.09 * exp(-Double(i) / Double(sr) / 0.015) * edges(i, n, sr)
        }
    }

    /// A clock's click: a brief note with a softer one an octave and a bit below, gone in 30 ms.
    static func click(_ sr: Int, hz: Double) -> [Double] {
        let n = Int(0.03 * Double(sr))
        return (0..<n).map { i in
            let t = Double(i) / Double(sr)
            return (sin(2 * .pi * hz * t) + 0.5 * sin(2 * .pi * hz * 0.42 * t)) * exp(-t / 0.006) * edges(i, n, sr)
        }
    }

    /// A heart's thump: a low note with its octave (so small speakers can play it), dying away fast.
    static func thump(_ sr: Int, hz: Double, seconds: Double, strength: Double) -> [Double] {
        let n = Int(seconds * Double(sr))
        return (0..<n).map { i in
            let t = Double(i) / Double(sr)
            return (sin(2 * .pi * hz * t) + 0.55 * sin(2 * .pi * 2 * hz * t)) * exp(-t / 0.05) * edges(i, n, sr) * strength
        }
    }

    /// Fades a piece in over 2 ms and out over its last 15 ms, so it never clicks.
    static func edges(_ i: Int, _ n: Int, _ sr: Int) -> Double {
        let inN = max(1, sr / 500), outN = max(1, min(n / 3, sr * 15 / 1000))
        return min(1, Double(i) / Double(inN), Double(n - 1 - i) / Double(outN))
    }

    static func add(_ out: inout [Double], at start: Int, _ piece: [Double]) {
        for (k, v) in piece.enumerated() where start + k < out.count { out[start + k] += v }
    }

    /// The same noise every time (so the loop and its test never change): xorshift, −1…1.
    struct Noise {
        var state: UInt64
        init(seed: UInt64) { state = seed == 0 ? 1 : seed }
        mutating func next() -> Double {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return Double(state >> 11) / Double(1 << 53) * 2 - 1
        }
    }
}
