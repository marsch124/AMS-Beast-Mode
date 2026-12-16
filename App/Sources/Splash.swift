import SwiftUI

/// The wild opening screen: a fur mane drops in, the horns rise, the beast stomps, three claws cut across.
/// It stays until a tap or a click (the owner's pick, 16 Dec 2026); on the Mac also Return, Space or Escape.
struct Splash: View {
    let done: () -> Void
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var calm

    /// Not during test runs (unless a picture of it is wanted with "-splash").
    static var wanted: Bool {
        let args = ProcessInfo.processInfo.arguments
        return !args.contains("-uiTesting") || args.contains("-splash")
    }
    private var holds: Bool { ProcessInfo.processInfo.arguments.contains("-splash") }

    // 0.6: the colours of the app icon — its blue behind, its gold-to-orange beast in front.
    private let soil = Color(hex: 0x22405F)        // the icon's lower blue (claw cuts show it)
    private let sky = Color(hex: 0x30537E)         // the icon's upper blue
    private let fur = Color(hex: 0xF07A2A)         // the beast's orange
    private let furDeep = Color(hex: 0xC4561A)
    private let gold = Color(hex: 0xF6C23A)        // the beast's gold
    private let navy = Color(hex: 0x172C44)
    private let band = Color(hex: 0xF6C23A)
    private let bandDeep = Color(hex: 0xC77A1E)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let side = min(w, h * 0.62, 460)
            ZStack {
                LinearGradient(colors: [sky, soil], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                // The mane, two layers, hanging from the top.
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        Mane(teeth: max(8, Int(w / 34)), depth: 0.42).fill(furDeep).frame(height: h * 0.25)
                        Mane(teeth: max(7, Int(w / 40)), depth: 0.5).fill(LinearGradient(colors: [gold, fur], startPoint: .top, endPoint: .bottom)).frame(height: h * 0.19)
                    }
                    Spacer()
                }
                .ignoresSafeArea()
                .offset(y: step >= 1 ? 0 : -h * 0.3)

                VStack(spacing: side * 0.02) {
                    ZStack {
                        // A ring of spikes behind the head.
                        Spikes(count: 18).fill(fur).frame(width: side * 0.78, height: side * 0.78)
                            .rotationEffect(.degrees(step >= 2 ? 0 : -25)).scaleEffect(step >= 2 ? 1 : 0.4)
                        Circle().fill(navy).frame(width: side * 0.56, height: side * 0.56).scaleEffect(step >= 2 ? 1 : 0.4)
                        LinearGradient(colors: [gold, fur], startPoint: .top, endPoint: .bottom)
                            .mask { BeastMarkView(color: .white) }
                            .frame(width: side * 0.5, height: side * 0.5)
                            .scaleEffect(step >= 3 ? 1 : step == 2 ? 1.5 : 0.2)
                    }
                    .opacity(step >= 2 ? 1 : 0)
                    ZStack {
                        title("BEAST MODE", size: side * 0.2)
                            .rotationEffect(.degrees(-5)).scaleEffect(step >= 3 ? 1 : 2.2).opacity(step >= 3 ? 1 : 0)
                        // Three claw cuts through the end of the title, down to the soil underneath.
                        Claws().fill(Color(hex: 0x29496F)).frame(width: side * 0.3, height: side * 0.34)
                            .mask(alignment: .top) { Rectangle().frame(height: step >= 4 ? side * 0.5 : 0) }
                            .offset(x: side * 0.34, y: -side * 0.01)
                    }
                    Text("AMS").font(.system(size: 14, weight: .heavy)).kerning(6).foregroundStyle(gold).opacity(step >= 4 ? 1 : 0)
                    Text(Self.hint).font(.system(size: 15, weight: .heavy)).kerning(2).foregroundStyle(Look.ivory)
                        .padding(.top, side * 0.015).opacity(step >= 4 ? 1 : 0).accessibilityIdentifier("splashHint")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // The spiked wristband along the bottom.
                VStack(spacing: 0) {
                    Spacer()
                    Studs(count: max(6, Int(w / 46))).fill(Look.ivory).frame(height: 16).padding(.horizontal, 24)
                    Rectangle().fill(band).frame(height: 30).overlay(alignment: .bottom) { Rectangle().fill(bandDeep).frame(height: 7) }
                        .padding(.horizontal, 12)
                }
                .padding(.bottom, 18)
                .offset(y: step >= 1 ? 0 : 90)
            }
            .contentShape(Rectangle())
            .onTapGesture { if !holds { done() } }
            #if os(macOS)
            .background {
                Group {
                    Button("") { done() }.keyboardShortcut(.defaultAction)
                    Button("") { done() }.keyboardShortcut(.cancelAction)
                    Button("") { done() }.keyboardShortcut(.space, modifiers: [])
                }.opacity(0).accessibilityHidden(true)
            }
            #endif
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("AMS Beast Mode. " + Self.hint.capitalized).accessibilityIdentifier("splash")
        .task { await play() }
    }

    private func title(_ text: String, size: CGFloat) -> some View {
        ZStack {
            Text(text).font(.system(size: size, weight: .black).width(.compressed).italic()).foregroundStyle(navy).offset(x: size * 0.05, y: size * 0.05)
            Text(text).font(.system(size: size, weight: .black).width(.compressed).italic()).foregroundStyle(Look.ivory)
        }.lineLimit(1).fixedSize()
    }

    private func play() async {
        if calm || holds { step = 4 } else {
            func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
            withAnimation(.spring(duration: 0.35, bounce: 0.35)) { step = 1 }
            await wait(0.25)
            withAnimation(.spring(duration: 0.3, bounce: 0.4)) { step = 2 }
            await wait(0.22)
            withAnimation(.spring(duration: 0.28, bounce: 0.55)) { step = 3 }
            await wait(0.3)
            withAnimation(.easeOut(duration: 0.18)) { step = 4 }
        }
    }

    #if os(macOS)
    static let hint = "CLICK TO START"
    #else
    static let hint = "TAP TO START"
    #endif
}

/// A band whose lower edge is a row of uneven fur points.
struct Mane: Shape {
    var teeth: Int
    var depth: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        let step = rect.width / CGFloat(teeth)
        // Fixed, uneven lengths so the fur does not look machine-cut (and never shimmers).
        let jitter: [CGFloat] = [0.0, 0.3, 0.1, 0.42, 0.05, 0.25, 0.5, 0.15, 0.35, 0.08]
        for i in 0..<teeth {
            let x = rect.maxX - CGFloat(i) * step
            let up = rect.maxY - rect.height * depth * (1 - jitter[(i * 3) % jitter.count] * 0.5)
            let down = rect.maxY - rect.height * depth * jitter[i % jitter.count] * 0.6
            p.addLine(to: CGPoint(x: x, y: up))
            p.addLine(to: CGPoint(x: x - step * 0.5, y: down))
        }
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - rect.height * depth))
        p.closeSubpath()
        return p
    }
}

/// A star of sharp points around a centre.
struct Spikes: Shape {
    var count: Int
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY), outer = min(rect.width, rect.height) / 2, inner = outer * 0.74
        for i in 0..<(count * 2) {
            let a = CGFloat(i) * .pi / CGFloat(count) - .pi / 2
            let r = i % 2 == 0 ? outer : inner
            let pt = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// Three slanted claw cuts, wide on top and pointed below.
struct Claws: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for i in 0..<3 {
            let x = rect.minX + rect.width * (0.36 + CGFloat(i) * 0.26)
            p.move(to: CGPoint(x: x, y: rect.minY))
            p.addLine(to: CGPoint(x: x + rect.width * 0.11, y: rect.minY))
            p.addLine(to: CGPoint(x: x - rect.width * 0.3, y: rect.maxY))
            p.closeSubpath()
        }
        return p
    }
}

/// A row of small spikes, standing on the wristband.
struct Studs: Shape {
    var count: Int
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let step = rect.width / CGFloat(count)
        for i in 0..<count {
            let x = rect.minX + (CGFloat(i) + 0.5) * step
            p.move(to: CGPoint(x: x - 8, y: rect.maxY))
            p.addLine(to: CGPoint(x: x, y: rect.minY))
            p.addLine(to: CGPoint(x: x + 8, y: rect.maxY))
            p.closeSubpath()
        }
        return p
    }
}
