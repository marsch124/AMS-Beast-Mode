import SwiftUI
import BeastCore

/// 0.7 (stub — the music lane fills it): under a task in the list page, once the app has learned how long the
/// task really takes: "Takes you 7 min" and a button that sets the minutes.
struct LearnedHint: View {
    let list: BeastList
    let task: BeastTask
    let use: (Int) -> Void
    var body: some View { EmptyView() }
}
