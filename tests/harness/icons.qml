import QtQuick
import Quickshell
import "plugin" as Plugin

// Every way an icon can be found, drawn off screen; icons.test.sh reads the log.
ShellRoot {
  FloatingWindow {
    implicitWidth: 400; implicitHeight: 40; color: "#2e3440"
    Row {
      id: row
      Repeater {
        model: ["herdr-app", "com.mitchellh.ghostty", "firefox", "no-such-app", Quickshell.env("PICTURE"), "/pictures/Mine.png"]
        Plugin.AppIcon { required property string modelData; name: modelData; oneColor: Quickshell.env("ONE_COLOR") !== "0"; side: 12; pixelRatio: 1.6; ink: "#d8dee9"; hole: "#2e3440" }
      }
    }
    Timer {
      interval: 1500; running: true
      onTriggered: {
        for (let i = 0; i < 6; i++) { let a = row.children[i]; console.log("ICON " + i + " " + a.state_()) }
        row.grabToImage(function(r) { r.saveToFile(Quickshell.env("SHOT")); console.log("END"); Qt.quit() }, Qt.size(row.width * 1.6, row.height * 1.6))
      }
    }
  }
}
