import SwiftUI
import BeastCore

/// 0.7 (stub — the talk lane fills it): a photo of a paper list becomes a draft.
/// Call `onDraft(draft)` once: the chooser closes and the draft opens in the list page.
struct PaperPhotoView: View {
    let onDraft: (ListDraft?) -> Void
    var body: some View {
        Text("Not built yet.").font(.subheadline).foregroundStyle(Look.soft).beastCard()
    }
}
