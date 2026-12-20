import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

// Turns the Koi live wallpaper on or off. No timers: the state is read once at
// load and again after each click, via koictl.sh.
BarWidget {
  id: root
  moduleName: "io.github.yinon-mitin.koi"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool pondOn: false
  property bool failed: false
  readonly property string script: Qt.resolvedUrl("koictl.sh").toString().replace(/^file:\/\//, "")

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: statusProc
    command: [root.script, "status"]
    stdout: StdioCollector {
      onStreamFinished: root.pondOn = text.trim() === "on"
    }
  }

  Process {
    id: toggleProc
    command: [root.script, "toggle"]
    onExited: function(code) {
      root.failed = code !== 0
      recheck.restart()
    }
  }

  // koi needs a moment to appear in or vanish from the process list.
  Timer {
    id: recheck
    interval: 400
    onTriggered: statusProc.running = true
  }

  Component.onCompleted: statusProc.running = true

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F023A}"
    opacity: root.pondOn ? 1 : 0.45
    tooltipText: root.failed ? strings.t("tooltip.missing")
      : strings.t(root.pondOn ? "tooltip.on" : "tooltip.off")
    onPressed: function(mouseButton) {
      if (!toggleProc.running) toggleProc.running = true
    }
  }
}
