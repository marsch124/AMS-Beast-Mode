#!/bin/bash
# A picture of the Mac debug copy with invented lists.   Tools/mac-picture.sh <derived data folder> <out.png> [launch switches…]
#   night: add  -AppleInterfaceStyle Dark
# A sheet is its own window: every window of the copy is saved (out.png, out-2.png, …), largest first.
# The copy is stopped with kill <its own pid> — never pkill.
set -e
DD="$1"; OUT="$2"; shift 2
BIN="$DD/Build/Products/Debug/AMS Beast Mode.app/Contents/MacOS/AMSBeastMode"
[ -x "$BIN" ] || { echo "no debug copy at $BIN"; exit 1; }
"$BIN" -uiTesting -sample "$@" >/dev/null 2>&1 &
PID=$!
trap 'kill "$PID" 2>/dev/null || true' EXIT
sleep "${WAIT:-5}"
N=0
for WID in $(swift "$(dirname "$0")/window_id.swift" "$PID"); do
  N=$((N + 1))
  if [ "$N" = 1 ]; then F="$OUT"; else F="${OUT%.png}-$N.png"; fi
  screencapture -x -o -l "$WID" "$F" && echo "saved $F"
done
kill "$PID" 2>/dev/null || true
[ "$N" -gt 0 ] || { echo "no window found"; exit 1; }
