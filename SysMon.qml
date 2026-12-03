import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// RAM / swap / CPU usage in one bordered box. Each number shifts from green
// through yellow to red as it climbs. Left click opens btop.
//
// Optional per-widget settings in shell.json:
//   interval  seconds between samples (default 2)
//   okAt      percent at or below which a number is fully green (default 40)
//   warnAt    percent at which it is fully yellow (default 70)
//   critAt    percent at or above which it is fully red (default 90)
BarWidget {
  id: root
  moduleName: "io.github.jc731.sysmon"

  property int memPercent: 0
  property int swapPercent: 0
  property int cpuPercent: 0

  property real memUsedKb: 0
  property real memTotalKb: 0
  property real swapUsedKb: 0
  property real swapTotalKb: 0

  // Previous /proc/stat counters; CPU usage is the change between samples.
  property real lastCpuTotal: -1
  property real lastCpuIdle: 0

  readonly property color okColor: "#8fc46a"
  readonly property color warnColor: "#e5c453"
  readonly property color critColor: "#e5534b"

  readonly property real okAt: Number(setting("okAt", 40))
  readonly property real warnAt: Number(setting("warnAt", 70))
  readonly property real critAt: Number(setting("critAt", 90))

  function mix(a, b, t) {
    t = Math.max(0, Math.min(1, t))
    return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
  }

  function usageColor(percent) {
    if (percent <= okAt) return okColor
    if (percent < warnAt) return mix(okColor, warnColor, (percent - okAt) / Math.max(1, warnAt - okAt))
    return mix(warnColor, critColor, (percent - warnAt) / Math.max(1, critAt - warnAt))
  }

  function meminfoKb(text, key) {
    var match = text.match(new RegExp("^" + key + ":\\s+(\\d+)", "m"))
    return match ? Number(match[1]) : 0
  }

  function parseMeminfo(text) {
    var total = meminfoKb(text, "MemTotal")
    var available = meminfoKb(text, "MemAvailable")
    var swapTotal = meminfoKb(text, "SwapTotal")
    var swapFree = meminfoKb(text, "SwapFree")

    memTotalKb = total
    memUsedKb = Math.max(0, total - available)
    swapTotalKb = swapTotal
    swapUsedKb = Math.max(0, swapTotal - swapFree)
    memPercent = total > 0 ? Math.round(memUsedKb / total * 100) : 0
    swapPercent = swapTotal > 0 ? Math.round(swapUsedKb / swapTotal * 100) : 0
  }

  // First line of /proc/stat: cpu user nice system idle iowait irq softirq steal ...
  function parseStat(text) {
    var match = text.match(/^cpu\s+(.*)$/m)
    if (!match) return
    var fields = match[1].trim().split(/\s+/).map(Number)
    if (fields.length < 4) return

    var total = 0
    for (var i = 0; i < Math.min(fields.length, 8); i++) total += fields[i] || 0
    var idle = (fields[3] || 0) + (fields[4] || 0)

    if (lastCpuTotal >= 0 && total > lastCpuTotal) {
      var busy = 1 - (idle - lastCpuIdle) / (total - lastCpuTotal)
      cpuPercent = Math.round(Math.max(0, Math.min(1, busy)) * 100)
    }
    lastCpuTotal = total
    lastCpuIdle = idle
  }

  function gib(kb) {
    return (kb / 1048576).toFixed(1)
  }

  readonly property string tooltipText:
    "RAM  " + gib(memUsedKb) + " / " + gib(memTotalKb) + " GiB (" + memPercent + "%)\n" +
    (swapTotalKb > 0
      ? "Swap " + gib(swapUsedKb) + " / " + gib(swapTotalKb) + " GiB (" + swapPercent + "%)\n"
      : "Swap none\n") +
    "CPU  " + cpuPercent + "%"

  readonly property var stats: [
    { icon: "", value: memPercent },   // memory stick
    { icon: "", value: swapPercent },  // swap arrows
    { icon: "", value: cpuPercent }    // chip
  ]

  implicitWidth: vertical ? barSize : box.implicitWidth + Style.spacing.md
  implicitHeight: vertical ? box.implicitHeight + Style.spacing.md : barSize

  FileView {
    id: meminfoFile
    path: "/proc/meminfo"
    onLoaded: root.parseMeminfo(text())
  }

  FileView {
    id: statFile
    path: "/proc/stat"
    onLoaded: root.parseStat(text())
  }

  Timer {
    interval: Math.max(1, Number(root.setting("interval", 2))) * 1000
    running: true
    repeat: true
    onTriggered: {
      meminfoFile.reload()
      statFile.reload()
    }
  }

  Rectangle {
    id: box
    anchors.centerIn: parent
    implicitWidth: grid.implicitWidth + (root.vertical ? Style.spacing.sm : Style.spacing.lg * 2)
    implicitHeight: root.vertical
      ? grid.implicitHeight + Style.spacing.md * 2
      : Math.max(grid.implicitHeight + Style.spacing.xs * 2, root.barSize - 6)
    width: implicitWidth
    height: implicitHeight
    radius: Math.min(4, Style.cornerRadius > 0 ? Style.cornerRadius : 4)
    color: Util.alpha(Commons.Color.foreground, mouse.containsMouse ? 0.14 : 0.07)
    border.width: 1
    border.color: Util.alpha(Commons.Color.foreground, 0.28)

    Grid {
      id: grid
      anchors.centerIn: parent
      columns: root.vertical ? 1 : root.stats.length
      columnSpacing: Style.spacing.xl
      rowSpacing: Style.spacing.sm
      horizontalItemAlignment: Grid.AlignHCenter

      Repeater {
        model: root.stats

        Row {
          id: stat
          required property var modelData
          readonly property color tint: root.usageColor(modelData.value)
          spacing: Style.spacing.sm

          Text {
            visible: !root.vertical
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: stat.modelData.icon
            color: stat.tint
            font.family: Style.font.family
            font.pixelSize: Style.bar.iconFont
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            // Padded to two characters so the box keeps its width below 100%.
            text: String(stat.modelData.value).padStart(2, " ") + "%"
            color: stat.tint
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }
      }
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: if (root.bar) root.bar.showTooltip(root, root.tooltipText)
    onExited: if (root.bar) root.bar.hideTooltip(root)
    onClicked: {
      if (!root.bar) return
      root.bar.hideTooltip(root)
      root.bar.run("omarchy-launch-or-focus-tui btop")
    }
  }
}
