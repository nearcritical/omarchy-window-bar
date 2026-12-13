// Run: node tests/settings.test.js
// Settings: one source of defaults, and a bad value never breaks the bar.
// All comparisons exact.
const assert = require("node:assert/strict")
const { DEFAULTS, resolve } = require("../Settings.js")
const manifest = require("../manifest.json")

// The manifest repeats the defaults for readers; this keeps them from drifting.
assert.deepEqual(manifest.barWidget.defaults, DEFAULTS)
// The defaults themselves: the size the strip was tuned at, and the pointer
// kept on the bar (design decision, 2026-12-10: on by default), and the icons
// in the bar's colours (2026-12-13).
assert.deepEqual(DEFAULTS, { unit: 52, maxWidth: 260, keepPointer: true, oneColor: true })
// Nothing on the entry: the defaults.
assert.deepEqual(resolve(undefined), DEFAULTS)
// Values the user wrote are used when in range.
assert.deepEqual(resolve({ unit: 80, maxWidth: 400, keepPointer: false, oneColor: false }), { unit: 80, maxWidth: 400, keepPointer: false, oneColor: false })
// Out of range or the wrong type falls back: a zero unit would draw nothing,
// a huge width would push the bar's other widgets away, and a string "false"
// must not count as false or as true by accident.
assert.deepEqual(resolve({ unit: 0, maxWidth: 99999, keepPointer: "false", oneColor: "false" }), DEFAULTS)
assert.deepEqual(resolve({ unit: NaN, maxWidth: -5, keepPointer: null }), DEFAULTS)
// `omarchy bar set … maxWidth 320` without --json saves the text "320". It was
// ignored, so the command in the README did nothing (fixed 2026-12-13). Text
// that is not a plain number in range still falls back.
assert.equal(resolve({ maxWidth: "320" }).maxWidth, 320)
assert.equal(resolve({ unit: "60" }).unit, 60)
for (const bad of ["", " ", "wide", "320px", "0x50", "1e2", "-60", "99999"]) assert.equal(resolve({ maxWidth: bad }).maxWidth, 260, bad)
console.log("ok")
