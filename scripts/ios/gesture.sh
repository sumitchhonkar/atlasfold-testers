#!/usr/bin/env bash
# Gestures on the iOS simulator, positions in POINTS (as read on screen.py images).
#   gesture.sh tap X Y | long-press X Y | swipe X1 Y1 X2 Y2 | scroll down|up
#   gesture.sh back (left-edge swipe) | dismiss-sheet | enter | home | open | relaunch | url URL
set -euo pipefail
: "${UDID:?UDID missing}" "${APP_ID:?APP_ID missing}"
# AXe refuses an input when something else is at the point or the screen is still moving. Wait and try again, up
# to 3 times. After the last refusal, keep what AXe sees on the screen in results/ (encrypted with the rest, never
# printed: the workflow's logs are public).
axe() {
  local n out out2 a prev x="" y="" at=""
  for n in 1 2 3; do
    if out=$(command axe "$@" 2>&1); then [ -z "$out" ] || printf '%s\n' "$out"; return 0; fi
    case "$out" in *"input was refused"*) sleep 1 ;; *) printf '%s\n' "$out" >&2; return 1 ;; esac
  done
  # One more try, with AXe's full receipt (--verbose): it says why the input was refused.
  mkdir -p results
  if out2=$(command axe "$@" --verbose 2>&1); then
    { echo "== axe $* (done on the 4th try, with --verbose)"; echo "$out2" | head -c 20000; echo; } >> results/axe-refusals.txt || true
    echo "done on the 4th try: $1"
    return 0
  fi
  for a in "$@"; do case "$prev" in -x) x=$a ;; -y) y=$a ;; esac; prev=$a; done
  [ -z "$x" ] || [ -z "$y" ] || at=$(command axe describe-ui --point "$x,$y" --udid "$UDID" 2>&1 | head -c 4000 || true)
  {
    echo "== axe $*"; echo "$out"
    echo "-- receipt (--verbose):"; echo "$out2" | head -c 20000
    [ -z "$at" ] || { echo "-- element at the point ($x,$y):"; echo "$at"; }
    echo "-- screen tree:"; command axe describe-ui --udid "$UDID" 2>&1 | head -c 60000; echo
  } >> results/axe-refusals.txt || true
  printf '%s\n' "$out" >&2
  return 1
}
size() {
  W=$(cat "${RUNNER_TEMP:-/tmp}/width_points" 2>/dev/null || echo 390)
  H=$(python3 -c "import glob,os;from PIL import Image
f=sorted(glob.glob('results/**/*.png',recursive=True),key=os.path.getmtime)
print(Image.open(f[-1]).size[1] if f else 844)" 2>/dev/null || echo 844)
}
case "${1:-}" in
  tap) axe tap -x "$2" -y "$3" --udid "$UDID" ;;
  long-press) axe touch -x "$2" -y "$3" --down --up --delay 1 --udid "$UDID" ;;
  swipe) axe swipe --start-x "$2" --start-y "$3" --end-x "$4" --end-y "$5" --duration 0.5 --udid "$UDID" ;;
  scroll) size; x=$((W / 2))
    if [ "${2:-down}" = down ]; then axe swipe --start-x $x --start-y $((H * 3 / 4)) --end-x $x --end-y $((H / 4)) --duration 0.5 --udid "$UDID"
    else axe swipe --start-x $x --start-y $((H / 4)) --end-x $x --end-y $((H * 3 / 4)) --duration 0.5 --udid "$UDID"; fi ;;
  back) size; axe gesture swipe-from-left-edge --screen-width "$W" --screen-height "$H" --udid "$UDID" ;;
  dismiss-sheet) size; axe swipe --start-x $((W / 2)) --start-y $((H / 6)) --end-x $((W / 2)) --end-y $((H * 5 / 6)) --duration 0.6 --udid "$UDID" ;;
  enter) axe key 40 --udid "$UDID" ;;
  home) axe button home --udid "$UDID" ;;
  open) xcrun simctl launch "$UDID" "$APP_ID" >/dev/null ;;
  relaunch) xcrun simctl terminate "$UDID" "$APP_ID" >/dev/null 2>&1 || true; sleep 1; xcrun simctl launch "$UDID" "$APP_ID" >/dev/null; sleep 5 ;;
  url) xcrun simctl openurl "$UDID" "$2" ;;
  *) echo "unknown gesture: ${1:-}"; exit 2 ;;
esac
sleep 1
echo "done: $*"
