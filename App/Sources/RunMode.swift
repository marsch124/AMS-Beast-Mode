import Foundation

// MARK: - Run modes (tests and pictures)

/// What the app was started with. "-uiTesting" = a test or picture run: a fresh throwaway folder and its own settings,
/// never the real lists. With it: "-sample" (invented lists), "-needsUpdate", "-saveProblem", "-waitingForCloud".
enum RunMode {
    private static let args = ProcessInfo.processInfo.arguments
    static let isUITest = args.contains("-uiTesting")
    static func has(_ name: String) -> Bool { args.contains("-\(name)") }
    /// The value of "-name value" or "-name:value". The colon form is for pictures on the Mac, where a bare word
    /// after a flag can reach the app as a file to open (then it shows no window at all).
    static func value(_ name: String) -> String? {
        if let hit = args.first(where: { $0.hasPrefix("-\(name):") }) { return String(hit.dropFirst(name.count + 2)) }
        guard let i = args.firstIndex(of: "-\(name)"), i + 1 < args.count, !args[i + 1].hasPrefix("-") else { return nil }
        return args[i + 1]
    }
    /// "-open:lists" opens a part directly, for tests and pictures.
    static var openKey: String? { isUITest ? value("open") : nil }
    /// "-show:listForm" puts a sheet or a deeper screen on the window. Each part reads its own keys.
    static var showKey: String? { isUITest ? value("show") : nil }
    /// The iPhone/iPad edition running on a Mac (TestFlight offers it beside the real Mac edition).
    static var isPhoneEditionOnMac: Bool {
        #if os(iOS)
        return ProcessInfo.processInfo.isiOSAppOnMac
        #else
        return false
        #endif
    }
    static var isMac: Bool {
        #if os(macOS)
        return true
        #else
        return false
        #endif
    }
}
