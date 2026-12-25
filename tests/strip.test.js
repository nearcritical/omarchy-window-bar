// Run: node tests/strip.test.js
// Floating windows on the strip, what gets a picture, and the roll. Whole pixels
// are compared exactly; the roll's points to a billionth, for the sines.
const assert = require("node:assert/strict")
const M = require("../Model.js")

const view = { x: 0, y: 26, w: 2400, h: 1324 }
const opts = { height: 16, unit: 52, maxWidth: 260 }
const win = (address, x, w, y = 39, h = 1298) => ({ address, x, y, w, h, title: address, appId: "app-" + address })
const row = o => ({ ws: 1, scratch: false, tiled: [], hidden: [], floating: [], ...o })
const a = win("a", 13, 1179), b = win("b", 1208, 1179), f = win("f", 900, 600, 300, 500), g = win("g", 100, 600, 300, 500)

// No floating window: the strip is what it always was.
{
  const out = M.strip(row({ tiled: [a, b] }), view, opts), was = M.layout([a, b], view, opts)
  assert.equal(out.width, was.width)
  assert.deepEqual(out.frame, was.frame)
  assert.deepEqual(out.blocks.map(b => [b.address, b.x, b.w]), was.blocks.map(b => [b.address, b.x, b.w]))
}

// Floating windows follow the row from left to right, clear of the frame, for
// they are no part of what scrolls; each is large enough for its icon.
{
  const out = M.strip(row({ tiled: [a, b], floating: [f, g] }), view, opts)
  assert.deepEqual(out.blocks.map(b => b.address), ["a", "b", "g", "f"])
  assert.deepEqual(out.frame, { x: 0, w: 52 })
  assert.deepEqual(out.blocks.slice(2).map(b => [b.x, b.y, b.w, b.h]), [[57, 1, 14, 14], [72, 1, 14, 14]])
  assert.equal(out.width, 86)
  assert.ok(M.iconSize(14, 14) >= 8)
  // The strip that rolls away is drawn when its windows are no longer in view.
  assert.deepEqual(out.blocks.map(b => b.appId), ["app-a", "app-b", "app-g", "app-f"])
}

// Only floating windows: they stand alone, with no frame round nothing.
{
  const out = M.strip(row({ floating: [f] }), view, opts)
  assert.equal(out.frame, null)
  assert.deepEqual([out.blocks[0].x, out.width], [0, 14])
}

// However many there are, the strip keeps to maxWidth and the row to half of it.
for (const n of [1, 5, 9, 20, 30]) for (const tiled of [[a], Array.from({ length: 12 }, (_, i) => win("w" + i, 13 + i * 1195, 1179))]) {
  const out = M.strip(row({ tiled, floating: Array.from({ length: n }, (_, i) => ({ ...f, address: "f" + i, x: i })) }), view, opts)
  assert.ok(out.width <= opts.maxWidth, n + " floating: " + out.width)
  assert.ok(out.blocks.every(b => b.w >= 3))
  for (let i = tiled.length; i < out.blocks.length; i++) assert.ok(i === 0 || out.blocks[i].x >= out.blocks[i - 1].x + out.blocks[i - 1].w)
}
assert.deepEqual(M.strip(row({ floating: [f] }), null, opts).blocks, [])

// A drag moves columns of the row; a floating window is none and must not be
// counted as one, or the window would land a place too far.
assert.deepEqual(M.columns(M.strip(row({ tiled: [a, b], floating: [f] }), view, opts).blocks), M.columns(M.layout([a, b], view, opts).blocks))

// A helper window of a few pixels gets no block, nor one the user named.
assert.equal(M.floatShown(f, []), true)
assert.equal(M.floatShown(win("tiny", 0, 1, 0, 1), []), false)
assert.equal(M.floatShown(f, ["f"]), false)
assert.equal(M.floatShown(f, ["F", "ff"]), true)

// Pictures: only while the row is longer than the screen, or a window is
// opening, and only of what is on screen, for there is none of the rest.
{
  const c = win("c", 2403, 1179)
  assert.deepEqual(M.toPicture([a, b], view, false), [])
  assert.deepEqual(M.toPicture([a, b], view, true), ["a", "b"])
  assert.deepEqual(M.toPicture([a, b, c], view, false), ["a", "b"])
  assert.deepEqual(M.toPicture([a], null, true), [])
  assert.deepEqual(M.pictureSize(1200, 600, 260, 170), { w: 260, h: 130 })
  assert.deepEqual(M.pictureSize(600, 1200, 260, 170), { w: 85, h: 170 })
  assert.deepEqual(M.pictureSize(100, 50, 260, 170), { w: 100, h: 50 }, "never blown up")
  assert.deepEqual(M.pictureSize(0, 0, 260, 170), { w: 0, h: 0 })
}

// The strip rolls for another workspace and for nothing else: not for a window
// that opens, the scratchpad, the first strip, or from nothing to nothing.
{
  const s = (ws, n, scratch = false) => M.strip(row({ ws, scratch, tiled: [a, b].slice(0, n) }), view, opts)
  assert.equal(M.rolls(s(1, 1), s(2, 2)), true)
  assert.equal(M.rolls(s(1, 1), s(2, 0)), true)
  assert.equal(M.rolls(s(1, 0), s(2, 0)), false)
  assert.equal(M.rolls(s(1, 1), s(1, 2)), false)
  assert.equal(M.rolls(s(1, 1), s(1, 1, true)), false)
  assert.equal(M.rolls(s(1, 1, true), s(2, 1)), false)
  assert.equal(M.rolls(null, s(1, 1)), false)
  assert.equal(M.rolls(M.NOTHING, s(1, 1)), false)
}

// The turn itself. A side that faces us is drawn as it is, or the strip would
// jump when the roll starts and ends; the two sides share an edge the whole way,
// or a gap would open; and a side turned away has no height left.
{
  const h = 22, cx = 60, near = (p, q) => p.forEach((v, i) => assert.ok(Math.abs(v - q[i]) < 1e-9, p + " / " + q))
  const at = (m, x, y) => { const w = m[12] * x + m[13] * y + m[15]; return [(m[0] * x + m[1] * y + m[3]) / w, (m[4] * x + m[5] * y + m[7]) / w] }
  for (const dir of [1, -1]) {
    for (const x of [0, 60, 200]) for (const y of [0, 11, 22]) {
      near(at(M.rollSide(true, 0, dir, h, cx).m, x, y), [x, y])
      near(at(M.rollSide(false, 1, dir, h, cx).m, x, y), [x, y])
    }
    for (const p of [0.1, 0.5, 0.9]) {
      const old = M.rollSide(true, p, dir, h, cx).m, now = M.rollSide(false, p, dir, h, cx).m
      for (const x of [0, 200]) near(at(old, x, dir === 1 ? h : 0), at(now, x, dir === 1 ? 0 : h))
      // Up for a higher number: the old one leaves at the top.
      assert.ok((at(old, 0, h / 2)[1] - at(now, 0, h / 2)[1]) * dir < 0)
    }
    assert.ok(Math.abs(M.rollSide(true, 0, dir, h, cx).dark) < 1e-9)
    assert.ok(Math.abs(M.rollSide(true, 1, dir, h, cx).dark - 1) < 1e-9)
  }
}
console.log("ok")
