// Run: node tests/click.test.js
// What a click runs, and the hover label. All comparisons exact.
const assert = require("node:assert/strict")
const M = require("../Model.js")

// The address goes into Hyprland's Lua, so only a hex address may reach it:
// anything else could run code there.
assert.deepEqual(M.focusCommand("0x55d1a2b3c4"),
  ["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({window = hl.get_window("address:0x55d1a2b3c4")}))'])
// Keeping the pointer on the bar: warps go off in the same call as the
// focus, so the warp that follows the focus is the one suppressed.
assert.deepEqual(M.focusCommand("0xab", true),
  ["hyprctl", "eval", 'hl.config({cursor = {no_warps = true}}); hl.dispatch(hl.dsp.focus({window = hl.get_window("address:0xab")}))'])
for (const bad of ["", "55d1", "0x", "0xZZ", '0x1")) os.execute("x', "0x1 ", null, undefined, 12])
  assert.equal(M.focusCommand(bad), null, String(bad))

// Commands are argument lists for hyprctl, never a shell string.
assert.deepEqual(M.warpsCommand(true), ["hyprctl", "eval", "hl.config({cursor = {no_warps = true}})"])
assert.deepEqual(M.warpsCommand(false), ["hyprctl", "eval", "hl.config({cursor = {no_warps = false}})"])

// The user's own warp setting is read first and put back afterwards, so a user
// who keeps warps off is left that way (the old code always turned them on).
assert.equal(M.parseNoWarps('{"option": "cursor:no_warps", "bool": true, "set": true }'), true)
assert.equal(M.parseNoWarps('{"option": "cursor:no_warps", "bool": false, "set": true }'), false)
// Unreadable: null, and the caller then leaves warps alone rather than guess.
for (const bad of ["", "not json", '{"bool": "yes"}', "{}"]) assert.equal(M.parseNoWarps(bad), null, bad)

// Hover label: the app's name, then the title (2026-12-11), so a block
// says which app it is before what it shows. The name is the desktop entry's
// when one is found, else the window's class. Exact string equality.
assert.equal(M.hoverText({ title: "Notes", appId: "plain" }, "Plain"), "Plain — Notes")
assert.equal(M.hoverText({ title: "Notes", appId: "plain" }), "plain — Notes")
assert.equal(M.hoverText({ title: "", appId: "plain" }, "Plain"), "Plain")
assert.equal(M.hoverText({ title: "", appId: "" }), "")
assert.equal(M.hoverText(null), "")
// A title that is only the app's name, or ends with it after a dash, would say
// it twice: the repeat is dropped.
assert.equal(M.hoverText({ title: "Claude", appId: "com.anthropic.Claude" }, "Claude"), "Claude")
assert.equal(M.hoverText({ title: "Inbox - Gmail — Mozilla Firefox", appId: "firefox" }, "Mozilla Firefox"), "Mozilla Firefox — Inbox - Gmail")
assert.equal(M.hoverText({ title: "STANDARD.md - Visual Studio Code", appId: "code" }, "Visual Studio Code"), "Visual Studio Code — STANDARD.md")
// Only a whole trailing name goes: a title that merely contains it stays.
assert.equal(M.hoverText({ title: "Firefox tips", appId: "firefox" }, "Firefox"), "Firefox — Firefox tips")
const long = "x".repeat(500)
assert.equal(M.hoverText({ title: long, appId: "" }), "x".repeat(199) + "…")
assert.equal(M.hoverText({ title: long }, "App").length, 200)
// Markup-shaped titles pass through unchanged: Omarchy's bar draws tooltips as
// plain text, so they show as typed and load nothing.
assert.equal(M.hoverText({ title: '<img src="https://example.invalid/t">' }), '<img src="https://example.invalid/t">')
// Without a desktop entry the class stands in, made readable: a Chromium web
// app's class names its site, a reverse-domain id its last part, a Windows
// program drops ".exe"; anything else stays as it is. Exact equality.
assert.equal(M.className("chrome-app.example.com__-Default"), "app.example.com")
assert.equal(M.className("chrome-www.example.org__mail_-Profile_1"), "example.org")
assert.equal(M.webAppHost("chrome-app.example.com__-Default"), "app.example.com")
assert.equal(M.webAppHost("firefox"), "")
assert.equal(M.className("org.omarchy.herdr"), "herdr")
assert.equal(M.className("com.mitchellh.ghostty"), "ghostty")
assert.equal(M.className("program.exe"), "program")
assert.equal(M.className("firefox"), "firefox")
assert.equal(M.className(""), "")
// The label uses it when no entry name is given.
assert.equal(M.hoverText({ title: "Budget", appId: "chrome-app.example.com__-Default" }), "app.example.com — Budget")
console.log("ok")
