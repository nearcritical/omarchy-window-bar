// Window Bar's settings, read from its entry on the bar in shell.json. The bar
// passes only what is written there, so the defaults live here; the manifest
// repeats them for readers and tests/settings.test.js keeps the two equal.

var DEFAULTS = {
  unit: 52,          // pixels one screen width takes on the strip
  maxWidth: 260,     // widest the strip grows before it is squeezed
  keepPointer: true  // a click leaves the pointer on the bar
}

function numIn(v, lo, hi, fallback) {
  var n = typeof v === "number" ? v : NaN
  return isFinite(n) && n >= lo && n <= hi ? n : fallback
}

function resolve(entry) {
  entry = entry || {}
  return {
    unit: numIn(entry.unit, 8, 400, DEFAULTS.unit),
    maxWidth: numIn(entry.maxWidth, 40, 2000, DEFAULTS.maxWidth),
    keepPointer: typeof entry.keepPointer === "boolean" ? entry.keepPointer : DEFAULTS.keepPointer
  }
}

if (typeof module !== "undefined") module.exports = { DEFAULTS: DEFAULTS, resolve: resolve }
