import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// One picture of the real screen per part, with numbered circles where it is busy. A tap shows it bigger.

enum GuideCircles {
    typealias Spot = (n: Int, x: Double, y: Double)
    /// The circles on each picture: [picture name: [(number, x 0…1, y 0…1)]], x from the left, y from the top.
    /// The numbers match the numbered lines of the part, in order.
    /// Pictures: guide-lists, guide-list, guide-list-2, guide-run, guide-summary, guide-chooser, guide-while, guide-proof, guide-send, guide-shouts.
    static let table: [String: [Spot]] = [
        "guide-lists": [(1, 0.620, 0.105), (2, 0.825, 0.861), (3, 0.650, 0.221), (4, 0.912, 0.100), (5, 0.650, 0.356), (6, 0.780, 0.935), (7, 0.700, 0.540)],
        "guide-list": [(1, 0.825, 0.130), (2, 0.900, 0.936), (3, 0.725, 0.371), (4, 0.035, 0.686), (5, 0.725, 0.762), (6, 0.625, 0.450), (7, 0.775, 0.031)],
        "guide-list-2": [(1, 0.725, 0.068), (2, 0.525, 0.300), (3, 0.250, 0.551), (4, 0.930, 0.403), (5, 0.750, 0.727), (6, 0.750, 0.854)],
        "guide-while": [(1, 0.650, 0.138), (3, 0.550, 0.276), (6, 0.600, 0.418)],
        "guide-run": [(1, 0.750, 0.521), (2, 0.875, 0.651), (3, 0.875, 0.776), (4, 0.950, 0.836), (5, 0.708, 0.836), (7, 0.263, 0.836), (8, 0.825, 0.955)],
        "guide-summary": [(1, 0.950, 0.402), (2, 0.600, 0.633)],
        "guide-proof": [(2, 0.925, 0.098), (3, 0.500, 0.892)],
        "guide-chooser": [(1, 0.838, 0.196), (2, 0.838, 0.372), (3, 0.838, 0.548), (4, 0.838, 0.724), (5, 0.838, 0.899)],
        "guide-send": [(2, 0.863, 0.643), (3, 0.900, 0.892)],
        "guide-shouts": [(1, 0.850, 0.861), (2, 0.875, 0.951)],
    ]
}

enum GuideImages {
    /// The picture, or nil when the asset is not there (then the guide shows no gap).
    static func image(named name: String) -> Image? {
        #if os(macOS)
        guard let i = NSImage(named: name) else { return nil }
        return Image(nsImage: i)
        #else
        guard let i = UIImage(named: name) else { return nil }
        return Image(uiImage: i)
        #endif
    }
}

struct GuideNumber: View {
    let n: Int
    var size: CGFloat = 20
    var tint: Color = Look.rust
    var body: some View {
        Text("\(n)").font(.system(size: size * 0.6, weight: .bold)).foregroundStyle(Look.ivory)
            .frame(width: size, height: size).background(Circle().fill(tint))
            .overlay(Circle().stroke(Look.page, lineWidth: 1.5)).accessibilityHidden(true)
    }
}

struct GuidePicture: View {
    let part: GuidePart
    let image: Image
    var zoomed = false
    @State private var showBig = false

    var body: some View {
        let spots = GuideCircles.table[part.pictureName] ?? []
        image.resizable().scaledToFit()
            .overlay {
                GeometryReader { geo in
                    ForEach(spots, id: \.n) { c in
                        GuideNumber(n: c.n, size: zoomed ? 28 : 20, tint: part.tint)
                            .position(x: geo.size.width * c.x, y: geo.size.height * c.y)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(part.tint, lineWidth: 1.5))
            .frame(maxHeight: zoomed ? .infinity : 360, alignment: .top)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { if !zoomed { showBig = true } }
            .accessibilityLabel("Picture of \(part.title). Tap to see it bigger.")
            .accessibilityAddTraits(zoomed ? [] : .isButton)
            .accessibilityIdentifier("guide.picture.\(part.key)")
            .sheet(isPresented: $showBig) { GuideViewer(part: part, image: image) }
    }
}

struct GuideViewer: View {
    let part: GuidePart
    let image: Image
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(part.title).font(.headline).foregroundStyle(part.tint)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.plain).font(.body.weight(.heavy)).foregroundStyle(Look.rust)
                    .keyboardShortcut(.cancelAction)
            }
            GuidePicture(part: part, image: image, zoomed: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 560)
        #endif
    }
}

/// The lines of a part. With `numbered`, every line starts with its number (the circle on the picture); else a small arrow.
struct GuideLines: View {
    let lines: [String]
    let numbered: Bool
    var tint: Color = Look.rust
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if numbered { GuideNumber(n: i + 1, size: 18, tint: tint) }
                    else { Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(tint) }
                    Text(line).font(.subheadline).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
