import Foundation

/// Finds a double nod in the head's tilt, as AirPods report it: the head dips and comes back, twice, quickly.
/// Plain arithmetic on (time, tilt) so it can be tested with invented numbers. Tilt is in radians.
public struct NodDetector: Sendable {
    /// How far the head must dip to count: about 9 degrees.
    public var dip = 0.16
    /// A nod takes between these many seconds, from leaving the rest position to being back.
    public var shortest = 0.10
    public var longest = 0.80
    /// The second nod must end within this long after the first one ended.
    public var pairWithin = 1.4
    /// After a double nod, nothing counts for this long (so one double nod ticks one task).
    public var rest = 2.5

    private var level: Double?          // where the head rests (follows slowly)
    private var dipStart: Double?       // when the head left the rest position
    private var dipSign = 0.0
    private var deepest = 0.0
    private var lastNod: (at: Double, sign: Double)?
    private var quietUntil = -Double.infinity

    public init() {}

    /// Feed one reading. True exactly once when a double nod is complete.
    public mutating func feed(time: Double, tilt: Double) -> Bool {
        guard let rest0 = level else { level = tilt; return false }
        let off = tilt - rest0
        if let start = dipStart {
            if abs(off) > abs(deepest) { deepest = off }
            // Back near the rest position: was that a nod?
            if abs(off) < dip * 0.4 || off * dipSign < 0 {
                let took = time - start
                dipStart = nil
                let wasNod = abs(deepest) >= dip && took >= shortest && took <= longest
                deepest = 0
                guard wasNod, time >= quietUntil else { return false }
                if let last = lastNod, time - last.at <= pairWithin, last.sign == dipSign {
                    lastNod = nil
                    quietUntil = time + rest
                    return true
                }
                lastNod = (time, dipSign)
            } else if time - start > longest {
                // The head stayed there: a new rest position (looking down at the desk), not a nod.
                dipStart = nil; deepest = 0; level = tilt
            }
            return false
        }
        if abs(off) >= dip * 0.5 {
            dipStart = time; dipSign = off < 0 ? -1 : 1; deepest = off
        } else {
            // At rest: follow slow drift.
            level = rest0 + off * 0.05
        }
        return false
    }

    public mutating func reset() { self = NodDetector() }
}
