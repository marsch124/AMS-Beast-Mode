// Prints the window numbers of a running copy of the app (one per line, largest first), for `screencapture -l`.
// Usage: swift Tools/window_id.swift <pid>
import CoreGraphics
import Foundation

guard CommandLine.arguments.count > 1, let pid = Int(CommandLine.arguments[1]) else { exit(2) }
// On-screen windows first. When Martin is in another Space (a full-screen app), the copy's window is on no
// screen: then every window of the copy is taken — `screencapture -l` can still picture it (26 Nov 2026).
func windows(_ options: CGWindowListOption) -> [[String: Any]] {
    (CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []).filter { ($0[kCGWindowOwnerPID as String] as? Int) == pid }
}
var all = windows([.optionOnScreenOnly, .excludeDesktopElements])
if all.isEmpty { all = windows([.optionAll]) }
var found: [(id: Int, area: Double)] = []
for w in all {
    guard (w[kCGWindowOwnerPID as String] as? Int) == pid, (w[kCGWindowLayer as String] as? Int) == 0,
          let id = w[kCGWindowNumber as String] as? Int, let b = w[kCGWindowBounds as String] as? [String: Any],
          let width = b["Width"] as? Double, let height = b["Height"] as? Double, width > 200, height > 150 else { continue }
    found.append((id, width * height))
}
for w in found.sorted(by: { $0.area > $1.area }) { print(w.id) }
