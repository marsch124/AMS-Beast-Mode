import SwiftUI
import BeastCore

/// 0.7 (stub — the lists lane fills it): pick from today's PARAGON actions.
/// Call `onDraft(draft)` once: the chooser closes and the draft opens in the list page.
struct ParagonPicker: View {
    let onDraft: (ListDraft?) -> Void
    var body: some View {
        Text("Not built yet.").font(.subheadline).foregroundStyle(Look.soft).beastCard()
    }
}
