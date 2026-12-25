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

// A maximized window is reported as filling the screen, while the windows it
// covers keep their places, so drawn as reported it lies on top of their
// blocks. Its own place is the hole they leave: the largest empty rectangle in
// what it covers. Windows without full, or with nothing beneath them, are
// returned as they are, as is a maximized one that has no hole worth drawing.
function unmaximized(wins, view) {
  if (!view) return wins
  return wins.map(function(win) {
    if (!win.full || win.floating) return win
    var l = Math.max(win.x, view.x), r = Math.min(win.x + win.w, view.x + view.w)
    var t = Math.max(win.y, view.y), b = Math.min(win.y + win.h, view.y + view.h)
    var under = wins.filter(function(o) {
      return o !== win && !o.full && !o.floating && o.x < r && o.x + o.w > l && o.y < b && o.y + o.h > t
    })
    if (under.length === 0) return win
    // The hole's edges are edges of the windows beneath, or of the window itself.
    function edges(lo, hi, at, size) {
      var all = [lo, hi]
      under.forEach(function(o) { all.push(o[at], o[at] + o[size]) })
      return all.filter(function(v, i) { return v >= lo && v <= hi && all.indexOf(v) === i }).sort(function(a, c) { return a - c })
    }
    var xs = edges(l, r, "x", "w"), ys = edges(t, b, "y", "h"), best = null, area = 0
    for (var i = 0; i < xs.length; i++) for (var j = i + 1; j < xs.length; j++)
      for (var k = 0; k < ys.length; k++) for (var m = k + 1; m < ys.length; m++) {
        var w = xs[j] - xs[i], h = ys[m] - ys[k]
        if (w < 40 || h < 40 || w * h <= area) continue
        var free = under.every(function(o) {
          return o.x >= xs[j] || o.x + o.w <= xs[i] || o.y >= ys[m] || o.y + o.h <= ys[k]
        })
        if (free) { area = w * h; best = { x: xs[i], y: ys[k], w: w, h: h } }
      }
    return best ? Object.assign({}, win, best) : win
  })
}

// Whether a window reaches past the left or right edge of the screen, by more
// than a pixel of rounding.
function cutOff(win, view) {
  return !!view && (win.x < view.x - 1 || win.x + win.w > view.x + view.w + 1)
}

// A workspace whose windows are hidden (a "show desktop" key parks them on a
// special workspace of their own): their row as Hyprland keeps it there, every
// block marked hidden, to the right of any window opened meanwhile. The frame
// marks what is on screen, so without such a window there is none.
// hidden: as wins, with floating: true on the floating ones. Those have no
// place in the row, so they follow it, one after the other.
function layoutWithHidden(wins, hidden, view, opts) {
  if (!hidden || hidden.length === 0 || !view) return layout(wins, view, opts)
  var lo = view.x, hi = view.x + view.w, end = -Infinity, i
  for (i = 0; i < wins.length; i++) hi = Math.max(hi, wins[i].x + wins[i].w)
  for (i = 0; i < hidden.length; i++) {
    if (hidden[i].floating) continue
    lo = Math.min(lo, hidden[i].x)
    end = Math.max(end, hidden[i].x + hidden[i].w)
  }
  if (end === -Infinity) end = lo
  var shift = wins.length > 0 ? hi - lo : 0
  var all = wins.slice(), isHidden = {}
  for (i = 0; i < hidden.length; i++) {
    var win = hidden[i], x = win.x
    if (win.floating) { x = end; end += win.w }
    all.push({ address: win.address, x: x + shift, y: win.y, w: win.w, h: win.h })
    isHidden[win.address] = true
  }
  var out = layout(all, view, opts)
  for (i = 0; i < out.blocks.length; i++) out.blocks[i].hidden = isHidden[out.blocks[i].address] === true
  if (wins.length === 0) out.frame = null
  return out
}

// The whole strip: the row, hidden windows and all, then the floating windows,
// which have no place in it, one after the other behind a gap. They are drawn
// at one size, large enough for an icon: to scale, most would be too small.
// They never take more than half the strip, and the row is squeezed for them.
// row: { ws, scratch, tiled, hidden, floating }, windows as in layout with
// appId; every block carries its appId, so it can be drawn when its workspace
// is no longer the one in view.
var FLOAT_GAP = 5
var NOTHING = { width: 0, blocks: [], frame: null, ws: 0, scratch: false }
function strip(row, view, opts) {
  var floating = view ? row.floating.slice().sort(function(a, b) { return a.x - b.x || a.y - b.y }) : []
  var n = floating.length, side = Math.min(14, opts.height - 2)
  var room = n ? Math.min(FLOAT_GAP + n * (side + 1), Math.floor(opts.maxWidth / 2)) : 0
  var out = layoutWithHidden(row.tiled, row.hidden, view,
    { height: opts.height, unit: opts.unit, maxWidth: opts.maxWidth - room })
  var x = out.blocks.length > 0 ? out.width + FLOAT_GAP : 0
  var w = n ? Math.max(3, Math.min(side, Math.floor((room - FLOAT_GAP) / n) - 1)) : 0
  for (var i = 0; i < n; i++, x += w + 1) {
    out.blocks.push({ address: floating[i].address, x: x, y: Math.floor((opts.height - side) / 2), w: w, h: side, onScreen: true, floating: true })
  }
  if (n) out.width = x - 1
  var apps = {}
  row.tiled.concat(row.hidden, floating).forEach(function(win) { apps[win.address] = win.appId || "" })
  out.blocks.forEach(function(b) { b.appId = apps[b.address] })
  out.ws = row.ws
  out.scratch = row.scratch === true
  return out
}

// Whether a floating window gets a block. A helper window of a few pixels is
// not one anybody opened, and some programs draw their menus and hints as
// windows of their own: the user names those by title.
function floatShown(win, ignored) {
  return win.w >= 60 && win.h >= 40 && ignored.indexOf(win.title) < 0
}

// The roll: the strip turns like a square bar round its long axis when another
// workspace comes into view. Only then: not for the scratchpad, which drops
// down, nor when the first strip is drawn, nor between two empty workspaces.
function rolls(was, now) {
  return !!was && !!now && was.ws > 0 && now.ws > 0 && was.ws !== now.ws && !was.scratch && !now.scratch
    && was.blocks.length + now.blocks.length > 0
}

// One side of the bar as it turns, at p from 0 to 1: the old strip leaves at
// the top and the new one comes from below when dir is 1, the other way round
// when it is -1. h is the height of a side, cx the middle it is looked at from,
// at the distance of ROLL_EYE. The result is a 4 by 4 matrix, row by row, for
// an item that is h high, and how much of the light it has lost, 0 to 1.
// Depth is left out of the matrix (its third row): the bar is flat.
var ROLL_EYE = 400
function rollSide(old, p, dir, h, cx) {
  var a = (old ? p : p - 1) * dir * Math.PI / 2
  var c = Math.cos(a), s = Math.sin(a), r = h / 2
  var wy = -s / ROLL_EYE, w0 = 1 + (r - r * c + r * s) / ROLL_EYE
  return {
    m: [1, cx * wy, 0, cx * w0 - cx,
        0, c + r * wy, 0, r * w0 - r * c - r * s,
        0, 0, 1, 0,
        0, wy, 0, w0],
    dark: Math.abs(s)
  }
}

// The size a window's picture is drawn at: its own shape, as large as fits,
// and never larger than the window.
function pictureSize(w, h, maxW, maxH) {
  if (!(w > 0 && h > 0)) return { w: 0, h: 0 }
  var s = Math.min(1, maxW / w, maxH / h)
  return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) }
}

// The windows to take a picture of before the row may move: those on screen,
// for Hyprland gives none of a window that is scrolled off it. Nothing while
// the whole row fits, unless a new window is about to push it.
function toPicture(tiled, view, opening) {
  if (!view || !(opening || tiled.some(function(win) { return cutOff(win, view) }))) return []
  return tiled.filter(function(win) {
    return Math.min(win.x + win.w, view.x + view.w) - Math.max(win.x, view.x) > 1
  }).map(function(win) { return win.address })
}

// The name of the workspace that holds another's hidden windows, from the
// setting: "{id}" stands for the other's number. "" when the setting is off.
function hiddenWorkspaceName(setting, id) {
  return setting && id > 0 ? String(setting).split("{id}").join(String(id)) : ""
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
// floating: such a window can lie under another, so it is raised as well.
function focusCommand(address, keepPointer, floating) {
  if (typeof address !== "string" || !/^0x[0-9a-f]+$/i.test(address)) return null
  var win = 'hl.get_window("address:' + address + '")'
  var raise = floating ? "; hl.dispatch(hl.dsp.window.bring_to_top())" : ""
  if (!keepPointer) return ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({window = " + win + "}))" + raise]
  return ["hyprctl", "eval",
    "local w = " + win + "; " +
    "if not w then return end; " +
    "local focus = function() hl.dispatch(hl.dsp.focus({window = w}))" + raise + " end; " +
    holdWarps(600)]
}

// Runs the Lua function "focus" with the user's warps held off for that long.
function holdWarps(ms) {
  return "local h = " + HOLD + "; " +
    'if h or hl.get_config("cursor.no_warps") == false then ' +
      "local s = {}; " +
      "s.timer = hl.timer(function() if " + HOLD + " == s then " + HOLD + " = nil; " +
        'hl.config({cursor = {no_warps = false}}) end end, {timeout = ' + ms + ', type = "oneshot"}); ' +
      HOLD + " = s; " +
      "if h then h.timer:set_enabled(false) end; " +
      "hl.config({cursor = {no_warps = true}}); " +
      "pcall(focus) " +
    "else pcall(focus) end"
}

// A click on a hidden window runs the user's own command to bring them all
// back: a program and its arguments, never a shell string. That command may
// focus a window too, so with keepPointer warps are held off first, and for
// longer, as it moves the windows one by one. Once it is done, the window that
// was clicked takes the focus, whichever the command left it on. null without
// a command.
function showCommand(command, keepPointer, address) {
  if (!command || command.length === 0) return null
  var focus = focusCommand(address, keepPointer)
  return ["bash", "-c",
    'before=$1 after=$2; shift 2; [ -z "$before" ] || hyprctl eval "$before" >/dev/null; ' +
    '"$@"; [ -z "$after" ] || hyprctl eval "$after" >/dev/null', "window-bar",
    keepPointer ? "local focus = function() end; " + holdWarps(1500) : "",
    focus ? focus[2] : ""].concat(command)
}

// Dragging a block moves its whole column along the row, stacked windows
// together. The columns, left to right, as { x, w, addresses }: the windows
// of one column share their left edge.
function columns(blocks) {
  var out = []
  for (var i = 0; i < blocks.length; i++) {
    var b = blocks[i], last = out[out.length - 1]
    if (b.hidden || b.floating) continue
    if (last && last.x === b.x) { last.w = Math.max(last.w, b.w); last.addresses.push(b.address) }
    else out.push({ x: b.x, w: b.w, addresses: [b.address] })
  }
  return out
}

// The block at a point on the strip. The gaps between blocks, and above and
// below them, belong to the nearest block across, as a click there is meant.
function blockAt(blocks, x, y) {
  var best = null, far = Infinity
  for (var i = 0; i < blocks.length; i++) {
    var b = blocks[i]
    var d = Math.max(b.x - x, x - b.x - b.w, 0) + Math.max(b.y - y, y - b.y - b.h, 0)
    if (d < far) { far = d; best = b }
  }
  return best
}

// Where a column dragged by one of its windows lands with the pointer at x:
// after every other column whose middle is left of the pointer. steps is how
// many columns it passes, to the left when negative, and mark the x of the gap
// it would go into. null for a window that has no column.
function dropAt(blocks, address, x) {
  var cols = columns(blocks), from = -1, to = 0, i
  for (i = 0; i < cols.length; i++) if (cols[i].addresses.indexOf(address) >= 0) from = i
  if (from < 0) return null
  for (i = 0; i < cols.length; i++) if (i !== from && cols[i].x + cols[i].w / 2 < x) to++
  var steps = to - from, at = steps > 0 ? cols[to].x + cols[to].w : cols[to].x - 1
  return { steps: steps, mark: at }
}

// Moves a window's column that many places, in one command: the window takes
// the focus, as on a click, and the scrolling layout's own swap does the rest.
// On another layout nothing happens. Hyprland sends no event for a swap, so
// the command ends with the one that redraws the strip.
function moveCommand(address, steps, keepPointer) {
  if (typeof address !== "string" || !/^0x[0-9a-f]+$/i.test(address)) return null
  if (typeof steps !== "number" || steps !== Math.round(steps) || steps === 0 || Math.abs(steps) > 100) return null
  return ["hyprctl", "eval",
    'local w = hl.get_window("address:' + address + '"); ' +
    'if not w or w.floating or not w.workspace or w.workspace.tiled_layout ~= "scrolling" then return end; ' +
    "local focus = function() hl.dispatch(hl.dsp.focus({window = w})); " +
      "for _ = 1, " + Math.abs(steps) + ' do hl.dispatch(hl.dsp.layout("swapcol ' + (steps < 0 ? "l" : "r") + '")) end; ' +
      'hl.dispatch(hl.dsp.event("window-bar")) end; ' +
    (keepPointer ? holdWarps(600) : "focus()")]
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
function hoverParts(win, appName) {
  if (!win) return { app: "", title: "" }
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
  return { app: capped(app), title: capped(title) }
}
function capped(t) { return t.length > MAX_HOVER ? t.slice(0, MAX_HOVER - 1) + "\u2026" : t }
function hoverText(win, appName) {
  var p = hoverParts(win, appName)
  return capped(p.app && p.title ? p.app + " \u2014 " + p.title : (p.app || p.title))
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

// The active window's block and icon. The icon takes the lighter of the bar's
// two colours. On a dark bar that is the ink, as on every other block. On a
// light bar it is the colour behind the bar, and the block is made stronger,
// so that the light icon reads as well as the dark one did.
// ink, behind: colours with r, g, b from 0 to 1.
function activeLook(ink, behind) {
  function light(c) {
    function part(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * part(c.r) + 0.7152 * part(c.g) + 0.0722 * part(c.b)
  }
  return light(behind) > light(ink) ? { swapped: true, strength: 0.65 } : { swapped: false, strength: 0.5 }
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
  strip: strip, NOTHING: NOTHING, floatShown: floatShown, rolls: rolls, rollSide: rollSide, pictureSize: pictureSize, toPicture: toPicture,
  layout: layout, unmaximized: unmaximized, cutOff: cutOff, layoutWithHidden: layoutWithHidden, hiddenWorkspaceName: hiddenWorkspaceName,
  showCommand: showCommand, focusCommand: focusCommand,
  columns: columns, blockAt: blockAt, dropAt: dropAt, moveCommand: moveCommand, hoverText: hoverText, hoverParts: hoverParts,
  webAppHost: webAppHost, className: className, iconSize: iconSize,
  iconSourceSize: iconSourceSize, iconDrawnSize: iconDrawnSize,
  shapePaths: shapePaths, shapeSvg: shapeSvg, activeLook: activeLook
}
