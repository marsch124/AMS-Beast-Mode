import SwiftUI
import BeastCore

/// 0.7 (stub — the talk lane fills it): say the list; the words become a draft.
/// Call `onDraft(draft)` once: the chooser closes and the draft opens in the list page.
struct TalkInView: View {
    let onDraft: (ListDraft?) -> Void
    var body: some View {
        Text("Not built yet.").font(.subheadline).foregroundStyle(Look.soft).beastCard()
    }
}
