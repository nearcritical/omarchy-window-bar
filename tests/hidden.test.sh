#!/usr/bin/env bash
# Windows hidden by a "show desktop" key, on Omarchy's own bar in a Hyprland
# nobody sees: the strip stays as outlines without the frame, and a real click
# brings the windows back and leaves the pointer on the bar.
# Needs two things this plugin does not ship, and is skipped without them:
#   HIDDEN_HYPRLAND  a script that runs a command inside such a Hyprland, with
#                    a writable folder $OUT as its home and $RES as the screen
#   HIDE_COMMAND     the program that hides the windows of workspace N on
#                    special:deskN and brings them back when run again
# SHOTS=<folder> keeps the pictures, THEME=<name> picks the theme. Counts and positions exact.
set -u
[[ -x ${HIDDEN_HYPRLAND:-} && -x ${HIDE_COMMAND:-} ]] || { echo "SKIPPED: HIDDEN_HYPRLAND or HIDE_COMMAND not set"; exit 0; }
work=$(mktemp -d "${TMPDIR:-/tmp}/wb-test.XXXX"); trap 'rm -rf "$work"' EXIT
[[ $work == /tmp/* ]] && { rm -rf "$work"; work=$(mktemp -d "$HOME/.cache/wb-test.XXXX"); }   # its /tmp is its own
here=$(cd "$(dirname "$0")" && pwd)
OUT="$work" RES=3840x2160 timeout 150 "$HIDDEN_HYPRLAND" bash "$here/hidden-inner.sh" "$HIDE_COMMAND" "${OMARCHY_PATH:-/usr/share/omarchy}" "${THEME:-nord}" > "$work/out" 2>&1
grep -E '^(ok|FAIL|END)' "$work/out"
[[ -n ${SHOTS:-} ]] && cp "$work"/*.png "$work"/out "$work"/qs.log "$SHOTS"
grep -q '^END$' "$work/out" || { echo "FAIL the session did not finish"; tail -15 "$work/out"; exit 1; }
! grep -q '^FAIL' "$work/out"
