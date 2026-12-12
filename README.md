# Window Bar

A widget for the Omarchy bar that shows every window on your workspace at a glance, even the ones scrolled off screen. Click one to go to it.

Window Bar is made for Hyprland's scrolling layout, where windows sit side by side in a row longer than the screen. It draws the whole row in miniature: each window is a block in proportion to its size, with its app's icon. A frame above and below marks the part your screen shows, the active window is brightest, and windows off screen are faintest.

![Window Bar on the bar](preview.png)

It follows your theme, draws in the bar's own text colour, and runs nothing in the background: it redraws only when Hyprland reports a change.

## Install

```bash
omarchy plugin add https://github.com/nearcritical/omarchy-window-bar
omarchy bar put io.github.nearcritical.window-bar --section left
```

It works best just right of the workspace numbers.

**Top and bottom bars only.** On a bar at the left or right edge it stays hidden: a row of windows does not read as a column.

## What it shows

- One block per tiled window on the workspace on show; floating windows are left out. A workspace with no windows shows nothing.
- Stacked windows share their column's width, one above the other.
- While the scratchpad is on show, its windows instead, sliding in from the top.
- The app's icon in the middle of each block, full strength on the active window and faded on the rest. It shrinks to fit a narrow block, and a block too small for it (two windows stacked in one column) stays plain.
- Hover over a block for the app's name and the window's title.
- A click focuses the window, which scrolls it into view.

## A window with no icon

The icon comes from the app's launcher entry, the same `.desktop` file the app launcher shows. Installed apps and web apps installed with `omarchy webapp install` have one, so they get their icon. A window without one is drawn as a plain block, with its name still on hover. This happens for:

- A website opened as an app window without being installed as a web app.
- An app that opens its own window but has no launcher entry, such as a site a plugin opens for you.
- An app whose entry Omarchy ships but never put in your own launcher folder. Herdr is one on some installs.

Window Bar does not fetch icons from websites or read your browser's files to fill the gap. To give such a window its icon, add a launcher entry for it. The quickest way is to ask your coding agent, with the window open:

> The Window Bar shows no icon for one of my windows. Find its window class with `hyprctl clients`, then give it a launcher entry in `~/.local/share/applications/` whose `StartupWMClass` is that class and whose `Icon` is the app's icon. If Omarchy already ships an entry for it in `$OMARCHY_PATH/applications/`, copy that one. For a website, use the site's own icon, saved beside the entry, and add `NoDisplay=true` if I don't want it in the app launcher. Then restart the bar with `omarchy restart shell`.

The bar reads launcher entries when it starts, so a new one shows after that restart.

## Settings

On the widget's entry in `~/.config/omarchy/shell.json`, each optional:

| Setting | Default | What it does |
|---|---|---|
| `unit` | `52` | Pixels one screen width takes on the strip, from 8 to 400; a half-width window is half of this. |
| `maxWidth` | `260` | Widest the strip grows, from 40 to 2000 pixels; a longer row is squeezed to fit. |
| `keepPointer` | `true` | Keep the pointer on the bar when you click a block. Hyprland normally moves the pointer to the window it focuses; with this on, Window Bar turns that off for the moment of the click and then puts your own `cursor:no_warps` setting back as it was. |

A value out of range, or of the wrong type, is ignored and the default used.

```bash
omarchy bar set io.github.nearcritical.window-bar maxWidth 320
omarchy bar set io.github.nearcritical.window-bar keepPointer false --json
```

## Redrawing after a swap

Hyprland sends no event when two windows swap places, so the strip may lag behind a swap until the next focus change. A swap binding can send one itself: in `~/.config/hypr/bindings.lua`, end the command of each swap binding with

```bash
; hyprctl dispatch 'hl.dsp.event("window-bar")' >/dev/null
```

## Remove

Take it off the bar, then `omarchy plugin remove io.github.nearcritical.window-bar`.
