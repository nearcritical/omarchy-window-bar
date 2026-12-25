#!/usr/bin/env bash
# The hover card, floating windows and the roll, on Omarchy's own bar in a
# Hyprland nobody sees. The case that matters is a window scrolled off screen:
# Hyprland gives no picture of it, so the one from when it left must be there.
# Needs HIDDEN_HYPRLAND, as hidden.test.sh does, and is skipped without it.
# SHOTS=<folder> keeps the pictures, THEME=<name> picks the theme. Exact.
set -u
[[ -x ${HIDDEN_HYPRLAND:-} ]] || { echo "SKIPPED: HIDDEN_HYPRLAND not set"; exit 0; }
work=$(mktemp -d "$HOME/.cache/wb-test.XXXX"); trap 'rm -rf "$work"' EXIT   # /tmp in there is its own
here=$(cd "$(dirname "$0")" && pwd)
OUT="$work" RES=3840x2160 timeout 170 "$HIDDEN_HYPRLAND" bash "$here/pictures-inner.sh" "${OMARCHY_PATH:-/usr/share/omarchy}" "${THEME:-nord}" > "$work/out" 2>&1
grep -E '^(ok|FAIL|END)' "$work/out"
[[ -n ${SHOTS:-} ]] && cp "$work"/*.png "$work"/out "$work"/qs.log "$SHOTS"
grep -q '^END$' "$work/out" || { echo "FAIL the session did not finish"; tail -15 "$work/out"; exit 1; }
! grep -q '^FAIL' "$work/out"
