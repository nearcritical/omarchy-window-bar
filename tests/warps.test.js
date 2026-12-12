// Run: node tests/warps.test.js (needs lua on PATH)
// keepPointer: what the click's one Hyprland command does to the user's warp
// setting. The command is run in real Lua against a stand-in for Hyprland's
// API, with its timer fired by hand. All comparisons exact.
//
// Why: the setting is session-wide. The put-back must live in Hyprland, sent
// in the same command as the focus, so nothing on the shell side (the widget
// unloading, a command arriving late) can leave warps off for the session.
const assert = require("node:assert/strict")
const { execFileSync } = require("node:child_process")
const M = require("../Model.js")

// own: the user's cursor:no_warps ("nil" when unreadable). clicks: Lua
// statements run in order; CLICK(a) runs focusCommand(a, true)'s script,
// FIRE() fires every enabled timer once.
function run(own, steps) {
  const harness = `
local log, timers, cfg = {}, {}, ${own}
local function say(s) log[#log + 1] = s end
hl = {
  get_config = function(k) assert(k == "cursor.no_warps"); return cfg end,
  config = function(t) cfg = t.cursor.no_warps; say("warps_off=" .. tostring(cfg)) end,
  get_window = function(q) return q end,
  dsp = { focus = function(o) return o.window end },
  dispatch = function(w) say("focus " .. w) end,
  timer = function(cb, o)
    local t = { cb = cb, on = true, timeout = o.timeout, type = o.type }
    function t:set_enabled(v) self.on = v end
    timers[#timers + 1] = t
    say("timer " .. o.timeout .. " " .. o.type)
    return t
  end,
}
local function CLICK(script) assert(load(script))() end
local function FIRE() for _, t in ipairs(timers) do if t.on then t.on = false; t.cb() end end end
${steps}
say("end warps_off=" .. tostring(cfg))
print(table.concat(log, "\\n"))
`
  return execFileSync("lua", ["-"], { input: harness }).toString().trim().split("\n")
}
function script(address) {
  const cmd = M.focusCommand(address, true)
  // One command: the focus and the put-back cannot arrive apart.
  assert.equal(cmd.length, 3)
  assert.deepEqual(cmd.slice(0, 2), ["hyprctl", "eval"])
  return JSON.stringify(cmd[2])
}
const a = script("0xab"), b = script("0xcd")

// Warps on: off before the focus moves anything, back on 600 ms later, by
// Hyprland's own timer.
assert.deepEqual(run("false", `CLICK(${a}) FIRE()`), [
  "warps_off=true", "focus address:0xab", "timer 600 oneshot",
  "warps_off=false", "end warps_off=false"])

// Warps already off: left alone, no timer.
assert.deepEqual(run("true", `CLICK(${a}) FIRE()`), ["focus address:0xab", "end warps_off=true"])

// Unreadable: left alone rather than guessed.
assert.deepEqual(run("nil", `CLICK(${a}) FIRE()`), ["focus address:0xab", "end warps_off=nil"])

// A second click while warps are held reads Hyprland's setting as ours
// (true); it must keep holding, and only the last click's timer puts the
// user's setting back.
assert.deepEqual(run("false", `CLICK(${a}) CLICK(${b}) FIRE()`), [
  "warps_off=true", "focus address:0xab", "timer 600 oneshot",
  "warps_off=true", "focus address:0xcd", "timer 600 oneshot",
  "warps_off=false", "end warps_off=false"])

// Without keepPointer the click is the focus alone.
assert.deepEqual(M.focusCommand("0xab", false),
  ["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({window = hl.get_window("address:0xab")}))'])
