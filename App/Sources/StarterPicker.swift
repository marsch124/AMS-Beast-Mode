import SwiftUI
import BeastCore

/// 0.7: the ready-made starter lists, each a full-colour card. A tap calls `onDraft(draft)` once.
struct StarterPicker: View {
    let onDraft: (ListDraft?) -> Void
    var body: some View {
        ForEach(Array(Starters.all.enumerated()), id: \.offset) { i, d in
            let paint = Paint.of(i)
            let minutes = d.items.reduce(0) { $0 + $1.minutes }
            Button { onDraft(d) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.name).font(Look.heavy(24)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                    Text("\(d.items.count) tasks · \(minutes) min").font(.subheadline.weight(.bold))
                    Text(d.items.map(\.name).joined(separator: " · ")).font(.caption.weight(.semibold)).lineLimit(2).opacity(0.9)
                }
                .foregroundStyle(paint.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(paint.fill, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain).accessibilityIdentifier("starter-\(d.name)")
        }
    }
}
