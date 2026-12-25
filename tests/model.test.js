// Run: node tests/model.test.js
// All comparisons are exact: the model returns whole pixels.
const assert = require("node:assert/strict")
const { layout, cutOff, unmaximized } = require("../Model.js")

const view = { x: 0, y: 26, w: 2400, h: 1324 }
const opts = { height: 16, unit: 52, maxWidth: 260 }
const win = (address, x, w, y = 39, h = 1298) => ({ address, x, y, w, h })

// The reason the widget exists: a window off to the right must be marked off
// screen and the frame must stop short of it. (Workspace 1 on 2026-12-05:
// herdr filling the screen, a terminal hidden to its right.)
{
  const out = layout([win("herdr", 13, 2374), win("term", 2403, 1179)], view, opts)
  assert.deepEqual(out.blocks.map(b => b.onScreen), [true, false])
  assert.equal(out.frame.x, 0)
  assert.equal(out.frame.w, 52)
  assert.ok(out.blocks[1].x >= out.frame.x + out.frame.w, "the hidden window sits outside the frame")
  assert.ok(out.width > out.frame.w, "the strip extends past the frame on the side with hidden windows")
}

// Only a window that crosses an edge can be scrolled by a click into it; the
// bar asks Hyprland again and again for as long as this says yes, so a window
// in full view, or off by a pixel of rounding, must say no.
{
  assert.equal(cutOff(win("half off to the left", -1187, 2374), view), true)
  assert.equal(cutOff(win("half off to the right", 1208, 2374), view), true)
  assert.equal(cutOff(win("in full view", 13, 2374), view), false)
  assert.equal(cutOff(win("rounding", -1, 2402), view), false)
  assert.equal(cutOff(win("no screen yet", -1187, 2374), null), false)
}

// Windows hidden on the left push the frame to the right, so the side is readable.
{
  const out = layout([win("a", -1187, 1179), win("b", 13, 1179), win("c", 1208, 1179)], view, opts)
  assert.deepEqual(out.blocks.map(b => b.onScreen), [false, true, true])
  assert.equal(out.frame.x, 26)
  assert.equal(out.blocks[0].x, 0)
}

// Everything on screen (a tiling workspace, or one window alone): the frame
// is still drawn and spans the whole strip, so the strip looks the same on
// every workspace and a lone window does not read as unselected.
{
  const one = layout([win("only", 13, 2374)], view, opts)
  assert.deepEqual(one.frame, { x: 0, w: 52 })
  assert.equal(one.width, 52)
  const out = layout([win("a", 13, 1179), win("b", 1208, 1179)], view, opts)
  assert.deepEqual(out.frame, { x: 0, w: 52 })
  assert.deepEqual(out.blocks.map(b => b.onScreen), [true, true])
  assert.equal(out.width, 52)
}

// A maximized window (Super+Alt+F) covers the others but keeps its place in the
// row: drawn as reported, its block lay over the others' and the icons ran into
// each other. (The scratchpad on 2026-12-23: Chrome maximized, left of a PDF.)
{
  const full = w => ({ ...w, full: true })
  const at = w => [w.x, w.y, w.w, w.h]
  const pdf = win("pdf", 1208, 1179), chrome = full(win("chrome", 13, 2374))
  const wins = unmaximized([pdf, chrome], view)
  assert.deepEqual(at(wins[1]), [13, 39, 1195, 1298])
  assert.equal(wins[0], pdf)
  const out = layout(wins, view, opts)
  assert.deepEqual(out.blocks.map(b => b.address), ["chrome", "pdf"])
  assert.ok(out.blocks[0].x + out.blocks[0].w <= out.blocks[1].x, "the blocks do not overlap")
  assert.deepEqual(out.frame, { x: 0, w: 52 })

  // In the middle of three, and as the lower half of a column.
  assert.deepEqual(at(unmaximized([win("a", 13, 780), chrome, win("c", 1607, 780)], view)[1]), [793, 39, 814, 1298])
  assert.deepEqual(at(unmaximized([win("a", 13, 1179), win("b", 1208, 1179, 39, 640), chrome], view)[2]), [1192, 679, 1195, 658])

  // Nothing beneath it, not maximized, or no room left: as reported.
  assert.deepEqual(at(unmaximized([chrome], view)[0]), [13, 39, 2374, 1298])
  assert.deepEqual(at(unmaximized([chrome, win("off screen", 2403, 1179)], view)[0]), [13, 39, 2374, 1298])
  assert.deepEqual(at(unmaximized([win("wide", 13, 2374), pdf], view)[0]), [13, 39, 2374, 1298])
  assert.deepEqual(at(unmaximized([chrome, win("all", 13, 2374)], view)[0]), [13, 39, 2374, 1298])
  assert.deepEqual(unmaximized([chrome], null), [chrome])
}

// Order follows the screen, left to right, whatever order Hyprland lists them in.
{
  const out = layout([win("right", 1208, 1179), win("left", 13, 1179)], view, opts)
  assert.deepEqual(out.blocks.map(b => b.address), ["left", "right"])
}

// Two windows stacked in one column share its height and do not overlap.
{
  const out = layout([win("top", 13, 1179, 39, 644), win("bottom", 13, 1179, 693, 644)], view, opts)
  const [top, bottom] = out.blocks
  assert.equal(top.x, bottom.x)
  assert.ok(top.y + top.h <= bottom.y, "stacked windows must not overlap")
  assert.ok(bottom.y + bottom.h <= opts.height)
}

// A long row is squeezed to the cap instead of growing without limit.
{
  const many = []
  for (let i = 0; i < 12; i++) many.push(win("w" + i, 13 + i * 1195, 1179))
  const out = layout(many, view, opts)
  assert.ok(out.width <= opts.maxWidth)
  assert.equal(out.blocks.length, 12)
  assert.ok(out.blocks.every(b => b.w >= 3), "every window keeps a visible sliver")
}

// Nothing to draw must not throw: an empty workspace, or a monitor not yet known.
assert.deepEqual(layout([], view, opts), { width: 0, blocks: [], frame: null })
assert.deepEqual(layout([win("a", 0, 100)], null, opts), { width: 0, blocks: [], frame: null })

console.log("model: all tests passed")

// The app icon fits the block it sits in. A quarter-width window is the case
// that matters: at 52 px a screen it is 12 px wide and must still get an
// icon, shrunk to leave a pixel either side, not one spilling over its
// neighbours. Two windows stacked in one column get none.
{
  const { iconSize } = require("../Model.js")
  const quarter = layout([win("q", 13, 588)], view, opts).blocks[0]
  assert.equal(quarter.w, 12)
  assert.equal(iconSize(quarter.w, quarter.h), 10)
  const full = layout([win("f", 13, 2374)], view, opts).blocks[0]
  assert.equal(iconSize(full.w, full.h), 12, "a wide block's icon stops at 12 px")
  const stacked = layout([win("t", 13, 2374, 39, 640)], view, opts).blocks[0]
  assert.equal(iconSize(stacked.w, stacked.h), 0, "a half-height block stays plain")
  assert.equal(iconSize(9, 16), 0, "below 8 px there is no icon")
  assert.equal(iconSize(10, 16), 8)
}

// An icon is loaded at the size it is drawn on the screen, in device pixels,
// so it is scaled once and stays sharp. Loaded at a fixed 32 and shrunk to
// 19.2 on a 1.6 display, it came out soft. Exact: whole
// pixels, rounded up so the picture is never stretched.
{
  const { iconSourceSize } = require("../Model.js")
  assert.equal(iconSourceSize(12, 1.6), 20, "12 px at 1.6 is 19.2, loaded at 20")
  assert.equal(iconSourceSize(12, 1), 12)
  assert.equal(iconSourceSize(10, 2), 20)
  assert.equal(iconSourceSize(0, 1.6), 0, "no icon, nothing loaded")
  assert.equal(iconSourceSize(12, undefined), 12, "an unknown ratio counts as 1")
}

// It is drawn at exactly the pixels it was loaded at: squeezed from 20 to 19.2
// it was blurred (2026-12-13). Compared to a billionth, for the division. The
// rounding up must not push it past its block.
{
  const { iconSize, iconSourceSize, iconDrawnSize } = require("../Model.js")
  for (const ratio of [1, 1.25, 1.333333, 1.5, 1.6, 1.666667, 2, undefined])
    for (let w = 3; w <= 60; w++) {
      const side = iconSize(w, 16), drawn = iconDrawnSize(side, ratio)
      assert.ok(Math.abs(drawn * (ratio || 1) - iconSourceSize(side, ratio)) < 1e-9, `${side} at ${ratio}`)
      assert.ok(drawn <= w, `icon wider than its ${w} px block at ${ratio}`)
    }
  assert.equal(iconDrawnSize(12, 1.6), 12.5)
}

// One-colour shapes. An icon name comes from a launcher entry, which any
// installer can write, so it must never lead to a file outside the two folders.
{
  const fs = require("node:fs"), path = require("node:path")
  const { shapePaths, shapeSvg } = require("../Model.js")
  assert.deepEqual(shapePaths("firefox", "/u", "/p", "/o"), ["/u/firefox.svg.tpl", "/p/firefox.svg.tpl", "/o/icons/papercraft/firefox.svg.tpl"])
  // A picture named like an app is not that app's icon: only the user can give it a shape.
  assert.deepEqual(shapePaths("/a/My-App.png", "/u", "/p", "/o"), ["/u/My-App.svg.tpl"])
  for (const bad of ["", null, "/", "/a/..", "/a/.b.png", "../x", "a/b", ".hidden"]) assert.deepEqual(shapePaths(bad, "/u", "/p", "/o"), [], String(bad))
  assert.equal(shapeSvg('<svg a="{{ icon_main }}" b="{{icon_mark}}" c="{{ icon_body }}"/>', "#111111", "#222222"), '<svg a="#111111" b="#222222" c="none"/>')
  // A role Omarchy adds later: the app's own icon, not a shape missing a piece.
  assert.equal(shapeSvg('<svg a="{{ icon_new }}"/>', "#111111", "#222222"), "")
  assert.equal(shapeSvg("", "#111111", "#222222"), "")
  const own = path.join(__dirname, "../shapes"), omarchy = "/usr/share/omarchy/icons/papercraft"
  for (const dir of [own, omarchy]) for (const f of fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => f.endsWith(".tpl")) : []) {
    const t = fs.readFileSync(path.join(dir, f), "utf8"), out = shapeSvg(t, "#111111", "#222222")
    assert.ok(out && !out.includes("{{"), f + " converts whole")
    // The bar's SVG engine ignores clip paths: ours must not rely on one.
    if (dir === own) assert.doesNotMatch(t, /clip-path=/, f)
  }
}

// The active window's icon is the lighter of the bar's two colours, and must
// read on its block: at least 3 to 1 in Jade Light, where the former half
// strength gave a light icon 2.8.
{
  const { activeLook } = require("../Model.js")
  const c = h => ({ r: parseInt(h.slice(0, 2), 16) / 255, g: parseInt(h.slice(2, 4), 16) / 255, b: parseInt(h.slice(4, 6), 16) / 255 })
  const lum = c => [[c.r, .2126], [c.g, .7152], [c.b, .0722]].reduce((s, [v, k]) => s + k * (v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4), 0)
  const jade = [c("162E25"), c("D4E4DD")], nord = [c("d8dee9"), c("2e3440")]
  const on = activeLook(...jade), mix = k => jade[0][k] * on.strength + jade[1][k] * (1 - on.strength)
  assert.equal(on.swapped, true)
  assert.ok((lum(jade[1]) + .05) / (lum({ r: mix("r"), g: mix("g"), b: mix("b") }) + .05) >= 3)
  assert.deepEqual(activeLook(...nord), { swapped: false, strength: 0.5 })
}

// A workspace whose windows are hidden must not look like an empty one. Exact.
{
  const { layoutWithHidden, hiddenWorkspaceName } = require("../Model.js")
  const row = [win("a", 13, 1179), win("b", 1208, 1179), win("c", 2403, 1179)]
  const places = out => out.blocks.map(b => [b.address, b.x, b.w])
  // Nothing hidden: exactly the ordinary strip.
  assert.deepEqual(layoutWithHidden(row, [], view, opts), layout(row, view, opts))
  // All hidden: every block where it was, and no frame, for nothing is on screen.
  const all = layoutWithHidden([], row, view, opts)
  assert.deepEqual(places(all), places(layout(row, view, opts)))
  assert.ok(all.blocks.every(b => b.hidden))
  assert.equal(all.frame, null)
  // One hidden window keeps a whole screen's width, so the bar beside it does not shift.
  assert.equal(layoutWithHidden([], [win("a", 13, 1179)], view, opts).width, 52)
  // A window opened meanwhile is filled, framed, and comes first; the hidden
  // row, wherever Hyprland scrolled it, starts after it and covers nothing.
  const both = layoutWithHidden([win("new", 13, 2374)], [win("a", -2377, 2374), win("b", 13, 2374)], view, opts)
  assert.deepEqual(both.blocks.map(b => [b.address, b.hidden]), [["new", false], ["a", true], ["b", true]])
  assert.deepEqual(both.frame, { x: 0, w: 52 })
  for (let i = 1; i < 3; i++) assert.ok(both.blocks[i].x >= both.blocks[i - 1].x + both.blocks[i - 1].w)
  // A hidden floating window has no place in the row: it follows it, and alone
  // it still shows that something is hidden.
  const float = { ...win("f", 900, 600, 300, 500), floating: true }
  const mixed = layoutWithHidden([], [float, row[0]], view, opts).blocks
  assert.deepEqual(mixed.map(b => b.address), ["a", "f"])
  assert.ok(mixed[1].x >= mixed[0].x + mixed[0].w)
  assert.equal(layoutWithHidden([], [float], view, opts).blocks.length, 1)
  assert.deepEqual(layoutWithHidden([], row, null, opts).blocks, [])
  // The workspace's number goes where the setting says; off, or on a workspace not yet known, none.
  assert.equal(hiddenWorkspaceName("special:desk{id}", 3), "special:desk3")
  assert.equal(hiddenWorkspaceName("", 3), "")
  assert.equal(hiddenWorkspaceName("special:desk{id}", -1), "")
}
