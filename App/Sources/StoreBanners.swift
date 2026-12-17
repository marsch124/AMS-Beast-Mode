import SwiftUI
import BeastCore

// What the store has to tell, on top of any screen: a banner at the top when saving needs saying (an older app
// version, a save that failed, waiting for iCloud) and the one short message — the toast — at the bottom.
// Identifiers: "banner.needsUpdate", "banner.saveProblem", "banner.storage" (its two buttons: "banner.startHere",
// "banner.keepThisDevice", "readAgain"), "toast", "toast.undo".

extension View {
    /// `accent` colours the signs and buttons; `surface` is the card behind the words.
    func storeBanners(_ store: Store, accent: Color = .orange, surface: Color = Color.gray.opacity(0.18)) -> some View {
        modifier(StoreBanners(store: store, accent: accent, surface: surface))
    }
}

private struct StoreBanners: ViewModifier {
    @ObservedObject var store: Store
    let accent: Color
    let surface: Color

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) { banners }
            .overlay(alignment: .bottom) { toast }
    }

    @ViewBuilder private var banners: some View {
        if store.needsUpdate || store.saveProblem != nil || store.storageNotice != nil {
            VStack(spacing: 4) {
                if store.needsUpdate {
                    banner("This device has an older version of the app than the one that saved your lists. Update the app here before you change anything.",
                           symbol: "arrow.down.circle.fill", id: "banner.needsUpdate")
                } else {
                    if let p = store.saveProblem {
                        banner("Not saved to iCloud: \(p) Your changes are kept on this device.", symbol: "exclamationmark.triangle.fill", id: "banner.saveProblem")
                    }
                    if let n = store.storageNotice {
                        banner(n, symbol: store.fileState == .damaged ? "exclamationmark.triangle.fill" : "icloud.fill", id: "banner.storage") {
                            if store.fileState == .looking {
                                Button("There are no lists from before — start here") { store.startWithoutWaiting() }
                                    .accessibilityIdentifier("banner.startHere")
                            }
                            if store.fileState == .waiting {
                                Button("Read again") { store.readAgain() }.accessibilityIdentifier("readAgain")
                            }
                            if store.fileState == .damaged {
                                Button("Go on with what this device holds") { store.keepThisDevice() }
                                    .accessibilityIdentifier("banner.keepThisDevice")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
        }
    }

    private func banner(_ text: String, symbol: String, id: String) -> some View {
        banner(text, symbol: symbol, id: id) { EmptyView() }
    }

    private func banner<Buttons: View>(_ text: String, symbol: String, id: String, @ViewBuilder buttons: () -> Buttons) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(accent).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(text).font(.footnote).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                buttons().font(.footnote.weight(.semibold)).buttonStyle(.plain).foregroundStyle(accent)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(surface, in: RoundedRectangle(cornerRadius: 10))
        .background(.background, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private var toast: some View {
        if let t = store.toast {
            HStack(spacing: 12) {
                Text(t.text).font(.subheadline).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("toast")
                if let undo = t.undo {
                    Button("Undo") { undo(); store.hideToast() }
                        .font(.subheadline.weight(.semibold)).buttonStyle(.plain).foregroundStyle(accent)
                        .accessibilityIdentifier("toast.undo")
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(surface, in: RoundedRectangle(cornerRadius: 12))
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.35), lineWidth: 1))
            .padding(.horizontal, 12).padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(t.id)
        }
    }
}
