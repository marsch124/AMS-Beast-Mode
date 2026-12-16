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
    /// Empty until the pictures exist; fill it in then. The numbers match the numbered lines of the part, in order.
    /// Pictures: guide-lists, guide-list, guide-list-2, guide-run, guide-summary.
    static let table: [String: [Spot]] = [
        "guide-lists": [(1, 0.62, 0.17), (2, 0.70, 0.105), (3, 0.60, 0.27), (4, 0.80, 0.365), (5, 0.62, 0.45), (6, 0.80, 0.955)],
        "guide-list": [(1, 0.75, 0.15), (2, 0.60, 0.92), (3, 0.64, 0.40), (4, 0.05, 0.75), (5, 0.78, 0.04)],
        "guide-list-2": [(1, 0.62, 0.07), (2, 0.45, 0.34), (3, 0.50, 0.64), (4, 0.975, 0.465), (5, 0.72, 0.85), (6, 0.72, 0.97)],
        "guide-run": [(1, 0.84, 0.28), (2, 0.25, 0.89), (3, 0.34, 0.965), (4, 0.80, 0.03), (5, 0.22, 0.40), (6, 0.24, 0.03)],
        "guide-summary": [(1, 0.34, 0.18), (2, 0.55, 0.535), (3, 0.25, 0.83), (4, 0.25, 0.95)],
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
