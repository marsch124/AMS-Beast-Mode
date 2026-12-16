import SwiftUI
import BeastCore

/// 0.7 (stub — the sound lane fills it): the voice says "Halfway" and "One minute left".
@MainActor
final class CallOuts: RunListener {
    static let shared = CallOuts()
    private init() {}
}
