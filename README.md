# AMS Beast Mode

Up to 7 lists of up to 7 timed tasks, run in one go as "a Beast Mode": one task at a time, ticked off against a big clock.
A list has a start time, repeats on chosen weekdays every 1 to 4 weeks, has its own reminders and can show in Apple Calendar.
A log keeps every finished Beast Mode. One app for iPhone and Mac; the data lives in the owner's iCloud.

- `Core/` - the Swift package **BeastCore**: the records and every rule, no screens. `swift test --package-path Core`.
- `App/` - the SwiftUI app (iOS and macOS). `Shared/` - colours and the Lock Screen types. `Widget/` - the Lock Screen clock (iPhone).
- `Docs/SPEC.md` - the written specification: every detail and rule. `Docs/what-to-test/` - the TestFlight notes, one per version.
- `Tools/` - `make-icon.swift` draws the app icon; `store-drill.sh` runs the saving code against throwaway files.

Build: `xcodegen generate`, then open `AMSBeastMode.xcodeproj` and build the scheme `AMSBeastMode`.

Nothing real is in this repository: every list, task and picture is invented.
