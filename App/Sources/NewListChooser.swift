import SwiftUI
import BeastCore

/// 0.7: the round + on the front page asks how the new list is made. Every way but "Empty list" ends in a draft,
/// and every draft opens in the list page to be changed and saved (Cancel there throws it away).
struct NewListChooser: View {
    enum Way: String, Identifiable, CaseIterable {
        case empty, talk, photo, ready, paragon
        var id: String { rawValue }
        var title: String {
            switch self {
            case .empty: return "Empty list"
            case .talk: return "Talk it in"
            case .photo: return "From a photo"
            case .ready: return "Ready-made"
            case .paragon: return "From PARAGON"
            }
        }
        var line: String {
            switch self {
            case .empty: return "Type the tasks yourself."
            case .talk: return "Say the tasks and their minutes."
            case .photo: return "A handwritten or printed list."
            case .ready: return "A starter list to change."
            case .paragon: return "Pick from today's actions."
            }
        }
        var symbol: String {
            switch self {
            case .empty: return "square.and.pencil"
            case .talk: return "mic.fill"
            case .photo: return "camera.fill"
            case .ready: return "square.stack.3d.up.fill"
            case .paragon: return "tray.full.fill"
            }
        }
        var paint: Paint {
            switch self {
            case .empty: return Paint.of(0)
            case .talk: return Paint.of(1)
            case .photo: return Paint.of(5)
            case .ready: return Paint.of(2)
            case .paragon: return Paint.of(6)
            }
        }
    }

    /// nil = an empty list; otherwise the draft to open.
    let onPick: (ListDraft?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var way: Way?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if way != nil {
                    Button { way = nil } label: { Label("Back", systemImage: "chevron.left") }.accessibilityIdentifier("chooserBack")
                } else {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("chooserCancel")
                }
                Spacer()
                Text(way?.title.uppercased() ?? "NEW LIST").font(.headline.weight(.heavy)).foregroundStyle(Look.blue)
                Spacer()
                // Keeps the title in the middle.
                Text("Cancel").hidden()
            }
            .buttonStyle(.plain).foregroundStyle(Look.rust).font(.body.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 10)
            ReminderWaitsLine()
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    switch way {
                    case nil: ways
                    case .talk: TalkInView(onDraft: onPick)
                    case .photo: PaperPhotoView(onDraft: onPick)
                    case .ready: StarterPicker(onDraft: onPick)
                    case .paragon: ParagonPicker(onDraft: onPick)
                    case .empty: EmptyView()
                    }
                }.padding(8)
            }
        }
        .background(Look.page.ignoresSafeArea())
        .holdsReminders()
        #if os(macOS)
        .frame(width: 480, height: 560)
        .onExitCommand { if way != nil { way = nil } else { dismiss() } }
        #endif
        .onAppear {
            // Pictures and tests: "-show:talk", "-show:photo", "-show:ready", "-show:paragon".
            if let key = RunMode.showKey, let w = Way(rawValue: key) { way = w }
        }
    }

    private var ways: some View {
        ForEach(Way.allCases) { w in
            Button { if w == .empty { onPick(nil) } else { way = w } } label: {
                HStack(spacing: 10) {
                    Image(systemName: w.symbol).font(.system(size: 26, weight: .black)).frame(width: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(w.title).font(Look.heavy(26)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.7)
                        Text(w.line).font(.subheadline.weight(.semibold))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.heavy))
                }
                .foregroundStyle(w.paint.ink)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 64)
                .background(w.paint.fill, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain).accessibilityIdentifier("new-\(w.rawValue)")
        }
    }
}
