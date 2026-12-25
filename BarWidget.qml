pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model
import "Settings.js" as Settings

// Window Bar: a miniature of the windows on the current workspace, for
// Hyprland's scrolling layout, where a window can sit wholly off screen. Each
// tiled window is a plain block in proportion to its size, the active one
// strongest, and a bar above and below marks the part of the row on screen.
// A click on a block focuses that window, which scrolls it into view;
// dragging it moves its column along the row.
// Horizontal bars only: on a side bar it stays hidden (design decision,
// 2026-12-10).
BarWidget {
  id: root
  moduleName: "io.github.nearcritical.window-bar"

  // Settings from the bar entry, defaults in Settings.js: pixels one screen
  // width takes, the widest the strip grows, whether a click leaves the
  // pointer on the bar, and whether the app icons take the bar's colours.
  readonly property var conf: Settings.resolve(root.settings)
  readonly property int unit: conf.unit
  readonly property int maxStripWidth: conf.maxWidth
  readonly property int stripHeight: Math.max(8, root.barSize - Style.space(10))
  readonly property int framePad: 3
  // Screen pixels to one of the bar's units, from the window: Qt's own
  // Screen.devicePixelRatio says 2 on a screen scaled to 1.6.
  readonly property real pixelRatio: root.QsWindow.window ? root.QsWindow.window.devicePixelRatio : 1

  readonly property var monitor: {
    var window = root.QsWindow.window
    var screen = window ? window.screen : null
    return screen ? Hyprland.monitorFor(screen) : Hyprland.focusedMonitor
  }
  readonly property int workspaceId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
  readonly property string activeAddress: {
    var top = Hyprland.activeToplevel
    return top && top.address ? "0x" + String(top.address).replace(/^0x/, "") : ""
  }

  // What the strip draws, from Hyprland's last snapshot, worked out in one go
  // so that a change of workspace never pairs one's number with another's
  // windows. The tiled windows of this monitor's workspace; the floating ones,
  // which are not part of the row; and this workspace's windows while a "show
  // desktop" key has put them on a special workspace of their own (the
  // hiddenWorkspace setting), drawn as outlines so a hidden desktop does not
  // look like an empty one. While the scratchpad is on show, its windows
  // instead, sliding in from the top as the scratchpad drops down.
  readonly property var row: {
    var ws = root.workspaceId, scratch = root.scratchShown
    var shown = ws < 0 && !scratch ? [] : root.windowsOn(scratch ? "special:scratchpad" : "", ws)
    var parked = scratch ? "" : Model.hiddenWorkspaceName(root.conf.hiddenWorkspace, ws)
    return {
      ws: ws, scratch: scratch,
      tiled: Model.unmaximized(shown.filter(w => !w.floating), root.view),
      hidden: parked === "" ? [] : Model.unmaximized(root.windowsOn(parked, ws), root.view),
      floating: root.conf.floating ? shown.filter(w => w.floating && Model.floatShown(w, root.conf.floatingIgnore)) : []
    }
  }
  readonly property var windows: root.row.tiled

  // The windows on a workspace by its name, or on the one in view for "".
  function windowsOn(name, ws) {
    var out = []
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (let i = 0; i < list.length; i++) {
      let ipc = list[i].lastIpcObject
      if (!ipc || !ipc.workspace) continue
      if (name !== "" ? String(ipc.workspace.name) !== name
                      : ipc.workspace.id !== ws) continue
      if (ipc.hidden || ipc.mapped === false) continue
      if (!ipc.at || !ipc.size || !(ipc.size[0] > 0) || !(ipc.size[1] > 0)) continue
      out.push({
        address: String(ipc.address || ""),
        x: ipc.at[0], y: ipc.at[1], w: ipc.size[0], h: ipc.size[1],
        appId: String(ipc["class"] || ""),
        title: String(ipc.title || ""),
        floating: !!ipc.floating,
        full: ipc.fullscreen > 0
      })
    }
    return out
  }

  // Whether this monitor shows the scratchpad.
  readonly property bool scratchShown: {
    var ipc = root.monitor ? root.monitor.lastIpcObject : null
    return !!(ipc && ipc.specialWorkspace && String(ipc.specialWorkspace.name) === "special:scratchpad")
  }
  // The slide: the strip's content drops in from the top when the
  // scratchpad shows and from below when it hides again.
  property real slide: 0
  onScratchShownChanged: {
    slideAnim.from = scratchShown ? -(stripHeight + framePad * 2 + 2) : (stripHeight + framePad * 2 + 2)
    slideAnim.restart()
  }
  NumberAnimation { id: slideAnim; target: root; property: "slide"; to: 0; duration: Style.duration(220); easing.type: Easing.OutCubic }

  // The area the row is laid out in: the monitor less what the bar reserves.
  readonly property var view: {
    var ipc = root.monitor ? root.monitor.lastIpcObject : null
    var window = root.QsWindow.window
    var screen = window ? window.screen : null
    if (!ipc || !screen) return null
    var reserved = ipc.reserved || [0, 0, 0, 0]
    return {
      x: ipc.x, y: ipc.y + reserved[1],
      w: screen.width, h: screen.height - reserved[1] - reserved[3]
    }
  }

  // Through text, so a refresh that finds nothing moved changes nothing: the
  // blocks are not made anew, and a drag or a hover label on them lives on.
  readonly property string stripText: JSON.stringify(Model.strip(root.row, root.view,
    { height: root.stripHeight, unit: root.unit, maxWidth: root.maxStripWidth }))
  readonly property var strip: JSON.parse(root.stripText)

  // The app's own name from its desktop entry ("Mozilla Firefox" for the
  // class "firefox"), looked up only on hover; "" leaves the class in its place.
  function appName(appId) {
    if (!appId) return ""
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry && entry.name) return String(entry.name)
    // A web app's window class names its site, not its launcher: take the
    // name of a launcher that opens that site, if there is one.
    var host = Model.webAppHost(appId)
    if (!host) return ""
    var apps = DesktopEntries.applications ? DesktopEntries.applications.values : []
    for (let i = 0; i < apps.length; i++) {
      if (String(apps[i].execString || "").indexOf("://" + host) >= 0 && apps[i].name) return String(apps[i].name)
    }
    return ""
  }

  // The app's icon from the same desktop entry, a name or a path; a web app
  // takes its launcher's icon. "" when there is none: the block stays plain.
  function appIcon(appId) {
    if (!appId) return ""
    var entry = DesktopEntries.heuristicLookup(appId)
    var name = entry && entry.icon ? String(entry.icon) : ""
    if (!name) {
      let host = Model.webAppHost(appId)
      let apps = host && DesktopEntries.applications ? DesktopEntries.applications.values : []
      for (let i = 0; i < apps.length; i++) {
        if (String(apps[i].execString || "").indexOf("://" + host) >= 0 && apps[i].icon) { name = String(apps[i].icon); break }
      }
    }
    return name
  }

  function windowAt(address) {
    for (let list of [root.row.tiled, root.row.floating, root.row.hidden])
      for (let win of list) if (win.address === address) return win
    return null
  }

  // By address, because a class is not an identity. With keepPointer the
  // pointer stays on the bar; Model.focusCommand does the whole click inside
  // Hyprland, including putting the user's warp setting back.
  function focusWindow(address, floating) {
    var cmd = Model.focusCommand(address, root.conf.keepPointer, floating === true)
    if (cmd !== null) Quickshell.execDetached(cmd)
  }

  // A hidden window: the user's command brings them all back, and the one
  // clicked gets the focus. Without a command the
  // click is the ordinary one, on which Hyprland shows their workspace.
  function showHidden(address) {
    var cmd = Model.showCommand(root.conf.hiddenCommand, root.conf.keepPointer, address)
    if (cmd !== null) Quickshell.execDetached(cmd)
    else root.focusWindow(address)
  }

  // The drag in progress: the address of the block held, how far it has
  // moved, and where it would land (Model.dropAt). The blocks are made anew
  // when the row changes, which ends a drag.
  property string dragAddress: ""
  property real dragBy: 0
  property var drop: null
  readonly property var dragColumn: {
    if (root.dragAddress === "") return []
    for (let col of Model.columns(root.strip.blocks)) if (col.addresses.indexOf(root.dragAddress) >= 0) return col.addresses
    return []
  }
  function clickBlock(block) {
    peek.leave()
    if (block.hidden) root.showHidden(block.address)
    else root.focusWindow(block.address, block.floating)
  }
  function endDrag() { root.dragAddress = ""; root.dragBy = 0; root.drop = null }
  Connections {
    target: root
    function onStripChanged() {
      root.endDrag()
      peek.leave()
      root.startRoll()
    }
  }

  // The roll: when another workspace comes into view the strip turns like a
  // square bar round its long axis, up for a higher number and down for a
  // lower one (Model.rolls, rollSide). The strip is drawn on one of two sides;
  // the other takes the new one, so the one that leaves stays as it was drawn.
  property var lastStrip: null
  property string lastActive: ""     // the active window of the strip in view
  property string lastActiveOld: ""  // and of the one that leaves
  property int front: 0
  property int rollDir: 1
  property real rollAt: 1
  property bool rolling: false
  readonly property var sides: [sideA, sideB]
  onActiveAddressChanged: root.noteActive()
  function noteActive() {
    if (root.lastStrip && root.lastStrip.blocks.some(b => b.address === root.activeAddress)) root.lastActive = root.activeAddress
  }
  function startRoll() {
    var was = root.lastStrip, now = root.strip
    if (root.conf.roll && rollAnim.duration > 0 && Model.rolls(was, now)) {
      rollAnim.stop()
      root.rollDir = now.ws > was.ws ? 1 : -1
      root.rollAt = 0
      root.front = 1 - root.front
      root.lastActiveOld = root.lastActive
      root.rolling = true
      rollAnim.start()
    }
    root.sides[root.front].strip = now
    root.lastStrip = now
    root.noteActive()
  }
  // Longer than the 300 ms the bar's other motion keeps to: any shorter and it
  // no longer reads as a turn.
  NumberAnimation {
    id: rollAnim
    target: root; property: "rollAt"; from: 0; to: 1
    duration: Style.duration(360); easing.type: Easing.OutCubic
    onFinished: {
      root.rolling = false
      root.sides[1 - root.front].strip = Model.NOTHING
    }
  }

  // The bar's slot that holds this widget, or null. Its own pointer area lies
  // over the widget and takes every left press, to move the widget along the
  // bar, so a drag never reaches a block; the drag area below goes into the
  // slot, above that one. Not found in some later Omarchy, a drag moves the
  // widget again and the clicks still work.
  readonly property Item slot: {
    for (var p = root.parent; p; p = p.parent) if ("widgetHolder" in p && "activeItem" in p) return p
    return null
  }

  // Over the blocks only: beside them, a drag still moves the widget.
  MouseArea {
    id: dragArea
    parent: root.slot || root
    z: 1
    visible: root.slot !== null && root.visible
    x: stripItem.x
    width: stripItem.width
    height: root.height
    acceptedButtons: Qt.LeftButton
    cursorShape: dragArea.moved ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    property var held: null
    property real pressX: 0
    property bool moved: false
    onPressed: mouse => {
      dragArea.moved = false
      dragArea.pressX = mouse.x
      dragArea.held = Model.blockAt(root.strip.blocks, mouse.x, mouse.y - stripItem.y)
      if (dragArea.held === null) mouse.accepted = false
    }
    onPositionChanged: mouse => {
      if (dragArea.held === null || dragArea.held.hidden || dragArea.held.floating) return
      // A few pixels are a click with an unsteady hand.
      if (!dragArea.moved && Math.abs(mouse.x - dragArea.pressX) < 5) return
      dragArea.moved = true
      peek.leave()
      root.dragAddress = dragArea.held.address
      root.dragBy = mouse.x - dragArea.pressX
      root.drop = Model.dropAt(root.strip.blocks, root.dragAddress, mouse.x)
    }
    onReleased: {
      var held = dragArea.held, drop = root.drop, dragged = dragArea.moved
      dragArea.held = null
      dragArea.moved = false
      root.endDrag()
      if (held === null) return
      if (!dragged) { root.clickBlock(held); return }
      var cmd = drop ? Model.moveCommand(held.address, drop.steps, root.conf.keepPointer) : null
      if (cmd !== null) Quickshell.execDetached(cmd)
    }
    onCanceled: { dragArea.held = null; dragArea.moved = false; root.endDrag() }
  }

  // Shown from the first window on, so the strip does not come and go; an
  // empty workspace shows nothing. Hidden windows count.
  // It stays for the roll to an empty one.
  visible: !root.vertical && (root.strip.blocks.length >= 1 || root.rolling)
  implicitWidth: root.visible ? stripItem.width + (root.framePad + Style.space(6)) * 2 : 0
  clip: true
  implicitHeight: root.barSize

  // Hyprland's window list does not follow moves and focus on its own. The
  // second refresh catches a position still settling after the first.
  Timer { id: refreshSoon; interval: 60; onTriggered: { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); refreshLate.restart() } }
  Timer { id: refreshLate; interval: 350; onTriggered: Hyprland.refreshToplevels() }

  // A click into a window that is partly off screen scrolls it into view, and
  // Hyprland sends no event for it when the window had the focus already, as
  // it does once the pointer is on it (follow_mouse). So while the active
  // window is partly off screen, its position is looked up again and again.
  readonly property bool activeCutOff: {
    for (let win of root.windows) if (win.address === root.activeAddress) return Model.cutOff(win, root.view)
    return false
  }
  Timer {
    interval: 200
    repeat: true
    running: root.visible && root.activeCutOff
    onTriggered: Hyprland.refreshToplevels()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      // Before the row moves: a window scrolled off screen gives no picture.
      if (name === "openwindow" || name === "activewindowv2") peek.rowMoves(name === "openwindow")
      if (name === "openwindow" || name === "closewindow" || name === "movewindowv2"
          || name === "activewindowv2" || name === "workspacev2" || name === "focusedmonv2"
          || name === "changefloatingmode" || name === "activespecialv2" || name === "activespecial" || name === "fullscreen" || name === "configreloaded"
          || (name === "custom" && String(event.data) === "window-bar")) {   // a swap binding (README)
        refreshSoon.restart()
      }
    }
  }

  Component.onCompleted: { root.startRoll(); Hyprland.refreshMonitors(); Hyprland.refreshToplevels() }

  Peek { id: peek; widget: root }

  Item {
    id: stripItem
    anchors.horizontalCenter: parent.horizontalCenter
    y: (parent.height - height) / 2 + root.slide
    width: Math.max(sideA.width, sideB.width)
    height: root.stripHeight

    Strip { id: sideA; y: -root.framePad; widget: root; hover: peek; old: root.front !== 0 }
    Strip { id: sideB; y: -root.framePad; widget: root; hover: peek; old: root.front !== 1 }

    // Where the column being dragged would land.
    Rectangle {
      visible: root.drop !== null && root.drop.steps !== 0
      x: (root.drop ? root.drop.mark : 0) - 1
      y: 0
      z: 2
      width: 2
      height: root.stripHeight
      color: Commons.Color.accent
    }
  }
}
