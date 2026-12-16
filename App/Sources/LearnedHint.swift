import SwiftUI
import BeastCore

/// 0.7: under a task in the list page, once the app has learned how long the task really takes (three Done runs
/// or more): "Takes you about 7 min" and a button that sets the minutes. Once they match, the line goes by itself.
struct LearnedHint: View {
    @EnvironmentObject private var store: Store
    let list: BeastList
    let task: BeastTask
    let use: (Int) -> Void

    /// Pictures only: "-show:learned" pretends 7 min was learned for the first task.
    private var pretend: Int? {
        RunMode.showKey == "learned" && task.id == list.tasks.first?.id && task.minutes != 7 ? 7 : nil
    }

    private var learned: Int? {
        pretend ?? Learned.minutes(task: task.name, planned: task.minutes, listID: list.id, runs: store.runs)
    }

    var body: some View {
        if let m = learned {
            HStack(spacing: 6) {
                Label("Takes you about \(m) min", systemImage: "clock.arrow.circlepath")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Button { use(m) } label: { Text("USE \(m) MIN") }
                    .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 30))
                    .fixedSize()
                    .accessibilityIdentifier("learned-use-\(task.name)")
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("learned-\(task.name)")
        }
    }
}
