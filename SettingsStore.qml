import QtQuick
import Quickshell
import Quickshell.Io

// Owns ~/.config/uplink/settings.json -- probe cadence and the
// compact-row toggle. Peer to BookmarkStore.qml, same
// FileView/debounced-save/mkdirProc trio.
Item {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string configDir: root.home + "/.config/uplink"
  readonly property string settingsPath: root.configDir + "/settings.json"

  readonly property int defaultProbeIntervalSec: 60
  readonly property int defaultPopupProbeIntervalSec: 20

  property int probeIntervalSec: root.defaultProbeIntervalSec
  property int popupProbeIntervalSec: root.defaultPopupProbeIntervalSec
  property bool compactRows: false
  property var collapsedGroups: []
  property bool collapsedConfigHosts: false
  property bool notifyStatusChanges: false
  // Who gets Super combos in a FULLSCREEN RDP session: "host" (the remote
  // machine -- xfreerdp3's keyboard grab, Shift+Esc flips it live) or
  // "system" (Omarchy keeps them -- xfreerdp3 runs with -grab-keyboard).
  // A windowed session behaves the same either way. Read at launch, so it
  // applies to the next session.
  property string superKeyTarget: "host"

  property bool loaded: false

  FileView {
    id: settingsFile
    path: root.settingsPath
    watchChanges: false
    atomicWrites: true
    printErrors: false
    onLoaded: root._applyLoaded(text())
    onLoadFailed: root._applyLoaded("")
  }

  function _clampInterval(value, fallback) {
    var n = Number(value)
    if (!isFinite(n) || n < 5) return fallback
    return Math.round(Math.min(n, 3600))
  }

  function _applyLoaded(raw) {
    if (root.loaded) return
    root.loaded = true
    try {
      var doc = JSON.parse(raw || "{}")
      root.probeIntervalSec = root._clampInterval(doc.probeIntervalSec, root.defaultProbeIntervalSec)
      root.popupProbeIntervalSec = root._clampInterval(doc.popupProbeIntervalSec, root.defaultPopupProbeIntervalSec)
      root.compactRows = !!doc.compactRows
      root.collapsedGroups = Array.isArray(doc.collapsedGroups) ? doc.collapsedGroups : []
      root.collapsedConfigHosts = !!doc.collapsedConfigHosts
      root.notifyStatusChanges = !!doc.notifyStatusChanges
      root.superKeyTarget = doc.superKeyTarget === "system" ? "system" : "host"
    } catch (e) {
      root.probeIntervalSec = root.defaultProbeIntervalSec
      root.popupProbeIntervalSec = root.defaultPopupProbeIntervalSec
      root.compactRows = false
      root.collapsedGroups = []
      root.collapsedConfigHosts = false
      root.notifyStatusChanges = false
      root.superKeyTarget = "host"
    }
  }

  Timer {
    id: saveTimer
    interval: 300
    repeat: false
    onTriggered: settingsFile.setText(JSON.stringify({
      probeIntervalSec: root.probeIntervalSec,
      popupProbeIntervalSec: root.popupProbeIntervalSec,
      compactRows: root.compactRows,
      collapsedGroups: root.collapsedGroups,
      collapsedConfigHosts: root.collapsedConfigHosts,
      notifyStatusChanges: root.notifyStatusChanges,
      superKeyTarget: root.superKeyTarget
    }))
  }

  function _scheduleSave() {
    if (!root.loaded) return
    saveTimer.restart()
  }

  function setProbeIntervalSec(value) {
    root.probeIntervalSec = root._clampInterval(value, root.probeIntervalSec)
    root._scheduleSave()
  }

  function setPopupProbeIntervalSec(value) {
    root.popupProbeIntervalSec = root._clampInterval(value, root.popupProbeIntervalSec)
    root._scheduleSave()
  }

  function setCompactRows(value) {
    root.compactRows = !!value
    root._scheduleSave()
  }

  function setCollapsedGroups(list) {
    root.collapsedGroups = Array.isArray(list) ? list : []
    root._scheduleSave()
  }

  function setCollapsedConfigHosts(value) {
    root.collapsedConfigHosts = !!value
    root._scheduleSave()
  }

  function setNotifyStatusChanges(value) {
    root.notifyStatusChanges = !!value
    root._scheduleSave()
  }

  function setSuperKeyTarget(value) {
    root.superKeyTarget = value === "system" ? "system" : "host"
    root._scheduleSave()
  }

  Process {
    id: mkdirProc
    command: ["mkdir", "-p", root.configDir]
    onExited: settingsFile.reload()
  }

  Component.onCompleted: mkdirProc.running = true
}
