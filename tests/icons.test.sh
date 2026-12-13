#!/usr/bin/env bash
# The icon each app gets, through the bar's own engine, off screen: the user's
# shape (for a launcher naming a picture file, under the picture's name), this
# plugin's shape, Omarchy's shape, the app's own picture, or none. A shape that
# is not found must fall through to the next, not leave the block empty.
# Needs qs and Omarchy; without them it is skipped. Exact comparisons.
set -u
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
command -v qs >/dev/null && [[ -d $omarchy/icons/papercraft ]] || { echo "SKIPPED: no qs or no Omarchy"; exit 0; }
here=$(cd "$(dirname "$0")" && pwd); work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$work/cfg" "$work/home/.config/omarchy/icons/papercraft"
cp "$here/../shapes/com.mitchellh.ghostty.svg.tpl" "$work/home/.config/omarchy/icons/papercraft/Mine.svg.tpl"
 cp "$here/harness/icons.qml" "$work/cfg/shell.qml"; ln -s "$here/.." "$work/cfg/plugin"
run() {
  env -u WAYLAND_DISPLAY -u DISPLAY HOME="$work/home" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software OMARCHY_PATH="$omarchy" \
    ONE_COLOR="$1" PICTURE="$omarchy/icon.png" SHOT="$2" timeout 20 qs -p "$work/cfg" --no-color >"$work/log" 2>&1 </dev/null
  grep -o 'ICON .*' "$work/log"
}
check() {
  if [[ $2 == "$3" ]]; then echo "ok   $1"
  else echo "FAIL $1: got"; echo "$2"; grep -E 'WARN|ERROR' "$work/log" | tail -8; bad=1; fi
}
bad=0
check "every kind of icon is found and drawn at 20 pixels" "$(run 1 "${1:-$work/shot.png}")" 'ICON 0 shape ready 20
ICON 1 shape ready 20
ICON 2 shape ready 20
ICON 3 own none
ICON 4 own ready 20
ICON 5 shape ready 20'
# oneColor off: no shape at all, the user's own included, only apps' pictures.
# Named icons depend on what is installed, so only their kind is checked.
got=$(run 0 "$work/shot0.png")
check "oneColor off: no shapes" "$(grep -c shape <<<"$got")/$(grep -c own <<<"$got")" 0/6
check "oneColor off: an app's own picture is drawn" "$(grep 'ICON 4' <<<"$got")" "ICON 4 own ready 20"
exit $bad
