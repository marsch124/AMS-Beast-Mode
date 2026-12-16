import Foundation

/// The app's own little sounds, made from plain notes (no sound files), 0.6.4.
/// `beep`: one short high note after each shout, so you know the voice is done.
/// `happy`: a rising C-E-G-C when the whole list is done.
/// `confirm` (0.7): a soft low note when a voice command was heard.
public enum Tones {
    public struct Note: Equatable { public let hz: Double; public let seconds: Double }

    public static let beep: [Note] = [Note(hz: 1318.5, seconds: 0.12)]
    public static let happy: [Note] = [
        Note(hz: 523.25, seconds: 0.13), Note(hz: 659.25, seconds: 0.13),
        Note(hz: 783.99, seconds: 0.13), Note(hz: 1046.5, seconds: 0.45),
    ]

    /// 0.7: the short, soft, low note that answers a voice command (lower and quieter than the beep).
    public static let confirm: [Note] = [Note(hz: 784, seconds: 0.08)]

    public static func seconds(_ notes: [Note]) -> Double { notes.reduce(0) { $0 + $1.seconds } }

    /// A 16-bit mono WAV. Each note fades in and out briefly so it never clicks.
    public static func wav(_ notes: [Note], sampleRate: Int = 44_100, volume: Double = 0.5) -> Data {
        var samples: [Int16] = []
        for n in notes {
            let count = Int(n.seconds * Double(sampleRate))
            let fade = max(1, min(count / 4, sampleRate / 100))
            for i in 0..<count {
                let edge = min(Double(min(i, count - 1 - i)) / Double(fade), 1)
                let s = sin(2 * .pi * n.hz * Double(i) / Double(sampleRate)) * volume * edge
                samples.append(Int16(s * Double(Int16.max)))
            }
        }
        return wav(samples: samples, sampleRate: sampleRate)
    }

    /// 0.7: wraps ready-made 16-bit mono samples in a WAV (also used by `BackSounds`).
    public static func wav(samples: [Int16], sampleRate: Int) -> Data {
        var d = Data()
        d.reserveCapacity(44 + samples.count * 2)
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); put(36 + bytes)
        d.append(contentsOf: Array("WAVEfmt ".utf8)); put(UInt32(16)); put(UInt16(1)); put(UInt16(1))
        put(UInt32(sampleRate)); put(UInt32(sampleRate * 2)); put(UInt16(2)); put(UInt16(16))
        d.append(contentsOf: Array("data".utf8)); put(bytes)
        samples.withUnsafeBufferPointer { b in
            for s in b { put(s) }
        }
        return d
    }
}
