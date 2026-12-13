import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// One app's icon in the bar's own two colours: its shape from the
// user, this plugin or Omarchy's icon templates, or, for an app with neither, its own icon
// without its colours (design decision, 2026-12-13).
Item {
  id: root

  property string name: ""   // an icon name, or the path of a picture
  property int side: 0
  property real pixelRatio: 1
  property bool oneColor: true   // off: the app's own icon, as it is
  property color ink: "white"
  property color hole: "black"

  // Loaded at its drawn size in the screen's own pixels and drawn at exactly
  // that many, so at a fractional scale no pixel is blended with its neighbour
  // (Model.iconSourceSize, iconDrawnSize). Blending is left on only for an
  // icon that did not come at the size asked.
  readonly property int pixels: Model.iconSourceSize(side, pixelRatio)
  width: Model.iconDrawnSize(side, pixelRatio)
  height: width
  visible: side > 0 && name !== ""

  readonly property var paths: !oneColor ? [] : Model.shapePaths(name,
    Quickshell.env("HOME") + "/.config/omarchy/icons/papercraft",
    decodeURIComponent(String(Qt.resolvedUrl("shapes")).replace(/^file:\/\//, "")),
    Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy")

  // All places are read at once and each answers for itself: "" while there is
  // nothing, so a missing file is never mistaken for another's.
  component Shape: FileView {
    property string template: ""
    property bool pending: path !== ""
    printErrors: false
    onPathChanged: { template = ""; pending = path !== "" }
    onLoaded: { template = text(); pending = false }
    onLoadFailed: { template = ""; pending = false }
  }
  Shape { id: userShape; path: root.paths[0] || "" }
  Shape { id: ownShape; path: root.paths[1] || "" }
  Shape { id: omarchyShape; path: root.paths[2] || "" }
  readonly property string template: userShape.template || ownShape.template || omarchyShape.template
  readonly property bool searching: template === "" && (userShape.pending || ownShape.pending || omarchyShape.pending)

  readonly property string shape: template === "" ? "" : Model.shapeSvg(template, hex(ink), hex(hole))
  function hex(c) {
    function two(v) { return ("0" + Math.round(v * 255).toString(16)).slice(-2) }
    return "#" + two(c.r) + two(c.g) + two(c.b)
  }

  // For tests/icons.test.sh: what is being drawn, and whether it loaded.
  function state_() { return (shape !== "" ? "shape" : "own") + (image.status === Image.Ready ? " ready " + image.implicitWidth : image.status === Image.Null ? " none" : " waiting") }

  Image {
    id: image
    anchors.fill: parent
    source: root.shape !== "" ? "data:image/svg+xml;charset=utf-8," + encodeURIComponent(root.shape)
      : root.searching || root.side <= 0 || root.name === "" ? ""
      : root.name.charAt(0) === "/" ? "file://" + root.name : Quickshell.iconPath(root.name, true)
    sourceSize.width: root.pixels
    sourceSize.height: root.pixels
    smooth: implicitWidth !== root.pixels || implicitHeight !== root.pixels
    asynchronous: true
    retainWhileLoading: true
    layer.enabled: root.oneColor && root.shape === "" && !root.searching
    layer.effect: MultiEffect { saturation: -1 }
  }
}
