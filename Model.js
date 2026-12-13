// Geometry for the window strip: turns the windows of one workspace into
// blocks on a miniature of the row. No QML in here, so node can test it
// (tests/model.test.js).
//
// wins:  [{ address, x, y, w, h }]   window rectangles, logical pixels
// view:  { x, y, w, h }              the part of the row the screen shows
// opts:  { height, unit, maxWidth }  strip height; pixels one screen width
//                                    takes; the widest the strip may get
// Returns { width, blocks: [{ address, x, y, w, h, onScreen }], frame }.
// frame marks what the screen shows. It is drawn whenever there is a window,
// also when nothing is off screen (a lone window without
// it read as not selected).

function layout(wins, view, opts) {
  var empty = { width: 0, blocks: [], frame: null }
  if (!wins || wins.length === 0 || !view || !(view.w > 0) || !(view.h > 0)) return empty

  var lo = view.x
  var hi = view.x + view.w
  for (var i = 0; i < wins.length; i++) {
    lo = Math.min(lo, wins[i].x)
    hi = Math.max(hi, wins[i].x + wins[i].w)
  }

  // A long row is squeezed to fit rather than pushing the bar's other widgets.
  var sx = opts.unit / view.w
  if ((hi - lo) * sx > opts.maxWidth) sx = opts.maxWidth / (hi - lo)
  var sy = opts.height / view.h

  var ordered = wins.slice().sort(function(a, b) { return a.x - b.x || a.y - b.y })
  var blocks = []
  for (var j = 0; j < ordered.length; j++) {
    var win = ordered[j]
    var left = Math.round((win.x - lo) * sx)
    var right = Math.round((win.x + win.w - lo) * sx)
    var top = Math.max(0, Math.round((win.y - view.y) * sy))
    var bottom = Math.min(opts.height, Math.round((win.y + win.h - view.y) * sy))
    // One pixel between neighbours, never less than a visible sliver.
    var w = Math.max(3, right - left - 1)
    var h = Math.max(3, bottom - top - (bottom < opts.height ? 1 : 0))

    var shown = Math.min(win.x + win.w, view.x + view.w) - Math.max(win.x, view.x)
    blocks.push({
      address: win.address, x: left, y: top, w: w, h: h,
      // More than half showing counts as on screen.
      onScreen: win.w > 0 && shown / win.w > 0.5
    })
  }

  var frame = { x: Math.round((view.x - lo) * sx), w: Math.round(view.w * sx) }
  return { width: Math.round((hi - lo) * sx), blocks: blocks, frame: frame }
}

// A click focuses a window by its address. The address is put into
// Hyprland's Lua, so only a hex address is accepted. Every command is an
// argument list for hyprctl, never a shell string.
// With keepPointer, one command does the whole click inside Hyprland: if the
// user's warps are on (or still held by a click before), they go off before
// the focus moves the pointer, and Hyprland's own timer puts them back on
// 600 ms later (the scrolling layout moves first, the warp follows). Only the
// latest click's timer puts them back. Nothing is left to the widget, so it
// unloading or a command arriving late cannot leave warps off. A user who
// keeps warps off, or a setting that cannot be read, is left alone.
// A window that has closed changes nothing, and an earlier click's timer
// stays armed. Otherwise the new timer is armed before the setting changes
// and the focus cannot stop the command, so a rejected focus still ends in
// the setting being put back.
var HOLD = "__window_bar_hold"
function focusCommand(address, keepPointer) {
  if (typeof address !== "string" || !/^0x[0-9a-f]+$/i.test(address)) return null
  var win = 'hl.get_window("address:' + address + '")'
  if (!keepPointer) return ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({window = " + win + "}))"]
  return ["hyprctl", "eval",
    "local w = " + win + "; " +
    "if not w then return end; " +
    "local focus = function() hl.dispatch(hl.dsp.focus({window = w})) end; " +
    "local h = " + HOLD + "; " +
    'if h or hl.get_config("cursor.no_warps") == false then ' +
      "local s = {}; " +
      "s.timer = hl.timer(function() if " + HOLD + " == s then " + HOLD + " = nil; " +
        'hl.config({cursor = {no_warps = false}}) end end, {timeout = 600, type = "oneshot"}); ' +
      HOLD + " = s; " +
      "if h then h.timer:set_enabled(false) end; " +
      "hl.config({cursor = {no_warps = true}}); " +
      "pcall(focus) " +
    "else pcall(focus) end"]
}

// A Chromium web app's window class is "chrome-<site>__<path>-<profile>";
// its site, without "www.", or "" for any other class.
function webAppHost(cls) {
  var m = /^(?:chrome|chromium|msedge|brave)-([^_]+)__/.exec(String(cls || ""))
  return m ? m[1].replace(/^www\./, "") : ""
}

// A window class made readable, for an app without a desktop entry: a web
// app's site, a reverse-domain id's last part, a Windows program without
// ".exe"; anything else as it is.
function className(cls) {
  var c = String(cls || "")
  var host = webAppHost(c)
  if (host) return host
  if (/^[a-z0-9-]+(\.[A-Za-z0-9_-]+){2,}$/.test(c)) return c.slice(c.lastIndexOf(".") + 1)
  return c.replace(/\.exe$/i, "")
}

var MAX_HOVER = 200
// The hover label: the app's name, then the window's title, one line, capped.
// appName is the desktop entry's name when the caller found one, else the
// window's class stands in. A title that is the app's name, or ends with it
// after a dash ("Inbox — Mozilla Firefox"), drops the repeat.
function hoverText(win, appName) {
  if (!win) return ""
  var app = String(appName || className(win.appId)).trim()
  var title = String(win.title || "").trim()
  if (app) {
    if (title === app) title = ""
    else {
      var tail = [" - ", " \u2013 ", " \u2014 ", " | ", " \u00b7 "]
      for (var k = 0; k < tail.length; k++) {
        if (title.length > app.length + tail[k].length && title.slice(-(app.length + tail[k].length)) === tail[k] + app) {
          title = title.slice(0, title.length - app.length - tail[k].length).trim()
          break
        }
      }
    }
  }
  var t = app && title ? app + " \u2014 " + title : (app || title)
  return t.length > MAX_HOVER ? t.slice(0, MAX_HOVER - 1) + "\u2026" : t
}

// The app icon drawn in a block: the block's smaller side less a pixel of
// margin each way, at most 12 px, and none below 8 px, where it would be a
// smudge (two windows stacked in one column, or a long row squeezed to fit).
var ICON_MAX = 12, ICON_MIN = 8
function iconSize(w, h) {
  var s = Math.min(ICON_MAX, Math.min(w, h) - 2)
  return s >= ICON_MIN ? s : 0
}

// The size an icon is loaded at: its drawn size in the screen's own pixels,
// rounded up, so the picture is scaled once to fit and stays sharp.
function iconSourceSize(side, ratio) {
  return side > 0 ? Math.ceil(side * (ratio > 0 ? ratio : 1)) : 0
}

// The size it is drawn at: those same pixels, in the bar's units. 12 at a
// scale of 1.6 would be 19.2 pixels, so it is drawn at 12.5, which is 20.
function iconDrawnSize(side, ratio) {
  return iconSourceSize(side, ratio) / (ratio > 0 ? ratio : 1)
}

// Where an app's one-colour shape may be, best first: the user's own drawing in
// Omarchy's folder for those, this plugin's for the bar's size, then Omarchy's
// template. A launcher that names a picture file instead of an icon can only
// have the user's, under the picture's name: "/a/Mail.png" is "Mail".
function shapePaths(name, user, own, omarchy) {
  var n = String(name || ""), picture = n.charAt(0) === "/"
  if (picture) n = n.slice(n.lastIndexOf("/") + 1).replace(/\.[A-Za-z]+$/, "")
  if (!/^[A-Za-z0-9][A-Za-z0-9._+-]*$/.test(n)) return []
  var file = n + ".svg.tpl", mine = user + "/" + file
  return picture ? [mine] : [mine, own + "/" + file, omarchy + "/icons/papercraft/" + file]
}

// An Omarchy icon template in two colours: the drawing in ink, what is drawn on
// it in the colour behind the bar, and its window, edges and shadow left out.
// "" when the template has a role not known here, so the app's own icon is
// shown instead of a shape with a piece missing.
var INK_ROLES = ["icon_main", "icon_main_end", "icon_orange", "icon_red"]
var HOLE_ROLES = ["icon_mark", "icon_paper", "icon_ink"]
var LEFT_OUT = ["icon_shadow", "icon_body", "icon_edge"]
function shapeSvg(template, ink, hole) {
  var known = true
  var svg = String(template || "").replace(/\{\{\s*([^}]*?)\s*\}\}/g, function(all, role) {
    if (INK_ROLES.indexOf(role) >= 0) return ink
    if (HOLE_ROLES.indexOf(role) >= 0) return hole
    if (LEFT_OUT.indexOf(role) < 0) known = false
    return "none"
  })
  return known && svg.indexOf("<svg") >= 0 ? svg : ""
}

if (typeof module !== "undefined") module.exports = {
  layout: layout, focusCommand: focusCommand, hoverText: hoverText,
  webAppHost: webAppHost, className: className, iconSize: iconSize,
  iconSourceSize: iconSourceSize, iconDrawnSize: iconDrawnSize,
  shapePaths: shapePaths, shapeSvg: shapeSvg
}
