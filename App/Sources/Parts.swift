import SwiftUI
import BeastCore
import UniformTypeIdentifiers

// Small pieces every screen uses: the slab button, the card, the reorder-by-drag helper.

/// The app's button: a full-colour block standing on a darker edge. Pressing pushes it down onto the edge.
struct SlabButton: ButtonStyle {
    var fill: Color
    var ink: Color
    var deep: Color
    var size: CGFloat = 20
    var height: CGFloat = 40
    var edge: CGFloat = 5

    init(_ paint: Paint, size: CGFloat = 20, height: CGFloat = 40) {
        fill = paint.fill; ink = paint.ink; deep = paint.deep; self.size = size; self.height = height
    }
    init(fill: Color, ink: Color, deep: Color, size: CGFloat = 20, height: CGFloat = 40) {
        self.fill = fill; self.ink = ink; self.deep = deep; self.size = size; self.height = height
    }

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .font(Look.heavy(size))
            .foregroundStyle(ink)
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(fill, in: RoundedRectangle(cornerRadius: 8))
            .offset(y: down ? edge : 0)
            .background(deep, in: RoundedRectangle(cornerRadius: 8).offset(y: edge))
            .padding(.bottom, edge)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.08), value: down)
    }
}

/// On the Mac a button shows its key inside itself; on the iPhone nothing.
struct KeyHint: View {
    let key: String
    var body: some View {
        #if os(macOS)
        Text(key).font(.system(size: 11, weight: .bold, design: .rounded))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 4))
        #else
        EmptyView()
        #endif
    }
}

extension View {
    /// A card on the page.
    func beastCard(_ color: Color = Look.card, pad: CGFloat = 8) -> some View {
        padding(pad).frame(maxWidth: .infinity, alignment: .leading).background(color, in: RoundedRectangle(cornerRadius: 8))
    }
    /// A small heading in a part's own colour.
    func beastHeading(_ color: Color) -> some View {
        font(.system(.caption, design: .default, weight: .heavy)).textCase(.uppercase).kerning(0.8).foregroundStyle(color)
    }
}

/// A large icon in a full-colour square, at the start of a row.
struct IconSquare: View {
    let symbol: String
    let fill: Color
    var ink: Color = Look.ivory
    var side: CGFloat = 32
    var body: some View {
        Image(systemName: symbol).font(.system(size: side * 0.56, weight: .bold)).foregroundStyle(ink)
            .frame(width: side, height: side).background(fill, in: RoundedRectangle(cornerRadius: 7)).accessibilityHidden(true)
    }
}

/// Drag one row onto another to move it there. Used for tasks in a list and for the lists themselves.
struct MoveDrop<ID: Hashable>: DropDelegate {
    let target: ID
    @Binding var dragging: ID?
    let order: [ID]
    let move: (_ from: Int, _ to: Int) -> Void

    func dropEntered(info: DropInfo) {
        guard let d = dragging, d != target, let from = order.firstIndex(of: d), let to = order.firstIndex(of: target) else { return }
        withAnimation(.snappy(duration: 0.18)) { move(from, to) }
    }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool { dragging = nil; return true }
}

extension View {
    /// Makes a row something you can pick up, and a place another row can be dropped on.
    func movable<ID: Hashable>(_ id: ID, dragging: Binding<ID?>, order: [ID], move: @escaping (Int, Int) -> Void) -> some View {
        onDrag {
            dragging.wrappedValue = id
            return NSItemProvider(object: String(describing: id) as NSString)
        }
        .onDrop(of: [UTType.text], delegate: MoveDrop(target: id, dragging: dragging, order: order, move: move))
    }
}

/// "in 12 min", "in 3 h", "in 2 days".
func inWords(_ from: Date, to: Date) -> String {
    let minutes = Int((to.timeIntervalSince(from) / 60).rounded(.up))
    if minutes < 1 { return "now" }
    if minutes < 60 { return "in \(minutes) min" }
    if minutes < 60 * 24 { return "in \(Int((Double(minutes) / 60).rounded())) h" }
    let days = Int((Double(minutes) / 1440).rounded())
    return "in \(days) day" + (days == 1 ? "" : "s")
}

/// "Today 07:00", "Tomorrow 07:00", "Fri 07:00", "Fri 8 Jan 07:00".
func dayAndTime(_ date: Date, now: Date = Date()) -> String {
    let c = Schedule.calendar()
    let f = DateFormatter(); f.calendar = c; f.locale = Locale(identifier: "en_GB"); f.dateFormat = "HH:mm"
    let time = f.string(from: date)
    if c.isDate(date, inSameDayAs: now) { return "Today " + time }
    if let t = c.date(byAdding: .day, value: 1, to: now), c.isDate(date, inSameDayAs: t) { return "Tomorrow " + time }
    let days = c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: date)).day ?? 0
    f.dateFormat = days < 7 ? "EEE" : "EEE d MMM"
    return f.string(from: date) + " " + time
}

func clockTime(_ date: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "HH:mm"
    return f.string(from: date)
}
