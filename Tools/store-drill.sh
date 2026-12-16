#!/bin/bash
# Runs the store drill: the real saving code against real files in a throwaway folder (two "devices" on one file,
# an unreadable file, a damaged file, restore, removed lists, the change log). Prints one PASS/FAIL line per check.
#   Tools/store-drill.sh         (builds a debug Mac copy first; opens no window; touches no real data)
# The app must call `StoreDrill.runIfAsked()` first thing at its start (in a `#if DEBUG`).
set -e
cd "$(dirname "$0")/.."
xcodegen generate >/dev/null
xcodebuild -project AMSBeastMode.xcodeproj -scheme AMSBeastMode -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error|BUILD (SUCCEEDED|FAILED)"
OUT="${TMPDIR:-/tmp}/amsbeastmode-store-drill.txt"; rm -f "$OUT"
APP=$(ls -d build/Build/Products/Debug/*.app | head -1)
BIN="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
"$BIN" "-storeDrill:$OUT" >/dev/null 2>&1 & PID=$!
for i in $(seq 1 90); do kill -0 $PID 2>/dev/null || break; sleep 1; done
if kill -0 $PID 2>/dev/null; then kill -9 $PID; echo "FAIL  the drill hung (a hanging check is a failed check)"; exit 99; fi
cat "$OUT"
grep -q "ALL .* CHECKS PASSED" "$OUT"
