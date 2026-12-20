// Run: node tests/drag.test.js (needs lua on PATH)
// The drag. All comparisons exact.
const assert = require("node:assert/strict")
const { execFileSync } = require("node:child_process")
const M = require("../Model.js")

// A, then B over C in one column, then D; H is hidden by a "show desktop" key.
const row = [
  { address: "0xa", x: 0, y: 0, w: 25, h: 16 },
  { address: "0xb", x: 26, y: 0, w: 25, h: 7 }, { address: "0xc", x: 26, y: 8, w: 25, h: 8 },
  { address: "0xd", x: 52, y: 0, w: 51, h: 16 },
  { address: "0xf", x: 104, y: 0, w: 25, h: 16, hidden: true }]

// Stacked windows are one column, or a drag would count them as two places.
assert.deepEqual(M.columns(row).map(c => c.addresses), [["0xa"], ["0xb", "0xc"], ["0xd"]])

// A column passes another once the pointer is over that one's middle, so a
// short slip inside its own block moves nothing.
const steps = (a, x) => M.dropAt(row, a, x).steps
assert.equal(steps("0xa", 12), 0)
assert.equal(steps("0xa", 38), 0)
assert.equal(steps("0xa", 39), 1)
assert.equal(steps("0xa", 300), 2)
assert.equal(steps("0xd", -50), -2)
assert.equal(steps("0xc", 5), -1)
assert.equal(steps("0xb", 40), 0)
assert.equal(M.dropAt(row, "0xf", 5), null, "a hidden window has no place in the row")
assert.equal(M.dropAt(row, "0x9", 5), null)
// The mark stands in the gap the column goes into.
assert.equal(M.dropAt(row, "0xa", 39).mark, 51)
assert.equal(M.dropAt(row, "0xd", 30).mark, 25)

// The block under the pointer; a gap goes to the nearest, so no press is lost.
assert.equal(M.blockAt(row, 30, 2).address, "0xb")
assert.equal(M.blockAt(row, 30, 12).address, "0xc")
assert.equal(M.blockAt(row, 0, -3).address, "0xa")
assert.equal(M.blockAt([], 0, 0), null)

// They go into Hyprland's Lua: only a hex address and a whole number may.
for (const bad of ["", "55d1", "0xZZ", '0x1")) os.execute("x', null, undefined, 12]) {
  assert.equal(M.moveCommand(bad, 1, true), null, String(bad))
}
for (const bad of [0, 0.5, NaN, Infinity, "1", null]) assert.equal(M.moveCommand("0xa", bad, true), null, String(bad))

// What Hyprland is told, run in real Lua against a stand-in.
function run(cmd, win) {
  return execFileSync("lua", ["-"], { input: `
local function say(s) print(s) end
hl = { get_window = function(q) return ${win} end, get_config = function() return true end,
  dispatch = say, dsp = { focus = function() return "focus" end, layout = function(s) return s end,
  event = function(s) return "event " .. s end } }
${cmd[2]}` }).toString().trim()
}
const on = l => `{ floating = false, workspace = { tiled_layout = "${l}" } }`
for (const keep of [true, false]) {
  // Focus first: the layout's swap works on the focused column.
  assert.equal(run(M.moveCommand("0xa", 2, keep), on("scrolling")), "focus\nswapcol r\nswapcol r\nevent window-bar")
  assert.equal(run(M.moveCommand("0xa", -1, keep), on("scrolling")), "focus\nswapcol l\nevent window-bar")
  assert.equal(run(M.moveCommand("0xa", 1, keep), on("dwindle")), "", "another layout is left alone")
  assert.equal(run(M.moveCommand("0xa", 1, keep), "nil"), "")
}
console.log("ok")
