import Foundation

/// 0.7: the app's one store and its one run centre, for the parts that are not screens
/// (Siri and Shortcuts, the music, a list file that arrives). Set once when the app starts.
@MainActor
enum AppHandles {
    static weak var store: Store?
    static weak var runs: RunCenter?
}
