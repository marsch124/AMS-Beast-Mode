import SwiftUI

/// The app's own mark: a horned, maned beast head. Drawn here, not taken from anywhere.
/// Fill it with `FillStyle(eoFill: true)` so the eyes and the fangs are cut out.
struct BeastMark: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 40
        let ox = rect.midX - 20 * s, oy = rect.midY - 20 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        // Left horn, right horn.
        path.move(to: p(4, 2)); path.addCurve(to: p(11, 18), control1: p(2, 10), control2: p(5, 16))
        path.addLine(to: p(9, 12)); path.addCurve(to: p(4, 2), control1: p(7, 9), control2: p(6, 6)); path.closeSubpath()
        path.move(to: p(36, 2)); path.addCurve(to: p(29, 18), control1: p(38, 10), control2: p(35, 16))
        path.addLine(to: p(31, 12)); path.addCurve(to: p(36, 2), control1: p(33, 9), control2: p(34, 6)); path.closeSubpath()
        // The mane.
        let mane: [(CGFloat, CGFloat)] = [(20, 6), (25, 10), (30, 9), (31, 15), (36, 18), (33, 23), (36, 29), (30, 30), (28, 36), (23, 34),
                                          (20, 39), (17, 34), (12, 36), (10, 30), (4, 29), (7, 23), (4, 18), (9, 15), (10, 9), (15, 10)]
        path.move(to: p(mane[0].0, mane[0].1)); for m in mane.dropFirst() { path.addLine(to: p(m.0, m.1)) }; path.closeSubpath()
        // Eyes and fangs (cut out).
        path.move(to: p(12, 19)); path.addLine(to: p(18, 21)); path.addLine(to: p(17, 23)); path.closeSubpath()
        path.move(to: p(28, 19)); path.addLine(to: p(22, 21)); path.addLine(to: p(23, 23)); path.closeSubpath()
        path.move(to: p(15, 28)); path.addLine(to: p(25, 28)); path.addLine(to: p(23, 32)); path.addLine(to: p(21, 29))
        path.addLine(to: p(19, 29)); path.addLine(to: p(17, 32)); path.closeSubpath()
        return path
    }
}

struct BeastMarkView: View {
    var color: Color = Look.ivory
    var body: some View { BeastMark().fill(color, style: FillStyle(eoFill: true)).aspectRatio(1, contentMode: .fit).accessibilityHidden(true) }
}

/// The toothed edge down the left side of a list card.
struct SpikeEdge: Shape {
    var tooth: CGFloat = 10
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let n = max(1, Int((rect.height / tooth).rounded()))
        let h = rect.height / CGFloat(n)
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        for i in 0..<n {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + (CGFloat(i) + 0.5) * h))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + CGFloat(i + 1) * h))
        }
        path.closeSubpath()
        return path
    }
}


/// The app icon drawn in place: the icon's blue tile with the beast in gold to orange (0.6.2, the End question).
struct AppIconTile: View {
    var body: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x30537E), Color(hex: 0x22405F)], startPoint: .top, endPoint: .bottom))
                LinearGradient(colors: [Color(hex: 0xF6C23A), Color(hex: 0xF07A2A)], startPoint: .top, endPoint: .bottom)
                    .mask { BeastMarkView(color: .white) }
                    .frame(width: side * 0.7, height: side * 0.7)
            }.frame(width: side, height: side)
        }
    }
}
