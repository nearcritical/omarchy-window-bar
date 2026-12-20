# Window Bar

A widget for the Omarchy bar that shows every window on your workspace at a glance, even the ones scrolled off screen. Click one to go to it.

Window Bar is made for Hyprland's scrolling layout, where windows sit side by side in a row longer than the screen. It draws the whole row in miniature: each window is a block in proportion to its size, with its app's icon. A frame above and below marks the part your screen shows, the active window stands out most, and windows off screen are faintest.

![Window Bar on the bar](preview.png)

It follows your theme, draws in the bar's own text color, and runs nothing in the background: it redraws only when Hyprland reports a change.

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
- While the scratchpad is on show, its windows instead, sliding in from the top, in your theme's accent color so it is not taken for a workspace.
- The app's icon in the middle of each block, in the bar's own colors: its shape from Omarchy's icon templates, or, for an app Omarchy has not drawn, its own icon in gray. The block behind it shows which window is active. It shrinks to fit a narrow block, and a block too small for it (two windows stacked in one column) stays plain.
- Hover over a block for the app's name and the window's title.
- A click focuses the window, which scrolls it into view.
- Drag a block along the strip to move its window along the row; a line shows where it will land. Windows stacked in one column move together. This needs the scrolling layout.
- If you hide your windows with a "show desktop" key, an outline for each hidden one, once you set it up (below).

## A window with no icon

The icon comes from the app's launcher entry, the same `.desktop` file the app launcher shows. Installed apps and web apps installed with `omarchy webapp install` have one, so they get their icon. A window without one is drawn as a plain block, with its name still on hover. This happens for:

- A website opened as an app window without being installed as a web app.
- An app that opens its own window but has no launcher entry, such as a site a plugin opens for you.
- An app whose entry Omarchy ships but never put in your own launcher folder. Herdr is one on some installs.

Window Bar does not fetch icons from websites or read your browser's files to fill the gap. To give such a window its icon, add a launcher entry for it. The quickest way is to ask your coding agent, with the window open:

> The Window Bar shows no icon for one of my windows. Find its window class with `hyprctl clients`, then give it a launcher entry in `~/.local/share/applications/` whose `StartupWMClass` is that class and whose `Icon` is the app's icon. If Omarchy already ships an entry for it in `$OMARCHY_PATH/applications/`, copy that one. For a website, use the site's own icon, saved beside the entry, and add `NoDisplay=true` if I don't want it in the app launcher. Then restart the bar with `omarchy restart shell`.

The bar reads launcher entries when it starts, so a new one shows after that restart.

The shapes are Omarchy's. `shapes/` holds this plugin's own for three apps, drawn for the bar's size: a ram's head for Herdr, a version of Omarchy's Ghostty, and one for Strata from its own logo, with the licenses beside them.

### A shape of your own

An app without a shape shows its own icon in gray, which can come out darker than the rest. You can give it a shape, or replace one you don't like. The quickest way is to ask your coding agent, with the app's window open:

> The Window Bar shows one of my apps as a gray picture, and I want a one-color shape for it instead. Ask me which app, then find its window class with `hyprctl clients` and its launcher entry, and look at the icon the entry names. Draw a simple version of it as an SVG: one bold shape that fills a square and still reads at 20 pixels, colored `{{ icon_main }}`, with any detail on top colored `{{ icon_mark }}`. Use no other colors, no text, no clip paths and no filters. Save it as `~/.config/omarchy/icons/papercraft/<name>.svg.tpl`, where `<name>` is the entry's `Icon`, or, if that is a picture file, the file's name without its ending. Show me the result at 20 pixels, then tell me to restart the bar with `omarchy restart shell`.

That folder is Omarchy's own place for your icons, so Omarchy also uses the drawing elsewhere the next time you change theme.

To have every app's own icon in its own colors instead, turn `oneColor` off below.

## Settings

On the widget's entry in `~/.config/omarchy/shell.json`, each optional:

| Setting | Default | What it does |
|---|---|---|
| `unit` | `52` | Pixels one screen width takes on the strip, from 8 to 400; a half-width window is half of this. |
| `maxWidth` | `260` | Widest the strip grows, from 40 to 2000 pixels; a longer row is squeezed to fit. |
| `oneColor` | `true` | Draw app icons in the bar's own colors. Off, each app's own icon is shown in full color. |
| `keepPointer` | `true` | Keep the pointer on the bar when you click a block. Hyprland normally moves the pointer to the window it focuses; with this on, Window Bar turns that off for the moment of the click and then puts your own `cursor:no_warps` setting back as it was. |

A value out of range, or of the wrong type, is ignored and the default used.

Each takes effect at once:

```bash
omarchy bar set io.github.nearcritical.window-bar unit 60 --json
omarchy bar set io.github.nearcritical.window-bar maxWidth 320 --json
omarchy bar set io.github.nearcritical.window-bar keepPointer false --json
omarchy bar set io.github.nearcritical.window-bar oneColor false --json
```

## Hidden windows

Hyprland cannot minimize a window, so a "show desktop" key usually runs a script that moves a workspace's windows to a special workspace and back. The workspace then looks empty. Tell Window Bar where the windows go and it keeps them on the strip: each is an outline with its icon, with no frame, since none of them is on your screen. A window you open meanwhile is an ordinary filled block in front of them. Hidden floating windows are shown too, after the others.

Two settings, both off until you set them:

| Setting | Default | What it does |
|---|---|---|
| `hiddenWorkspace` | `""` | The special workspace the windows go to, by the name `hyprctl clients` gives it. `{id}` stands for the number of the workspace they came from. |
| `hiddenCommand` | `[]` | What a click on an outline runs to bring the windows back: a program and its arguments, as a list. A program on its own can be plain text. Without it, a click opens the special workspace instead. |

For a script called `show-desktop` that moves the windows of workspace 2 to `special:desk2`, and brings them back when it runs again:

```bash
omarchy bar set io.github.nearcritical.window-bar hiddenWorkspace 'special:desk{id}'
omarchy bar set io.github.nearcritical.window-bar hiddenCommand show-desktop
```

## Redrawing after a swap

Hyprland sends no event when two windows swap places, so the strip may lag behind a swap until the next focus change. A swap binding can send one itself: in `~/.config/hypr/bindings.lua`, end the command of each swap binding with

```bash
; hyprctl dispatch 'hl.dsp.event("window-bar")' >/dev/null
```

## Remove

Take it off the bar, then `omarchy plugin remove io.github.nearcritical.window-bar`.
