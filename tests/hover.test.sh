#!/usr/bin/env bash
# The bar shows a hover label only for an item that says the pointer is on it:
# Bar.showTooltip checks target.tooltipHovered === true, as Omarchy's own
# WidgetButton sets it. A block without that property gets no label at all
# (2026-12-11).
set -u
f="$(dirname "$0")/../BarWidget.qml"
if grep -q 'readonly property bool tooltipHovered: blockMouse.containsMouse' "$f" \
   && grep -q 'showTooltip(block,' "$f"; then
  echo "ok   block reports tooltipHovered to the bar"
else
  echo "FAIL block never reports tooltipHovered, so the bar shows no label"; exit 1
fi
