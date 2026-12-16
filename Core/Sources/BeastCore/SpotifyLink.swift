import Foundation

/// 0.8: a list's music is a Spotify playlist. The owner pastes Spotify's "Copy link"; the list keeps the playlist
/// as "spotify:playlist:<id>".
public enum SpotifyLink {
    private static let prefix = "spotify:playlist:"

    /// Spotify's ids are exactly 22 letters and digits (a shorter rule would fire while a link is still being typed).
    private static func isID<S: StringProtocol>(_ id: S) -> Bool {
        id.count == 22 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    /// A playlist's web link: open.spotify.com/…/playlist/<id>, the id not running on into more letters.
    private static let webLink = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9.\-])open\.spotify\.com/(?:[A-Za-z0-9_\-]+/)*playlist/([A-Za-z0-9]{22})(?![A-Za-z0-9])"#, options: [.caseInsensitive])
    /// Spotify's own spelling: spotify:playlist:<id> (also spotify:user:<name>:playlist:<id>).
    private static let ownLink = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9])spotify:(?:user:[^:\s]+:)?playlist:([A-Za-z0-9]{22})(?![A-Za-z0-9])"#, options: [])
    /// Spotify's short share links (spotify.link/…, spotify.app.link/…): they must be followed to find the playlist.
    private static let shortForm = try! NSRegularExpression(
        pattern: #"https://spotify(?:\.app)?\.link/[A-Za-z0-9_\-]+"#, options: [.caseInsensitive])

    /// Finds the playlist in what the owner pasted: https://open.spotify.com/playlist/<id>?si=… (also with
    /// /intl-xx/ or /user/…/ before it) or spotify:playlist:<id> — alone or with words around it, as Spotify's
    /// "Share" text has them. Gives "spotify:playlist:<id>", built anew from the 22 letters and digits found.
    /// A song, an album, another site, plain words, or a link still being typed → nil.
    public static func playlistURI(from text: String) -> String? {
        let whole = NSRange(text.startIndex..., in: text)
        for rule in [webLink, ownLink] {
            if let hit = rule.firstMatch(in: text, range: whole), let r = Range(hit.range(at: 1), in: text), isID(text[r]) {
                return prefix + text[r]
            }
        }
        return nil
    }

    /// A short share link in the text (https://spotify.link/…), when there is no full playlist link in it.
    public static func shortLink(in text: String) -> URL? {
        guard playlistURI(from: text) == nil,
              let hit = shortForm.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(hit.range, in: text) else { return nil }
        return URL(string: String(text[r]))
    }

    /// Exactly "spotify:playlist:<22 letters and digits>" — what a list may keep and what is ever handed to Spotify.
    public static func isPlaylistURI(_ text: String) -> Bool {
        text.hasPrefix(prefix) && isID(text.dropFirst(prefix.count))
    }

    /// The playlist's web address, for asking Spotify its name.
    public static func webURL(of uri: String) -> URL? {
        guard isPlaylistURI(uri) else { return nil }
        return URL(string: "https://open.spotify.com/playlist/\(uri.dropFirst(prefix.count))")
    }
}
