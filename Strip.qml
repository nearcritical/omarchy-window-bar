pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

// One strip as Model.strip lays it out: the blocks, and the frame above and
// below what is on screen. The bar has two, one of them empty but while it
// rolls to another workspace.
Item {
  id: root

  required property var widget   // BarWidget.qml
  required property var hover    // Peek.qml
  required property bool old     // the side that leaves, or is empty
  property var strip: Model.NOTHING

  readonly property var bar: widget.bar
  readonly property int framePad: widget.framePad
  readonly property color ink: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color behind: root.bar ? root.bar.background : Commons.Color.background
  width: strip.width
  visible: !root.old || root.widget.rolling
  height: widget.stripHeight + framePad * 2

  readonly property var turn: widget.rolling
    ? Model.rollSide(root.old, widget.rollAt, widget.rollDir, root.height, widget.width / 2) : null
  transform: Matrix4x4 { matrix: root.turn ? Qt.matrix4x4(root.turn.m) : Qt.matrix4x4() }

  Repeater {
    model: root.strip.blocks

    Rectangle {
      id: block
      required property var modelData
      readonly property bool hidden: block.modelData.hidden === true
      readonly property bool active: !block.hidden && block.modelData.address === (root.old ? root.widget.lastActiveOld : root.widget.activeAddress)
      readonly property color ink: root.ink
      readonly property color behind: root.behind
      // The scratchpad's blocks are in the accent color, the active one solid,
      // so an open scratchpad is not taken for a workspace.
      readonly property color tint: root.strip.scratch ? Commons.Color.accent : block.ink
      readonly property var look: !block.active ? null
        : root.strip.scratch ? { swapped: true, strength: 1 } : Model.activeLook(block.ink, block.behind)
      readonly property bool swapped: block.look !== null && block.look.swapped
      // The bar shows a hover label only while its target says the pointer
      // is on it (Bar.showTooltip), as Omarchy's own buttons do.
      readonly property bool tooltipHovered: blockMouse.containsMouse

      readonly property bool dragged: !root.old && root.widget.dragColumn.indexOf(block.modelData.address) >= 0
      x: modelData.x + (block.dragged ? root.widget.dragBy : 0)
      z: block.dragged ? 1 : 0
      opacity: block.dragged ? 0.7 : 1
      y: modelData.y + root.framePad
      width: modelData.w
      height: modelData.h
      // Plain shapes in the bar's own ink, as the workspace numbers are,
      // and kept quiet: half strength for the active window (stronger on a
      // light bar, where its icon is light: Model.activeLook), a quarter for
      // one on screen, an eighth for one off screen. The app's icon sits in
      // the middle where the block has room (sized in Model.iconSize),
      // solid on every block: faded, the block showed through it and it
      // looked fuzzy (2026-12-13), and in the bar's colours (AppIcon.qml).
      // No letters or numbers (design decisions, 2026-12-10 and 2026-12-11).
      // A floating window's block is rounder, where the theme rounds at all.
      radius: Math.min(modelData.floating ? 4 : 2, Style.cornerRadius)
      // A hidden window is an outline: filled means on this workspace now.
      border.width: block.hidden ? 1 : 0
      border.color: Qt.rgba(ink.r, ink.g, ink.b, 0.6)
      color: block.hidden ? "transparent" : Qt.rgba(tint.r, tint.g, tint.b, look ? look.strength : modelData.onScreen ? 0.26 : 0.12)

      AppIcon {
        anchors.centerIn: parent
        name: side > 0 ? root.widget.appIcon(block.modelData.appId) : ""
        side: Model.iconSize(block.width, block.height)
        pixelRatio: root.widget.pixelRatio
        oneColor: root.widget.conf.oneColor
        ink: block.swapped ? block.behind : block.ink
        hole: block.swapped ? block.tint : block.behind
      }

      MouseArea {
        id: blockMouse
        anchors.fill: parent
        enabled: !root.old
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.widget.clickBlock(block.modelData)
        onEntered: {
          var win = root.widget.windowAt(block.modelData.address)
          if (!win || !root.bar) return
          var name = root.widget.appName(win.appId)
          if (root.widget.conf.pictures) root.hover.enter(block, win, name)
          else root.bar.showTooltip(block, Model.hoverText(win, name))
        }
        onExited: {
          root.hover.leave()
          if (root.bar) root.bar.hideTooltip(block)
        }
      }
    }
  }

  // What is on screen: a bar above and below that part of the row, no
  // sides, so the blocks at the frame's edge are not crossed by a line.
  Repeater {
    model: root.strip.frame !== null ? [0, root.height - 2] : []
    Rectangle {
      required property var modelData
      x: root.strip.frame ? root.strip.frame.x : 0
      y: modelData
      width: root.strip.frame ? root.strip.frame.w - 1 : 0
      height: 2
      radius: 1
      color: root.strip.scratch ? Commons.Color.accent : root.ink
      opacity: root.strip.scratch ? 1 : 0.5
    }
  }

  // A side turned away from the front loses light; less on a light bar, where
  // the same shade looks heavier.
  Rectangle {
    anchors.fill: parent
    anchors.leftMargin: -4
    anchors.rightMargin: -4
    visible: root.turn !== null
    color: "black"
    opacity: root.turn ? root.turn.dark * (root.ink.hslLightness > 0.5 ? 0.5 : 0.22) : 0
  }
}
