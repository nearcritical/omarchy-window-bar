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
  -- 0xdead has closed: no window. 0xbad0 exists, but Hyprland rejects the
  -- focus (closed between lookup and focus).
  get_window = function(q) if q == "address:0xdead" then return nil end; return q end,
  dsp = { focus = function(o) assert(o.window, "no window"); return o.window end },
  dispatch = function(w) if w == "address:0xbad0" then error("rejected") end; say("focus " .. w) end,
  timer = function(cb, o)
    local t = { cb = cb, on = true, timeout = o.timeout, type = o.type }
    function t:set_enabled(v) self.on = v end
    timers[#timers + 1] = t
    say("timer " .. o.timeout .. " " .. o.type)
    return t
  end,
}
local function CLICK(script)
  local ok, err = pcall(assert(load(script)))
  if not ok then say("error") end
end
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
const gone = script("0xdead"), rejected = script("0xbad0")

// Warps on: off before the focus moves anything, back on 600 ms later, by
// Hyprland's own timer.
assert.deepEqual(run("false", `CLICK(${a}) FIRE()`), [
  "timer 600 oneshot", "warps_off=true", "focus address:0xab",
  "warps_off=false", "end warps_off=false"])

// Warps already off: left alone, no timer.
assert.deepEqual(run("true", `CLICK(${a}) FIRE()`), ["focus address:0xab", "end warps_off=true"])

// Unreadable: left alone rather than guessed.
assert.deepEqual(run("nil", `CLICK(${a}) FIRE()`), ["focus address:0xab", "end warps_off=nil"])

// A second click while warps are held reads Hyprland's setting as ours
// (true); it must keep holding, and only the last click's timer puts the
// user's setting back.
assert.deepEqual(run("false", `CLICK(${a}) CLICK(${b}) FIRE()`), [
  "timer 600 oneshot", "warps_off=true", "focus address:0xab",
  "timer 600 oneshot", "warps_off=true", "focus address:0xcd",
  "warps_off=false", "end warps_off=false"])

// A window that has closed (marketplace review on 4430433): nothing is
// changed, and a hold from an earlier click stays armed and still ends.
assert.deepEqual(run("false", `CLICK(${gone}) FIRE()`), ["end warps_off=false"])
assert.deepEqual(run("false", `CLICK(${a}) CLICK(${gone}) FIRE()`), [
  "timer 600 oneshot", "warps_off=true", "focus address:0xab",
  "warps_off=false", "end warps_off=false"])

// Hyprland rejects the focus: the put-back is armed before the setting
// changes, so warps still come back, alone or after an earlier click.
assert.deepEqual(run("false", `CLICK(${rejected}) FIRE()`), [
  "timer 600 oneshot", "warps_off=true",
  "warps_off=false", "end warps_off=false"])
assert.deepEqual(run("false", `CLICK(${a}) CLICK(${rejected}) FIRE()`), [
  "timer 600 oneshot", "warps_off=true", "focus address:0xab",
  "timer 600 oneshot", "warps_off=true",
  "warps_off=false", "end warps_off=false"])

// Without keepPointer the click is the focus alone.
assert.deepEqual(M.focusCommand("0xab", false),
  ["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({window = hl.get_window("address:0xab")}))'])

// A click on a hidden window runs the user's command, which may focus a window
// itself: warps are held off before it starts, for long enough to move several
// windows, and put back. Its arguments stay arguments: none is read by a shell.
{
  const cmd = M.showCommand(["printf", "%s|", "a b", "$(echo no)", "';"], true, "0xab")
  assert.deepEqual(run("false", `CLICK(${JSON.stringify(cmd[4])}) FIRE()`), [
    "timer 1500 oneshot", "warps_off=true", "warps_off=false", "end warps_off=false"])
  assert.deepEqual(run("true", `CLICK(${JSON.stringify(cmd[4])}) FIRE()`), ["end warps_off=true"])
  // hyprctl stood in for by one that says what it was given, so no test
  // reaches a real session. The order matters: the user's command may focus a
  // window itself, and the clicked one must have the last word.
  const stub = 'hyprctl() { echo "[$2]" >&2; }; export -f hyprctl; exec 2>&1; "$@"'
  const said = (c) => execFileSync("bash", ["-c", stub, "t", ...c]).toString()
  const words = "a b|$(echo no)|';|"
  assert.equal(said(cmd), "[" + cmd[4] + "]\n" + words + "[" + M.focusCommand("0xab", true)[2] + "]\n")
  // Without keepPointer nothing is held; an address that is none is not focused.
  const plain = (a) => said(M.showCommand(["printf", "%s|", "a b", "$(echo no)", "';"], false, a))
  assert.equal(plain("0xab"), words + "[" + M.focusCommand("0xab", false)[2] + "]\n")
  assert.equal(plain("0x1 "), words)
  assert.equal(M.showCommand([], true, "0xab"), null)
}
