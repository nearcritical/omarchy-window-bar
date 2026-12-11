pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model
import "Settings.js" as Settings

// Window Bar: a miniature of the windows on the current workspace, for
// Hyprland's scrolling layout, where a window can sit wholly off screen. Each
// tiled window is a plain block in proportion to its size, the active one
// strongest, and a bar above and below marks the part of the row on screen.
// A click on a block focuses that window, which scrolls it into view.
// Horizontal bars only: on a side bar it stays hidden (design decision,
// 2026-12-10).
BarWidget {
  id: root
  moduleName: "io.github.nearcritical.window-bar"

  // Settings from the bar entry, defaults in Settings.js: pixels one screen
  // width takes, the widest the strip grows, and whether a click leaves the
  // pointer on the bar.
  readonly property var conf: Settings.resolve(root.settings)
  readonly property int unit: conf.unit
  readonly property int maxStripWidth: conf.maxWidth
  readonly property int stripHeight: Math.max(8, root.barSize - Style.space(10))
  readonly property int framePad: 3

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
  readonly property var windows: {
    var out = []
    if (root.workspaceId < 0 && !root.scratchShown) return out
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (let i = 0; i < list.length; i++) {
      let ipc = list[i].lastIpcObject
      if (!ipc || !ipc.workspace) continue
      if (root.scratchShown ? String(ipc.workspace.name) !== "special:scratchpad"
                            : ipc.workspace.id !== root.workspaceId) continue
      if (ipc.floating || ipc.hidden || ipc.mapped === false) continue
      if (!ipc.at || !ipc.size || !(ipc.size[0] > 0) || !(ipc.size[1] > 0)) continue
      out.push({
        address: String(ipc.address || ""),
        x: ipc.at[0], y: ipc.at[1], w: ipc.size[0], h: ipc.size[1],
        appId: String(ipc["class"] || ""),
        title: String(ipc.title || "")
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

  readonly property var strip: Model.layout(root.windows, root.view,
    { height: root.stripHeight, unit: root.unit, maxWidth: root.maxStripWidth })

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

  // The app's icon from the same desktop entry, as a themed path; a web app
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
    if (!name) return ""
    if (name.charAt(0) === "/") return "file://" + name
    return Quickshell.iconPath(name, true)
  }

  function windowAt(address) {
    for (let i = 0; i < root.windows.length; i++) {
      if (root.windows[i].address === address) return root.windows[i]
    }
    return null
  }

  // By address, because a class is not an identity. With keepPointer the
  // pointer stays on the bar: Hyprland warps it to the focused window's
  // centre, so warps go off with the focus and the user's own setting is put
  // back 0.6 s later (the scrolling layout moves first, the warp follows).
  // The setting is read before each click, not assumed.
  property string pendingAddress: ""
  property bool restoreWarps: false

  function focusWindow(address) {
    if (Model.focusCommand(address, false) === null) return
    if (!root.conf.keepPointer) {
      Quickshell.execDetached(Model.focusCommand(address, false))
    } else if (warpRestore.running) {
      // A click while warps are still held: the setting read now would be
      // ours, so keep the one read before and wait again.
      Quickshell.execDetached(Model.focusCommand(address, true))
      warpRestore.restart()
    } else {
      root.pendingAddress = address
      warpProbe.running = true
    }
  }

  Process {
    id: warpProbe
    command: ["hyprctl", "getoption", "cursor:no_warps", "-j"]
    stdout: StdioCollector { id: warpOut }
    onExited: {
      var own = Model.parseNoWarps(warpOut.text)
      var address = root.pendingAddress
      root.pendingAddress = ""
      // Unreadable, or warps already off: focus and leave the setting alone.
      root.restoreWarps = own === false
      Quickshell.execDetached(Model.focusCommand(address, root.restoreWarps))
      if (root.restoreWarps) warpRestore.restart()
    }
  }

  Timer {
    id: warpRestore
    interval: 600
    onTriggered: if (root.restoreWarps) Quickshell.execDetached(Model.warpsCommand(false))
  }

  // Shown from the first window on, so the strip does not come and go; an
  // empty workspace shows nothing.
  visible: !root.vertical && root.strip.blocks.length >= 1
  implicitWidth: root.visible ? root.strip.width + (root.framePad + Style.space(6)) * 2 : 0
  clip: true
  implicitHeight: root.barSize

  // Hyprland's window list does not follow moves and focus on its own. The
  // second refresh catches a position still settling after the first.
  Timer { id: refreshSoon; interval: 60; onTriggered: { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); refreshLate.restart() } }
  Timer { id: refreshLate; interval: 350; onTriggered: Hyprland.refreshToplevels() }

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
        readonly property bool active: block.modelData.address === root.activeAddress
        readonly property color ink: root.bar ? root.bar.barForeground : Commons.Color.foreground
        // The bar shows a hover label only while its target says the pointer
        // is on it (Bar.showTooltip), as Omarchy's own buttons do.
        readonly property bool tooltipHovered: blockMouse.containsMouse

        x: modelData.x
        y: modelData.y
        width: modelData.w
        height: modelData.h
        // Plain shapes in the bar's own ink, as the workspace numbers are,
        // and kept quiet: half strength for the active window, a quarter for
        // one on screen, an eighth for one off screen. The app's icon sits in
        // the middle where the block has room (sized in Model.iconSize),
        // full strength on the active window and faded on the rest; no
        // letters or numbers (design decisions, 2026-12-10 and 2026-12-11).
        radius: Math.min(2, Style.cornerRadius)
        color: Qt.rgba(ink.r, ink.g, ink.b, active ? 0.5 : modelData.onScreen ? 0.26 : 0.12)

        Image {
          readonly property int side: Model.iconSize(block.width, block.height)
          anchors.centerIn: parent
          width: side
          height: side
          visible: side > 0 && String(source) !== ""
          source: side > 0 && block.win ? root.appIcon(block.win.appId) : ""
          sourceSize.width: 32
          sourceSize.height: 32
          smooth: true
          mipmap: true
          asynchronous: true
          opacity: block.active ? 1 : block.modelData.onScreen ? 0.7 : 0.4
        }

        MouseArea {
          id: blockMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.focusWindow(block.modelData.address)
          onEntered: if (root.bar && block.win) root.bar.showTooltip(block, Model.hoverText(block.win, root.appName(block.win.appId)))
          onExited: if (root.bar) root.bar.hideTooltip(block)
        }
      }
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
        color: root.bar ? root.bar.barForeground : Commons.Color.foreground
        opacity: 0.5
      }
    }
  }
}
