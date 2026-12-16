import SwiftUI
import BeastCore

/// 0.7 (stub — the music lane fills it): the list's playlist starts with it.
@MainActor
final class Music: RunListener {
    static let shared = Music()
    private init() {}
}

/// The "Music" row of the list page: shows the chosen playlist and lets the owner pick one. (Stub.)
struct PlaylistRow: View {
    @Binding var playlist: String
    var body: some View {
        HStack(spacing: 8) {
            IconSquare(symbol: "music.note.list", fill: Paint.of(6).fill, ink: Paint.of(6).ink)
            Text("Music").font(.body.weight(.bold)).foregroundStyle(Look.text)
            Spacer()
            Text(playlist.isEmpty ? "None" : playlist).font(.subheadline.weight(.heavy)).foregroundStyle(Look.soft)
        }
    }
}
