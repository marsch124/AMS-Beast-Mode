#!/bin/bash
# Takes pictures of every screen on an iPhone simulator, with invented lists, by day and by night.
#   Tools/sim-pictures.sh <simulator id> <out folder>
set -e
cd "$(dirname "$0")/.."
SIM="$1"; OUT="$2"; mkdir -p "$OUT"
ID=com.schabbauer.AMSBeastMode
shot() { # shot <name> <args…>
  n=$1; shift
  xcrun simctl terminate "$SIM" $ID 2>/dev/null || true
  xcrun simctl launch "$SIM" $ID -uiTesting -sample "$@" >/dev/null
  sleep 3
  xcrun simctl io "$SIM" screenshot "$OUT/$n.png" 2>/dev/null
}
for look in dark light; do
  xcrun simctl ui "$SIM" appearance $look
  shot splash-$look -splash
  shot lists-$look
  shot list-$look -open:list
  shot run-$look -running
  shot summary-$look -summary
  shot log-$look -open:log
  shot settings-$look -open:settings
  shot guide-$look -open:guide
  shot news-$look -open:news
done
