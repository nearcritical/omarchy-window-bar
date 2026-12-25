# Changelog

## 0.2.0 (2026-12-25)

- Hover over a block for a picture of the window, above its name and title. A window scrolled off screen shows as it last looked on screen, with the time. Pictures stay in memory (README, "Pictures"); `pictures` off leaves the name and title.
- Floating windows are on the strip, after the row. `floatingIgnore` leaves some out by title, `floating` off all of them.
- The strip rolls over when you change workspace, up to a higher number and down to a lower one. `roll` off changes it at once.
- The preview is animated, and shows the picture on hover and the roll.
- A maximized window keeps its own place on the strip. Its block used to cover the other windows' blocks, and the icons ran into each other.

## 0.1.6 (2026-12-20)

- Drag a block along the strip to move its window, or its column of stacked windows, along the row.
- Windows hidden by a "show desktop" key stay on the strip as outlines, and a click brings them back with the focus on the window you clicked. Off until you say where your key puts them: `hiddenWorkspace` and `hiddenCommand` (README, "Hidden windows").
- A click into a window that is partly off screen moves the frame with the view. It used to stay where it was when the pointer alone had already given that window the focus.
- While the scratchpad is open, its blocks and the frame are in the theme's accent color. They looked like any workspace's before.
- In a light theme, the active window's icon is light, on a darker block. Dark themes are unchanged.
- Herdr's shape is a ram's head with a large curled horn, so it can be told at the bar's size; it was the whole animal.
- Strata has a shape of its own, so it takes the bar's colors instead of showing as a gray picture.
- The README and this changelog use American spelling.

## 0.1.5 (2026-12-13)

- App icons are drawn in the bar's own colors, as the rest of the bar is: your own shape for the app if you have drawn one, else Omarchy's simplified one, else the app's own icon in gray (README, "A shape of your own"). `oneColor` off brings the colored icons back.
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
