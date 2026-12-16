import SwiftUI
import BeastCore

/// 0.7 (stub — the sound lane fills it): the list's background sound while it runs.
@MainActor
final class BackgroundSound: RunListener {
    static let shared = BackgroundSound()
    private init() {}
}
