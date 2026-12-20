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

  // The tiled windows of this monitor's workspace, from Hyprland's last
  // snapshot; floating windows are not part of the row. While the scratchpad
  // is on show, its windows instead, sliding in from the top as the
  // scratchpad drops down.
  readonly property var windows: root.workspaceId < 0 && !root.scratchShown ? []
    : root.windowsOn(root.scratchShown ? "special:scratchpad" : "", false)

  // This workspace's windows while a "show desktop" key has put them on a
  // special workspace of their own (the hiddenWorkspace setting), the floating
  // ones too: they are drawn as outlines, so a hidden desktop does not look
  // like an empty one.
  readonly property var hiddenWindows: {
    var name = root.scratchShown ? "" : Model.hiddenWorkspaceName(root.conf.hiddenWorkspace, root.workspaceId)
    return name === "" ? [] : root.windowsOn(name, true)
  }

  // The windows on a workspace by its name, or on the one in view for "".
  function windowsOn(name, withFloating) {
    var out = []
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (let i = 0; i < list.length; i++) {
      let ipc = list[i].lastIpcObject
      if (!ipc || !ipc.workspace) continue
      if (name !== "" ? String(ipc.workspace.name) !== name
                      : ipc.workspace.id !== root.workspaceId) continue
      if ((ipc.floating && !withFloating) || ipc.hidden || ipc.mapped === false) continue
      if (!ipc.at || !ipc.size || !(ipc.size[0] > 0) || !(ipc.size[1] > 0)) continue
      out.push({
        address: String(ipc.address || ""),
        x: ipc.at[0], y: ipc.at[1], w: ipc.size[0], h: ipc.size[1],
        appId: String(ipc["class"] || ""),
        title: String(ipc.title || ""),
        floating: !!ipc.floating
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
  readonly property string stripText: JSON.stringify(Model.layoutWithHidden(root.windows, root.hiddenWindows, root.view,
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
    for (let win of root.windows) if (win.address === address) return win
    for (let win of root.hiddenWindows) if (win.address === address) return win
    return null
  }

  // By address, because a class is not an identity. With keepPointer the
  // pointer stays on the bar; Model.focusCommand does the whole click inside
  // Hyprland, including putting the user's warp setting back.
  function focusWindow(address) {
    var cmd = Model.focusCommand(address, root.conf.keepPointer)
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
    if (block.hidden) root.showHidden(block.address)
    else root.focusWindow(block.address)
  }
  function endDrag() { root.dragAddress = ""; root.dragBy = 0; root.drop = null }
  Connections { target: root; function onStripChanged() { root.endDrag() } }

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
      if (dragArea.held === null || dragArea.held.hidden) return
      // A few pixels are a click with an unsteady hand.
      if (!dragArea.moved && Math.abs(mouse.x - dragArea.pressX) < 5) return
      dragArea.moved = true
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
  visible: !root.vertical && root.strip.blocks.length >= 1
  implicitWidth: root.visible ? root.strip.width + (root.framePad + Style.space(6)) * 2 : 0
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
      if (name === "openwindow" || name === "closewindow" || name === "movewindowv2"
          || name === "activewindowv2" || name === "workspacev2" || name === "focusedmonv2"
          || name === "changefloatingmode" || name === "activespecialv2" || name === "activespecial" || name === "fullscreen" || name === "configreloaded"
          || (name === "custom" && String(event.data) === "window-bar")) {   // a swap binding (README)
        refreshSoon.restart()
      }
    }
  }

  Component.onCompleted: { Hyprland.refreshMonitors(); Hyprland.refreshToplevels() }

  Item {
    id: stripItem
    anchors.horizontalCenter: parent.horizontalCenter
    y: (parent.height - height) / 2 + root.slide
    width: root.strip.width
    height: root.stripHeight

    Repeater {
      model: root.strip.blocks

      Rectangle {
        id: block
        required property var modelData
        required property int index
        readonly property var win: root.windowAt(block.modelData.address)
        readonly property bool hidden: block.modelData.hidden === true
        readonly property bool active: !block.hidden && block.modelData.address === root.activeAddress
        readonly property color ink: root.bar ? root.bar.barForeground : Commons.Color.foreground
        readonly property color behind: root.bar ? root.bar.background : Commons.Color.background
        // The scratchpad's blocks are in the accent color, the active one solid,
        // so an open scratchpad is not taken for a workspace.
        readonly property color tint: root.scratchShown ? Commons.Color.accent : block.ink
        readonly property var look: !block.active ? null
          : root.scratchShown ? { swapped: true, strength: 1 } : Model.activeLook(block.ink, block.behind)
        readonly property bool swapped: block.look !== null && block.look.swapped
        // The bar shows a hover label only while its target says the pointer
        // is on it (Bar.showTooltip), as Omarchy's own buttons do.
        readonly property bool tooltipHovered: blockMouse.containsMouse

        readonly property bool dragged: root.dragColumn.indexOf(block.modelData.address) >= 0
        x: modelData.x + (block.dragged ? root.dragBy : 0)
        z: block.dragged ? 1 : 0
        opacity: block.dragged ? 0.7 : 1
        y: modelData.y
        width: modelData.w
        height: modelData.h
        // Plain shapes in the bar's own ink, as the workspace numbers are,
        // and kept quiet: half strength for the active window (stronger on a
        // light bar, where its icon is light: Model.activeLook), a quarter for
        // one on screen, an eighth for one off screen. The app's icon sits in
        // the middle where the block has room (sized in Model.iconSize),
        // solid on every block: faded, the block showed through it and it
        // looked fuzzy (2026-12-13), and in the bar's colours (AppIcon.qml). No letters or numbers (design decisions,
        // 2026-12-10 and 2026-12-11).
        radius: Math.min(2, Style.cornerRadius)
        // A hidden window is an outline: filled means on this workspace now.
        border.width: block.hidden ? 1 : 0
        border.color: Qt.rgba(ink.r, ink.g, ink.b, 0.6)
        color: block.hidden ? "transparent" : Qt.rgba(tint.r, tint.g, tint.b, look ? look.strength : modelData.onScreen ? 0.26 : 0.12)

        AppIcon {
          anchors.centerIn: parent
          name: side > 0 && block.win ? root.appIcon(block.win.appId) : ""
          side: Model.iconSize(block.width, block.height)
          pixelRatio: root.pixelRatio
          oneColor: root.conf.oneColor
          ink: block.swapped ? block.behind : block.ink
          hole: block.swapped ? block.tint : block.behind
        }

        MouseArea {
          id: blockMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.clickBlock(block.modelData)
          onEntered: if (root.bar && block.win) root.bar.showTooltip(block, Model.hoverText(block.win, root.appName(block.win.appId)))
          onExited: if (root.bar) root.bar.hideTooltip(block)
        }
      }
    }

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

    // What is on screen: a bar above and below that part of the row, no
    // sides, so the blocks at the frame's edge are not crossed by a line.
    Repeater {
      model: root.strip.frame !== null ? [-root.framePad, root.stripHeight + root.framePad - 2] : []
      Rectangle {
        required property var modelData
        x: root.strip.frame ? root.strip.frame.x : 0
        y: modelData
        width: root.strip.frame ? root.strip.frame.w - 1 : 0
        height: 2
        radius: 1
        color: root.scratchShown ? Commons.Color.accent : root.bar ? root.bar.barForeground : Commons.Color.foreground
        opacity: root.scratchShown ? 1 : 0.5
      }
    }
  }
}
