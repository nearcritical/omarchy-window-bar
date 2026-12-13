# Changelog

## 0.1.5 (2026-12-13)

- App icons are drawn in the bar's own colours, as the rest of the bar is: your own shape for the app if you have drawn one, else Omarchy's simplified one, else the app's own icon in grey (README, "A shape of your own"). `oneColor` off brings the coloured icons back.
- Icons are no longer faded on windows other than the active one, which made them look fuzzy; the block's own shade still shows which window is active and what is on screen.
- App icons are sharp at a fractional scale such as 1.6. The fix in 0.1.3 used a pixel ratio that is rounded to a whole number there; the true one is used now, and each icon is drawn at exactly the pixels it is loaded at.
- `maxWidth` and `unit` work when set without `--json`, as the README showed: the number was saved as text and ignored.
- The preview shows both icon styles.

## 0.1.4 (2026-12-12)

- Description and README opening say first that it is a widget for the Omarchy bar; the description no longer names the scrolling layout.
- The preview shows the bar from its left edge: the Omarchy menu, the workspace numbers, then Window Bar.

## 0.1.3 (2026-12-12)

- App icons are sharp on a scaled screen: each is loaded at the size it is drawn, in the screen's own pixels, instead of a fixed 32 px shrunk to fit.
- A new preview image, shaped for the marketplace card.

## 0.1.2 (2026-12-12)

- A click on a window that has just closed no longer leaves pointer warps off: the put-back is armed before the setting changes, and a rejected focus no longer stops it.

## 0.1.1 (2026-12-12)

- Your warp setting is now put back by Hyprland itself, in the same command as the click, so the widget being unloaded or a command arriving late can no longer leave pointer warps off for the session.

## 0.1.0 (2026-12-11)

First version.

- A miniature of the tiled windows on the current workspace, each a block in proportion to its size, the active one strongest; a bar above and below marks the part of the row on screen.
- While the scratchpad is on show, its windows instead.
- A click on a block focuses that window; the pointer stays on the bar unless `keepPointer` is off, and your own warp setting is put back afterwards.
- The app's icon in each block, from its launcher entry, sized to the block and left out of blocks too small for it.
- Hover shows the app's name, then the window's title.
- Settings `unit`, `maxWidth` and `keepPointer`.
- Top and bottom bars only.
