import Foundation
import CoreMotion
import BeastCore
#if os(iOS)
import AudioToolbox
#else
import AppKit
#endif

/// With AirPods on: a double nod ticks the running task (the owner's wish, 16 Dec 2026).
/// The AirPods report how the head is tilted; `NodDetector` finds the double nod in that.
/// It only listens while a Beast Mode is on screen and not paused, and only when the switch in Settings is on.
@MainActor
final class HeadNod: ObservableObject {
    static let shared = HeadNod()
    static let settingKey = "nodIsDone"

    /// What the run screen says under the buttons.
    enum State: Equatable { case off, noHeadphones, listening, notAllowed }
    @Published private(set) var state: State = .off

    private let manager = CMHeadphoneMotionManager()
    private var detector = NodDetector()
    private var onNod: (() -> Void)?
    private var watcher: Timer?
    private var underTest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }

    static var wanted: Bool {
        get { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: settingKey) }
    }

    /// Starts listening (asks for Motion the first time). `nod` runs on a double nod.
    func start(_ nod: @escaping () -> Void) {
        guard !underTest else { return }
        guard Self.wanted else { stop(); state = .off; return }
        onNod = nod
        guard manager.isDeviceMotionAvailable else { state = .noHeadphones; return }
        if CMHeadphoneMotionManager.authorizationStatus() == .denied || CMHeadphoneMotionManager.authorizationStatus() == .restricted {
            state = .notAllowed; return
        }
        guard !manager.isDeviceMotionActive else { return }
        detector.reset()
        state = .noHeadphones          // until the first reading arrives
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let pitch = motion.attitude.pitch, time = motion.timestamp
            Task { @MainActor in self?.reading(time: time, tilt: pitch) }
        }
        // No readings for a while = the AirPods came off.
        watcher?.invalidate()
        watcher = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkAlive() }
        }
    }

    func stop() {
        if manager.isDeviceMotionActive { manager.stopDeviceMotionUpdates() }
        watcher?.invalidate(); watcher = nil
        onNod = nil
        if state != .notAllowed { state = .off }
    }

    private var lastReading = Date.distantPast
    private func reading(time: Double, tilt: Double) {
        guard onNod != nil else { return }   // a reading that arrives after stop()
        lastReading = Date()
        if state != .listening { state = .listening }
        if detector.feed(time: time, tilt: tilt) {
            heard()
            onNod?()
        }
    }

    private func checkAlive() {
        if CMHeadphoneMotionManager.authorizationStatus() == .denied { state = .notAllowed; return }
        if state == .listening, Date().timeIntervalSince(lastReading) > 3 { state = .noHeadphones; detector.reset() }
    }

    /// A short sound, so a nod is answered in the ears.
    private func heard() {
        #if os(iOS)
        AudioServicesPlaySystemSound(1057)
        #else
        NSSound(named: "Tink")?.play()
        #endif
    }
}
