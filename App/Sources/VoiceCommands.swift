import SwiftUI
import BeastCore

/// 0.7 (stub — the sound lane fills it): say Done, Skip or One more minute.
@MainActor
final class VoiceCommands: RunListener {
    static let shared = VoiceCommands()
    private init() {}
}
