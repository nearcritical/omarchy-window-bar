#!/usr/bin/env bash
# The bar shows a hover label only for an item that says the pointer is on it:
# Bar.showTooltip checks target.tooltipHovered === true, as Omarchy's own
# WidgetButton sets it. A block without that property gets no label at all
# (2026-12-11).
set -u
f="$(dirname "$0")/../Strip.qml"
if grep -q 'readonly property bool tooltipHovered: blockMouse.containsMouse' "$f" \
   && grep -q 'showTooltip(block,' "$f"; then
  echo "ok   block reports tooltipHovered to the bar"
else
  echo "FAIL block never reports tooltipHovered, so the bar shows no label"; exit 1
fi
# Icons are sized by the window's pixel ratio. Screen.devicePixelRatio is a
# whole number on Wayland (2 at a scale of 1.6), so icons were loaded too
# large and shrunk soft (2026-12-13).
if cat "$f" "${f%Strip.qml}BarWidget.qml" | grep -v '//' | grep -q 'Screen\.devicePixelRatio' || ! grep -q 'window\.devicePixelRatio' "${f%Strip.qml}BarWidget.qml"; then
  echo "FAIL icons are not sized by the window's own pixel ratio"; exit 1
else
  echo "ok   icons are sized by the window's pixel ratio"
fi
