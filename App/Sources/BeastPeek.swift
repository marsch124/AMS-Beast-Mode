import SwiftUI
import BeastCore

/// 0.7 (stub — the beast lane fills it): the beast pops up now and then.
@MainActor
final class BeastPeek: RunListener {
    static let shared = BeastPeek()
    private init() {}
}

/// Lies over every screen; draws the beast when it pops up. (Stub.)
struct BeastPeekLayer: View {
    var body: some View { EmptyView() }
}
