import SwiftUI
import BeastCore

// 0.7: the app's beast as a small character — the same head as `BeastMark` (two horns, the spiky mane),
// in the icon's gold to orange, with a dark outline. The app's own drawing, flat: no glow, no shadow.

/// Maps the 40 × 40 grid of `BeastMark` into a rect.
private struct Grid: Sendable {
    let s: CGFloat, ox: CGFloat, oy: CGFloat
    init(_ rect: CGRect) {
        s = min(rect.width, rect.height) / 40
        ox = rect.midX - 20 * s; oy = rect.midY - 20 * s
    }
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
}

/// The head: horns and mane, no cut-outs. `mane` > 1 makes the mane's spikes stand out further (the roar).
private struct BeastHead: Shape {
    var mane: CGFloat = 1
    func path(in rect: CGRect) -> Path {
        let g = Grid(rect)
        var path = Path()
        path.move(to: g.p(4, 2)); path.addCurve(to: g.p(11, 18), control1: g.p(2, 10), control2: g.p(5, 16))
        path.addLine(to: g.p(9, 12)); path.addCurve(to: g.p(4, 2), control1: g.p(7, 9), control2: g.p(6, 6)); path.closeSubpath()
        path.move(to: g.p(36, 2)); path.addCurve(to: g.p(29, 18), control1: g.p(38, 10), control2: g.p(35, 16))
        path.addLine(to: g.p(31, 12)); path.addCurve(to: g.p(36, 2), control1: g.p(33, 9), control2: g.p(34, 6)); path.closeSubpath()
        let points: [(CGFloat, CGFloat)] = [(20, 6), (25, 10), (30, 9), (31, 15), (36, 18), (33, 23), (36, 29), (30, 30), (28, 36), (23, 34),
                                            (20, 39), (17, 34), (12, 36), (10, 30), (4, 29), (7, 23), (4, 18), (9, 15), (10, 9), (15, 10)]
        // Spikes (every other point) grow out from the middle of the face.
        let m = points.enumerated().map { i, pt -> CGPoint in
            let k = i % 2 == 0 ? mane : 1 + (mane - 1) * 0.4
            return g.p(20 + (pt.0 - 20) * k, 22 + (pt.1 - 22) * k)
        }
        path.move(to: m[0]); for q in m.dropFirst() { path.addLine(to: q) }; path.closeSubpath()
        return path
    }
}

/// The face plate inside the mane.
private struct FacePlate: Shape {
    func path(in rect: CGRect) -> Path {
        let g = Grid(rect)
        return Path(ellipseIn: CGRect(origin: g.p(11, 13.5), size: CGSize(width: 18 * g.s, height: 19 * g.s)))
    }
}

/// Whatever the features need, drawn from a list of grid points.
private struct GridShape: Shape {
    let draw: @Sendable (Grid, inout Path) -> Void
    func path(in rect: CGRect) -> Path { var p = Path(); draw(Grid(rect), &p); return p }
}

struct BeastFace: View {
    let mood: PeekMood
    init(_ mood: PeekMood) { self.mood = mood }
    init(mood: PeekMood) { self.mood = mood }

    private let gold = Color(hex: 0xF6C23A)
    private let fur = Color(hex: 0xF07A2A)
    private let plate = Color(hex: 0xFAD877)
    private let ink = Look.soot

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let line = max(1.2, side * 0.028)
            ZStack {
                BeastHead(mane: mood == .roar ? 1.1 : 1)
                    .fill(LinearGradient(colors: [gold, fur], startPoint: .top, endPoint: .bottom))
                BeastHead(mane: mood == .roar ? 1.1 : 1)
                    .stroke(ink, style: StrokeStyle(lineWidth: line, lineJoin: .round))
                FacePlate().fill(plate)
                FacePlate().stroke(ink, lineWidth: line * 0.7)
                eyes(line)
                mouth(line)
                if mood == .yawn { sleepy(side) }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    // MARK: Eyes

    @ViewBuilder private func eyes(_ line: CGFloat) -> some View {
        let thick = StrokeStyle(lineWidth: line * 1.3, lineCap: .round, lineJoin: .round)
        switch mood {
        case .nod:
            GridShape { g, p in Self.arc(g, &p, 15.5); Self.arc(g, &p, 24.5) }.stroke(ink, style: thick)
        case .wink:
            GridShape { g, p in Self.arc(g, &p, 15.5) }.stroke(ink, style: thick)
            GridShape { g, p in p.addEllipse(in: CGRect(origin: g.p(22.6, 19.3), size: CGSize(width: 3.8 * g.s, height: 4 * g.s))) }.fill(ink)
            GridShape { g, p in p.addEllipse(in: CGRect(origin: g.p(23.4, 20), size: CGSize(width: 1.2 * g.s, height: 1.2 * g.s))) }.fill(.white)
        case .yawn:
            GridShape { g, p in
                p.move(to: g.p(13.3, 21.5)); p.addLine(to: g.p(17.7, 21.5))
                p.move(to: g.p(22.3, 21.5)); p.addLine(to: g.p(26.7, 21.5))
            }.stroke(ink, style: thick)
        case .roar:
            // Narrowed: two slanted slits, like the app's mark.
            GridShape { g, p in
                p.move(to: g.p(12.6, 19.2)); p.addLine(to: g.p(18, 21.2)); p.addLine(to: g.p(17.3, 22.8)); p.closeSubpath()
                p.move(to: g.p(27.4, 19.2)); p.addLine(to: g.p(22, 21.2)); p.addLine(to: g.p(22.7, 22.8)); p.closeSubpath()
            }.fill(ink)
        }
    }

    /// A pleased eye: an upward arc.
    private static func arc(_ g: Grid, _ p: inout Path, _ x: CGFloat) {
        p.move(to: g.p(x - 2.3, 22.2)); p.addQuadCurve(to: g.p(x + 2.3, 22.2), control: g.p(x, 18.2))
    }

    // MARK: Mouth

    @ViewBuilder private func mouth(_ line: CGFloat) -> some View {
        switch mood {
        case .nod, .wink:
            // A short grin with two fangs.
            GridShape { g, p in
                p.move(to: g.p(15.5, 26.6)); p.addQuadCurve(to: g.p(24.5, 26.6), control: g.p(20, 27.6))
                p.addQuadCurve(to: g.p(15.5, 26.6), control: g.p(20, 32.4)); p.closeSubpath()
            }.fill(ink)
            GridShape { g, p in
                p.move(to: g.p(16.9, 26.9)); p.addLine(to: g.p(18.7, 27.1)); p.addLine(to: g.p(17.9, 29.2)); p.closeSubpath()
                p.move(to: g.p(23.1, 26.9)); p.addLine(to: g.p(21.3, 27.1)); p.addLine(to: g.p(22.1, 29.2)); p.closeSubpath()
            }.fill(.white)
        case .yawn:
            GridShape { g, p in p.addEllipse(in: CGRect(origin: g.p(17.2, 25.6), size: CGSize(width: 5.6 * g.s, height: 6.4 * g.s))) }.fill(ink)
        case .roar:
            // The jaw wide open, four fangs.
            GridShape { g, p in
                p.move(to: g.p(14.2, 25.4)); p.addQuadCurve(to: g.p(25.8, 25.4), control: g.p(20, 24.2))
                p.addQuadCurve(to: g.p(14.2, 25.4), control: g.p(20, 39)); p.closeSubpath()
            }.fill(ink)
            GridShape { g, p in
                p.move(to: g.p(15.6, 25.3)); p.addLine(to: g.p(17.8, 25.0)); p.addLine(to: g.p(16.9, 28.3)); p.closeSubpath()
                p.move(to: g.p(24.4, 25.3)); p.addLine(to: g.p(22.2, 25.0)); p.addLine(to: g.p(23.1, 28.3)); p.closeSubpath()
                p.move(to: g.p(17.3, 31.0)); p.addLine(to: g.p(19.1, 31.6)); p.addLine(to: g.p(18.5, 29.0)); p.closeSubpath()
                p.move(to: g.p(22.7, 31.0)); p.addLine(to: g.p(20.9, 31.6)); p.addLine(to: g.p(21.5, 29.0)); p.closeSubpath()
            }.fill(.white)
        }
    }

    /// "z z" beside the right horn.
    private func sleepy(_ side: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
            HStack(alignment: .bottom, spacing: side * 0.02) {
                Text("z").font(.system(size: side * 0.13, weight: .black, design: .rounded))
                Text("z").font(.system(size: side * 0.18, weight: .black, design: .rounded)).offset(y: -side * 0.08)
            }
            .foregroundStyle(Look.blue)
            .offset(x: side * 0.1, y: -side * 0.06)
        }
    }
}

/// The four moods side by side with their words — for the guide.
struct BeastMoodsRow: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(PeekMood.allCases, id: \.self) { mood in
                VStack(spacing: 3) {
                    BeastFace(mood).frame(width: 56, height: 56)
                    Text(mood.word).font(.caption.weight(.heavy)).foregroundStyle(Look.text).lineLimit(1).minimumScaleFactor(0.7)
                }.frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("beastMoodsRow")
    }
}
