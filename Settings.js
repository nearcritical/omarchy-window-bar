// Window Bar's settings, read from its entry on the bar in shell.json. The bar
// passes only what is written there, so the defaults live here; the manifest
// repeats them for readers and tests/settings.test.js keeps the two equal.

var DEFAULTS = {
  unit: 52,          // pixels one screen width takes on the strip
  maxWidth: 260,     // widest the strip grows before it is squeezed
  keepPointer: true, // a click leaves the pointer on the bar
  oneColor: true,    // app icons in the bar's colours, not their own
  floating: true,    // floating windows after the row
  floatingIgnore: [], // titles of floating windows that get no block
  pictures: true,    // a picture of the window on hover
  roll: true,        // the strip rolls when the workspace changes
  hiddenWorkspace: "", // where a "show desktop" key puts a workspace's windows
  hiddenCommand: []    // what a click on one of those runs: program, arguments
}

// A number written as text counts: `omarchy bar set … maxWidth 320` without
// --json saves "320".
function numIn(v, lo, hi, fallback) {
  var n = typeof v === "number" ? v : typeof v === "string" && /^\d+(\.\d+)?$/.test(v) ? Number(v) : NaN
  return isFinite(n) && n >= lo && n <= hi ? n : fallback
}

// A program and its arguments; the program alone may be written as text.
function commandIn(v) {
  if (typeof v === "string") return v.trim() === "" ? [] : [v.trim()]
  if (!v || typeof v !== "object" || !(v.length > 0 && v.length <= 32)) return []
  var out = []
  for (var i = 0; i < v.length; i++) {
    if (typeof v[i] !== "string") return []
    out.push(v[i])
  }
  return out[0] === "" ? [] : out
}

// Titles of windows; one alone may be written as text.
function titlesIn(v) {
  if (typeof v === "string") return v === "" ? [] : [v]
  if (!v || typeof v !== "object" || !(v.length > 0 && v.length <= 32)) return []
  var out = []
  for (var i = 0; i < v.length; i++) if (typeof v[i] === "string" && v[i] !== "") out.push(v[i])
  return out
}

function onOff(v, fallback) { return typeof v === "boolean" ? v : fallback }

function resolve(entry) {
  entry = entry || {}
  return {
    unit: numIn(entry.unit, 8, 400, DEFAULTS.unit),
    maxWidth: numIn(entry.maxWidth, 40, 2000, DEFAULTS.maxWidth),
    keepPointer: onOff(entry.keepPointer, DEFAULTS.keepPointer),
    oneColor: onOff(entry.oneColor, DEFAULTS.oneColor),
    floating: onOff(entry.floating, DEFAULTS.floating),
    floatingIgnore: titlesIn(entry.floatingIgnore),
    pictures: onOff(entry.pictures, DEFAULTS.pictures),
    roll: onOff(entry.roll, DEFAULTS.roll),
    hiddenWorkspace: typeof entry.hiddenWorkspace === "string" ? entry.hiddenWorkspace.trim() : DEFAULTS.hiddenWorkspace,
    hiddenCommand: commandIn(entry.hiddenCommand)
  }
}

if (typeof module !== "undefined") module.exports = { DEFAULTS: DEFAULTS, resolve: resolve }
