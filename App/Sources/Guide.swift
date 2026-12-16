import SwiftUI
import BeastCore

// How it works: read in a minute. Each part is one picture of the real screen (when its asset exists) and a few
// short lines. The last part is "Signs in this app". What's new: every version, newest first.

enum AppVersion {
    /// "Version 0.1 (1)", read from the app.
    static var text: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "Version \(v) (\(b))"
    }
}

/// A sheet page: a title and Done on top (Esc on the Mac), then the cards, scrolling.
struct SheetPage<Content: View>: View {
    let title: String
    var id: String = "sheet"
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(Look.heavy(28)).foregroundStyle(Look.text)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.plain).font(.body.weight(.heavy)).foregroundStyle(Look.rust)
                    .keyboardShortcut(.cancelAction).accessibilityIdentifier("\(id).done")
            }.padding(.horizontal, 12).padding(.vertical, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) { content }.padding(8)
            }
            .defaultScrollAnchor(RunMode.isUITest && RunMode.has("bottom") ? .bottom : .top)   // pictures: "-bottom" shows the lower half
        }
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 480, height: 640)
        #endif
    }
}

/// A heading line: a full-colour icon square and the part's title in its own colour.
private struct GuideHeading: View {
    let title: String
    let symbol: String
    let tint: Color
    var body: some View {
        HStack(spacing: 8) {
            IconSquare(symbol: symbol, fill: tint, ink: Look.ivory, side: 30)
            Text(title).font(.headline).foregroundStyle(tint)
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

struct GuideView: View {
    var body: some View {
        SheetPage(title: "How it works", id: "guide") {
            ForEach(GuideParts.all) { part in GuidePartCard(part: part) }
            GuideSigns()
        }
        .accessibilityIdentifier("guide.page")
    }
}

struct GuidePartCard: View {
    let part: GuidePart
    var body: some View {
        let image = GuideImages.image(named: part.pictureName)
        VStack(alignment: .leading, spacing: 6) {
            GuideHeading(title: part.title, symbol: part.symbol, tint: part.tint)
            if part.showsBeast { BeastMoodsRow().padding(.vertical, 4) }
            else if let image { GuidePicture(part: part, image: image) }
            GuideLines(lines: part.lines, numbered: image != nil && part.busy && !part.showsBeast, tint: part.tint)
        }
        .beastCard()
        .accessibilityIdentifier("guide.part.\(part.key)")
    }
}

struct WhatsNewView: View {
    private static let tints: [Color] = [Look.ochre, Look.rust, Look.moss, Paint.of(5).fill, Paint.of(6).fill]

    var body: some View {
        SheetPage(title: "What's new", id: "whatsnew") {
            ForEach(Array(WhatsNewList.versions.enumerated()), id: \.element.id) { i, v in
                let tint = Self.tints[i % Self.tints.count]
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        IconSquare(symbol: "sparkles", fill: tint, ink: tint == Look.ochre ? Look.soot : Look.ivory, side: 30)
                        Text("\(v.number) — \(v.date)").font(.headline).foregroundStyle(tint)
                    }
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    ForEach(v.groups) { g in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: g.symbol).font(.system(size: 14, weight: .bold)).foregroundStyle(tint).frame(width: 18)
                                Text(g.title).font(.subheadline.weight(.heavy)).foregroundStyle(tint)
                            }
                            ForEach(Array(g.lines.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(tint).frame(width: 18)
                                    Text(line).font(.subheadline).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }.beastCard()
            }
        }
        .accessibilityIdentifier("whatsnew.page")
    }
}
