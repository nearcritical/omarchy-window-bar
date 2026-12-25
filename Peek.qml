pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// The card under a block the pointer is on: a picture of the window, the app's
// name and the title. Hyprland gives a picture only of a window it is drawing,
// and none of one scrolled off screen, so a small one is taken of each window
// on screen when the row may move, and shown with its time. Pictures
// are kept in memory only, at about the size of the card.
Item {
  id: root

  required property var widget   // BarWidget.qml
  readonly property var bar: widget.bar
  readonly property int maxW: Style.space(260)
  readonly property int maxH: Style.space(170)
  readonly property bool on: widget.conf.pictures && widget.visible

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // By address: { url, w, h, at, held }. held keeps the picture in memory.
  property var kept: ({})
  // The windows a picture is being taken of, by address.
  property var taking: []

  function addressOf(top) { return "0x" + String(top.address).replace(/^0x/, "") }
  function handleOf(address) {
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (let top of list) if (top && root.addressOf(top) === address) return top.wayland
    return null
  }

  // The focus is moving, and the row may with it: a picture of what is still on
  // screen, and another once the row has come to rest, for with animations off
  // it has moved before anyone is told.
  function rowMoves(opening) {
    // Not while the strip rolls: taking one holds the bar up for a moment.
    if (!root.widget.rolling) root.keep(Model.toPicture(root.widget.windows, root.widget.view, opening))
    rest.restart()
  }
  Timer { id: rest; interval: 600; onTriggered: root.keep(Model.toPicture(root.widget.windows, root.widget.view, false)) }

  // Takes a picture of each, unless one was taken a moment ago.
  function keep(addresses) {
    if (!root.on) return
    var now = Date.now()
    var more = addresses.filter(a => root.taking.indexOf(a) < 0 && !(root.kept[a] && now - root.kept[a].at < 1500))
    if (more.length > 0) root.taking = root.taking.concat(more)
  }
  function took(address, shot) {
    root.taking = root.taking.filter(a => a !== address)
    if (shot === null) return
    // Those of closed windows go when the next one is taken.
    var open = {}, next = {}, list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (let top of list) if (top) open[root.addressOf(top)] = true
    for (let a in root.kept) if (open[a]) next[a] = root.kept[a]
    next[address] = shot
    root.kept = next
  }

  // Outside what the bar shows: the widget clips.
  Item {
    y: root.widget.height + 10
    Repeater {
      model: ScriptModel { values: root.taking }
      ScreencopyView {
        id: shot
        required property var modelData
        captureSource: root.handleOf(shot.modelData)
        paintCursor: false
        readonly property var fit: Model.pictureSize(sourceSize.width, sourceSize.height, root.maxW * 2, root.maxH * 2)
        width: fit.w
        height: fit.h
        onHasContentChanged: if (hasContent) Qt.callLater(shot.take)
        function take() {
          var fit = shot.fit, address = shot.modelData
          var ok = fit.w > 0 && shot.grabToImage(function(result) {
            root.took(address, { url: result.url, held: result, w: fit.w, h: fit.h, at: Date.now() })
          }, Qt.size(fit.w, fit.h))
          if (!ok) root.took(address, null)
        }
        // Nothing came: the window is not being drawn.
        Timer { interval: 500; running: true; onTriggered: root.took(shot.modelData, null) }
      }
    }
  }

  // The block the pointer is on, and what the card says of it.
  property Item target: null
  property string address: ""
  property string name: ""
  property string title: ""
  property double since: 0
  property bool open: false
  readonly property var picture: root.kept[root.address] || null

  function enter(block, win, appName) {
    var label = Model.hoverParts(win, appName)
    root.target = block
    root.address = win.address
    root.name = label.app
    root.title = label.title
    root.since = Date.now()
    root.keep([win.address])
    // As the bar's own labels do: a wait for the first, none for the next.
    if (warm.running) root.open = true
    else wait.restart()
  }
  function leave() {
    wait.stop()
    if (root.open) warm.restart()
    root.open = false
    root.target = null
  }
  Timer { id: wait; interval: 400; onTriggered: root.open = root.target !== null }
  Timer { id: warm; interval: 300 }

  // When it was taken, for a picture that is not of now.
  readonly property string seen: {
    if (!root.picture || root.picture.at >= root.since - 1500) return ""
    var at = new Date(root.picture.at), today = new Date(root.since)
    var where = Qt.locale(Commons.I18n.formatLocale)
    // The narrow space some locales put before AM and PM is missing from the
    // bar's font, and drawn as next to nothing.
    var said = at.toDateString() === today.toDateString()
      ? at.toLocaleTimeString(where, Locale.ShortFormat) : at.toLocaleString(where, Locale.ShortFormat)
    return strings.t("asSeen").arg(said.split(String.fromCharCode(0x202f)).join(" "))
  }

  component Line: Text {
    textFormat: Text.PlainText
    visible: text !== ""
    elide: Text.ElideRight
    color: Commons.Color.tooltip.text
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.pixelSize: Style.font.body
  }

  PopupWindow {
    id: card
    visible: root.open && root.target !== null
    color: "transparent"
    mask: Region {}   // the pointer goes through it
    implicitWidth: Math.ceil(bubble.implicitWidth)
    implicitHeight: Math.ceil(bubble.implicitHeight)

    // As the bar's own label: each show starts at a whole-number scale, so it
    // stays clear until it has the bar's.
    readonly property var barWindow: root.widget.QsWindow.window
    readonly property bool scaleReady: visible && !!barWindow && Math.round(devicePixelRatio * 120) === Math.round(barWindow.devicePixelRatio * 120)
    property bool revealed: false
    onVisibleChanged: if (!visible) revealed = false
    onScaleReadyChanged: if (scaleReady) Qt.callLater(function() { if (card.scaleReady) card.revealed = true })
    onImplicitWidthChanged: if (visible) anchor.updateAnchor()

    anchor {
      window: card.barWindow
      adjustment: PopupAdjustment.Slide
      edges: Edges.Top | Edges.Left
      gravity: Edges.Bottom | Edges.Right
      rect.width: 1
      rect.height: 1
      onAnchoring: {
        var target = root.target, window = card.barWindow
        if (!target || !window) return
        var below = !root.bar || root.bar.position !== "bottom"
        var at = window.contentItem.mapFromItem(root.widget, 0, below ? root.widget.height + 6 : -card.implicitHeight - 6)
        var middle = window.contentItem.mapFromItem(target, target.width / 2, 0).x
        // qmllint disable unresolved-type
        card.anchor.rect.x = Math.round(Math.max(6, Math.min(middle - card.implicitWidth / 2, window.width - card.implicitWidth - 6)))
        card.anchor.rect.y = Math.round(at.y)
        // qmllint enable unresolved-type
      }
    }

    BorderSurface {
      id: bubble
      opacity: card.revealed ? 1 : 0
      implicitWidth: lines.width + 20
      implicitHeight: lines.height + 18
      color: Commons.Color.tooltip.background
      borderSpec: Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, 1)
      radius: Style.cornerRadius

      Column {
        id: lines
        x: 10
        y: 9
        spacing: 2
        width: Math.min(root.maxW, Math.max(image.visible ? image.width : 0, app.implicitWidth, title.implicitWidth, time.implicitWidth))

        Image {
          id: image
          readonly property var fit: root.picture ? Model.pictureSize(root.picture.w, root.picture.h, root.maxW, root.maxH) : { w: 0, h: 0 }
          visible: root.picture !== null
          anchors.horizontalCenter: parent.horizontalCenter
          width: fit.w
          height: fit.h
          source: root.picture ? root.picture.url : ""
          mipmap: true
        }
        Item { width: 1; height: 4; visible: image.visible }
        Line { id: app; width: lines.width; text: root.name; font.bold: true }
        Line { id: title; width: lines.width; text: root.title; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Line { id: time; width: lines.width; text: root.seen; opacity: 0.7; font.pixelSize: Style.font.bodySmall }
      }
    }
  }
}
