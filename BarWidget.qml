import QtQuick
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import qs.Ui

// Turns the Koi live wallpaper on or off, per workspace.
// Left click: this workspace. Right click: every workspace.
// Koi is one surface shown on every workspace, so "off here" means koi is
// stopped while this workspace is focused; koictl.sh does that on each change.
// No polling: the state is read at load and after each click or workspace change.
BarWidget {
  id: root
  moduleName: "io.github.yinon-mitin.koi"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool pondOn: false
  property bool failed: false
  readonly property var workspace: Hyprland.focusedWorkspace
  // Passing the id keeps the script and the widget agreed on which workspace
  // this is; with none, the script asks Hyprland itself.
  readonly property var wsArgs: workspace && Number.isInteger(workspace.id) ? [String(workspace.id)] : []
  readonly property string script: Qt.resolvedUrl("koictl.sh").toString().replace(/^file:\/\//, "")

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function run(args) {
    if (worker.running) return
    worker.command = [root.script].concat(args)
    worker.running = true
  }

  Process {
    id: worker
    onExited: function(code) {
      root.failed = code !== 0
      recheck.restart()
    }
  }

  Process {
    id: statusProc
    command: [root.script, "status"].concat(root.wsArgs)
    stdout: StdioCollector {
      onStreamFinished: root.pondOn = text.trim() === "on"
    }
  }

  // koi needs a moment to appear in or vanish from the process list.
  Timer {
    id: recheck
    interval: 400
    onTriggered: statusProc.running = true
  }

  // A burst of workspace switches settles into one start or stop.
  Timer {
    id: follow
    interval: 150
    onTriggered: root.run(["apply"].concat(root.wsArgs))
  }

  onWorkspaceChanged: follow.restart()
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
      if (mouseButton === Qt.RightButton) root.run(["all", "toggle"].concat(root.wsArgs))
      else root.run(["toggle"].concat(root.wsArgs))
    }
  }
}
