// Notification Service for Omarchy
// Manages NotificationServer (DBus), top-screen water drop toasts, DND, sound alerts, history persistence, and IPC.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.Commons
import qs.Ui

import "components"
import "NotifyLogic.js" as NotifyLogic
import "NotifyHelper.js" as NotifyHelper

Item {
  id: service

  property var shell: null
  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/"
  readonly property string settingsPath: stateDir + "notifications.json"
  readonly property string popupStateDir: stateDir + "notifications/"
  readonly property string historyDir: popupStateDir + "history/"
  readonly property string imagesDir: popupStateDir + "images/"

  // Sound configuration
  readonly property string bundledSoundFile: home + "/.config/omarchy/plugins/omarchy-notify/sounds/notification.mp3"
  readonly property string downloadSoundFile: "/home/demonc/Downloads/ElevenLabs_Soft_chime_new_message_notification,_single_bright_tone.mp3"

  readonly property int cornerRadius: 0 // Straight corners Omarchy design
  readonly property string barPosition: shell && shell.barConfig ? String(shell.barConfig.position || "top") : "top"
  readonly property bool barVertical: barPosition === "left" || barPosition === "right"
  readonly property int defaultBarSize: barVertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
  readonly property int liveBarSize: shell && shell.bar && !shell.bar.barHidden ? Math.max(0, shell.bar.barSize) : defaultBarSize
  readonly property int barClearance: liveBarSize + Style.gapsOut
  readonly property int topClearance: barPosition === "top" ? (liveBarSize + Style.space(12)) : Style.space(12)

  // Live Notification references
  property var liveRefs: ({})

  PersistentProperties {
    id: persisted
    reloadableId: "omarchy-notifications"
    property bool doNotDisturb: false
    property bool soundEnabled: true
    onDoNotDisturbChanged: {
      if (service._hydrating) return
      service.scheduleSettingsSave()
    }
    onSoundEnabledChanged: {
      if (service._hydrating) return
      service.scheduleSettingsSave()
    }
  }

  property bool _hydrating: false
  readonly property alias doNotDisturb: persisted.doNotDisturb
  readonly property alias soundEnabled: persisted.soundEnabled

  function setDoNotDisturb(value) {
    persisted.doNotDisturb = !!value
  }

  function setSoundEnabled(value) {
    persisted.soundEnabled = !!value
  }

  // Active on-screen toasts model
  property alias popupModel: popupModel
  ListModel { id: popupModel }

  // Notification history model (viewable in Notification Center)
  property alias historyModel: historyModel
  ListModel { id: historyModel }

  readonly property int historyLimit: 30
  readonly property int lowPopupDuration: 5000
  readonly property int normalPopupDuration: 8000
  readonly property int maxPopupDuration: 30000

  function durationFor(urgency, expireTimeout) {
    if (urgency === 2) return 0 // Critical urgency never auto-expires
    if (expireTimeout > 0) return Math.min(maxPopupDuration, Math.max(1000, expireTimeout))
    return urgency === 0 ? lowPopupDuration : normalPopupDuration
  }

  function isEphemeral(notification) {
    var transient = false
    try {
      transient = !!(notification.hints && notification.hints["transient"])
    } catch (e) { transient = false }
    return transient || NotifyLogic.isEphemeralApp(String(notification.appName || ""))
  }

  function playNotificationSound() {
    if (!service.soundEnabled || service.doNotDisturb) return
    soundProc.command = [
      "bash", "-c",
      "f=\"$1\"; if [[ ! -f $f ]]; then f=\"$2\"; fi; if [[ -f $f ]]; then pw-play \"$f\" 2>/dev/null || mpv --no-video --really-quiet \"$f\" 2>/dev/null || true; fi",
      "--", service.bundledSoundFile, service.downloadSoundFile
    ]
    soundProc.running = true
  }

  Process { id: soundProc; running: false }

  function handleNotification(notification) {
    notification.tracked = true
    var snapshot = NotifyLogic.snapshotOf(notification)
    liveRefs[snapshot.originalId] = notification

    notification.closed.connect(function() {
      if (service.liveRefs[snapshot.originalId] === notification)
        delete service.liveRefs[snapshot.originalId]
    })

    // DND check: when Do Not Disturb is active, suppress on-screen toasts and audio
    if (service.doNotDisturb && !NotifyLogic.shouldBypassDnd(notification, 2)) {
      // Quietly save to history so the user can review it later in Notification Center
      service.addEntryToHistoryModel(snapshot)
      service.writeHistoryFile(snapshot)
      service.releaseSilenced(notification, snapshot.originalId)
      return
    }

    // Play notification sound alert if enabled and not silenced
    service.playNotificationSound()

    persistPopupFile(snapshot)
    watchForUpdates(notification, snapshot)

    Qt.callLater(function() {
      removePopupsByOriginalId(snapshot.originalId, NotifyLogic.popupFileName(snapshot))
      popupModel.insert(0, snapshot)
      service.refreshPopup(notification, snapshot.originalId, snapshot.timestamp)
    })
  }

  function writeSilenced(notification, written) {
    writeHistoryFile(written, function() {
      var updated = null
      try {
        updated = NotifyLogic.replacementSnapshot(notification, written.originalId, written.timestamp)
      } catch (e) {}
      if (updated && NotifyLogic.popupRowChanged(written, updated)) {
        service.writeSilenced(notification, updated)
        return
      }
      service.releaseSilenced(notification, written.originalId)
    })
  }

  function releaseSilenced(notification, originalId) {
    if (liveRefs[originalId] === notification) delete liveRefs[originalId]
    try {
      notification.tracked = false
    } catch (e) {}
  }

  readonly property var updateSignals: [
    "appNameChanged", "appIconChanged", "summaryChanged", "bodyChanged",
    "imageChanged", "urgencyChanged", "expireTimeoutChanged"
  ]

  function watchForUpdates(notification, initialSnapshot) {
    var originalId = initialSnapshot.originalId
    var timestamp = initialSnapshot.timestamp

    function onUpdate() {
      service.refreshPopup(notification, originalId, timestamp)
    }

    for (var i = 0; i < updateSignals.length; i++) {
      var sig = notification[updateSignals[i]]
      if (sig && typeof sig.connect === "function") sig.connect(onUpdate)
    }
  }

  function refreshPopup(notification, originalId, timestamp) {
    var updated = null
    try {
      updated = NotifyLogic.replacementSnapshot(notification, originalId, timestamp)
    } catch (e) {
      return
    }

    var roles = NotifyLogic.popupRoles()
    for (var i = 0; i < popupModel.count; i++) {
      var row = popupModel.get(i)
      if (row.originalId !== originalId) continue
      if (!NotifyLogic.popupRowChanged(row, updated)) return
      for (var r = 0; r < roles.length; r++) popupModel.setProperty(i, roles[r], updated[roles[r]])
      var fileName = NotifyLogic.popupFileName(row)
      persistPopupFile(updated, fileName)
      return
    }
  }

  property var restoredPopups: ({})

  function isRestoredRow(row) {
    return !!row && !!restoredPopups[NotifyLogic.popupFileName(row)]
  }

  function removePopupsByOriginalId(originalId, keepFileName) {
    for (var i = popupModel.count - 1; i >= 0; i--) {
      var row = popupModel.get(i)
      if (row.originalId !== originalId) continue
      if (isRestoredRow(row)) continue
      if (NotifyLogic.popupFileName(row) !== keepFileName) deletePopupFileFor(row)
      popupModel.remove(i)
    }
  }

  // Dismiss on-screen toast and archive to history
  function dismissPopup(index) {
    if (index < 0 || index >= popupModel.count) return
    var entry = popupModel.get(index)
    if (!entry) return

    archivePopupFile(entry)
    delete liveRefs[entry.originalId]

    var restored = isRestoredRow(entry)
    if (restored) delete restoredPopups[NotifyLogic.popupFileName(entry)]

    popupModel.remove(index)

    // Add to history model if not already present
    addEntryToHistoryModel(entry)
  }

  function expirePopup(index) {
    dismissPopup(index)
  }

  function clearPopups() {
    while (popupModel.count > 0) dismissPopup(0)
  }

  // Click toast: trigger default action or open corresponding app
  function invokePopupDefault(index) {
    if (index < 0 || index >= popupModel.count) return
    var entry = popupModel.get(index)
    if (!entry) return

    openNotificationApp(entry)
    dismissPopup(index)
  }

  // Open / Focus app associated with notification
  function openNotificationApp(entry) {
    if (!entry) return

    // 1. ExecArgv if specified
    var argv = NotifyLogic.parseExecArgv(entry.execArgv)
    if (argv && argv.length > 0) {
      Util.execArgv(argv)
      return
    }

    // 2. Default libnotify action
    var ref = !isRestoredRow(entry) ? liveRefs[entry.originalId] : null
    var invoked = false
    try {
      if (ref && ref.actions) {
        for (var i = 0; i < ref.actions.length; i++) {
          var action = ref.actions[i]
          if (action && action.identifier === "default") {
            action.invoke()
            invoked = true
            break
          }
        }
      }
    } catch (e) {
      invoked = false
    }

    // 3. Fallback: focus window or launch desktop application
    if (!invoked) {
      focusOrLaunchApp(entry.app)
    }
  }

  function focusOrLaunchApp(appName) {
    var name = String(appName || "").trim()
    if (!name || name === "notify-send" || name === "omarchy-action") return

    // Use omarchy-hyprland-focus-app, or fallback to gtk-launch
    launchAppProc.command = [
      "bash", "-c",
      "if ! \"" + omarchyPath + "/bin/omarchy-hyprland-focus-app\" \"$1\" 2>/dev/null; then\n" +
      "  gtk-launch \"$1\" 2>/dev/null || gtk-launch \"${1,,}\" 2>/dev/null || true\n" +
      "fi",
      "--", name
    ]
    launchAppProc.running = true
  }

  Process { id: launchAppProc; running: false }

  // ---------------------------------------------------- History Management

  function addEntryToHistoryModel(entry) {
    if (!entry) return
    var item = NotifyLogic.historyEntry(entry, 1)
    item.fileName = NotifyLogic.popupFileName(entry)

    // Insert at beginning if not already in historyModel
    for (var i = 0; i < historyModel.count; i++) {
      var h = historyModel.get(i)
      if (h.fileName === item.fileName) return
    }
    historyModel.insert(0, item)
    if (historyModel.count > historyLimit) {
      historyModel.remove(historyModel.count - 1)
    }
  }

  function removeHistoryItem(index) {
    if (index < 0 || index >= historyModel.count) return
    var item = historyModel.get(index)
    if (!item) return
    var fileName = item.fileName || NotifyLogic.popupFileName(item)
    historyModel.remove(index)

    // Delete file on disk
    deleteHistoryFileProc.command = ["rm", "-f", historyDir + fileName]
    deleteHistoryFileProc.running = true
  }

  Process { id: deleteHistoryFileProc; running: false }

  function invokeHistoryItem(index) {
    if (index < 0 || index >= historyModel.count) return
    var item = historyModel.get(index)
    if (!item) return
    openNotificationApp(item)
  }

  function clearAll() {
    clearPopups()
    historyModel.clear()
    clearAllFilesProc.command = [
      "bash", "-c",
      "rm -f \"$1\"/*.json \"$2\"/*.json 2>/dev/null || true",
      "--", popupStateDir, historyDir
    ]
    clearAllFilesProc.running = true
  }

  Process { id: clearAllFilesProc; running: false }

  // Reload history from disk
  function loadHistory() {
    if (readHistoryProc.running) return
    readHistoryProc.command = ["bash", "-c", "awk 1 \"$1\"/*.json 2>/dev/null || true", "--", historyDir]
    readHistoryProc.running = true
  }

  Process {
    id: readHistoryProc
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: function() {
        populateHistoryModel(text)
      }
    }
  }

  function populateHistoryModel(raw) {
    var rows = NotifyLogic.historyRows(raw, [], 1, historyLimit)
    historyModel.clear()
    for (var i = 0; i < rows.length; i++) {
      var row = rows[i]
      row.fileName = NotifyLogic.popupFileName(row)
      historyModel.append(row)
    }
  }

  // ---------------------------------------------------- Persistence Queue

  property var popupFileQueue: []
  property bool popupFileJobRunning: false

  function enqueuePopupFileJob(command) {
    popupFileQueue.push(command)
    runNextPopupFileJob()
  }

  function runNextPopupFileJob() {
    if (popupFileJobRunning || popupFileQueue.length === 0) return
    var job = popupFileQueue.shift()
    popupFileJobRunning = true
    popupFileJobProc.command = job
    popupFileJobProc.running = true
  }

  Process {
    id: popupFileJobProc
    running: false
    onExited: {
      service.popupFileJobRunning = false
      service.runNextPopupFileJob()
    }
  }

  function persistPopupFile(entry, explicitFileName) {
    var fileName = explicitFileName || NotifyLogic.popupFileName(entry)
    var prepared = NotifyLogic.persistablePopup(entry, imagesDir)
    var payload = NotifyLogic.serializePopup(prepared.entry, 1)

    var copyCommands = ""
    for (var i = 0; i < prepared.copies.length; i++) {
      var copy = prepared.copies[i]
      copyCommands += "cp -f -- \"" + copy.from + "\" \"" + copy.to + ".tmp\" 2>/dev/null && mv -f -- \"" + copy.to + ".tmp\" \"" + copy.to + "\" 2>/dev/null || true\n"
    }

    enqueuePopupFileJob(["bash", "-c",
      copyCommands +
      "tmp=\"$1/$2.tmp\"\n" +
      "printf '%s\\n' \"$3\" > \"$tmp\"\n" +
      "mv -f -- \"$tmp\" \"$1/$2\"",
      "--", popupStateDir, fileName, payload])
  }

  function deletePopupFileFor(entry) {
    if (!entry) return
    var fileName = NotifyLogic.popupFileName(entry)
    enqueuePopupFileJob(["rm", "-f", popupStateDir + fileName])
  }

  function archivePopupFile(entry) {
    if (!entry) return
    var fileName = NotifyLogic.popupFileName(entry)
    enqueuePopupFileJob(["bash", "-c",
      "src=\"$1/$3\"; dst=\"$2/$3\"\n" +
      "if [[ -e $src ]]; then mv -f -- \"$src\" \"$dst\"; fi\n" +
      "ls -1t \"$2\"/*.json 2>/dev/null | tail -n +$(( $4 + 1 )) | xargs -r rm -f --",
      "--", popupStateDir, historyDir, fileName, String(historyLimit)])
  }

  function writeHistoryFile(entry, onComplete) {
    var fileName = NotifyLogic.popupFileName(entry)
    var prepared = NotifyLogic.persistablePopup(entry, imagesDir)
    var payload = NotifyLogic.serializePopup(prepared.entry, 1)

    enqueuePopupFileJob(["bash", "-c",
      "tmp=\"$1/$2.tmp\"\n" +
      "printf '%s\\n' \"$3\" > \"$tmp\"\n" +
      "mv -f -- \"$tmp\" \"$1/$2\"\n" +
      "ls -1t \"$1\"/*.json 2>/dev/null | tail -n +$(( $4 + 1 )) | xargs -r rm -f --",
      "--", historyDir, fileName, payload, String(historyLimit)])
  }

  function scheduleSettingsSave() {
    saveSettingsTimer.restart()
  }

  Timer {
    id: saveSettingsTimer
    interval: 300
    repeat: false
    onTriggered: {
      saveSettingsProc.command = [
        "bash", "-c",
        "tmp=\"$1.tmp\"\n" +
        "printf '{\"dnd\":%s,\"sound\":%s}\\n' \"$2\" \"$3\" > \"$tmp\"\n" +
        "mv -f -- \"$tmp\" \"$1\"",
        "--", service.settingsPath,
        service.doNotDisturb ? "true" : "false",
        service.soundEnabled ? "true" : "false"
      ]
      saveSettingsProc.running = true
    }
  }

  Process { id: saveSettingsProc; running: false }

  Process {
    id: initDirsProc
    command: ["mkdir", "-p", service.stateDir, service.popupStateDir, service.historyDir, service.imagesDir]
    running: true
    onExited: {
      service.loadSettings()
      service.loadHistory()
      service.restorePopups()
    }
  }

  function loadSettings() {
    readSettingsProc.command = ["cat", service.settingsPath]
    readSettingsProc.running = true
  }

  Process {
    id: readSettingsProc
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: function() {
        try {
          var parsed = JSON.parse(text)
          if (parsed && typeof parsed === "object") {
            service._hydrating = true
            if (typeof parsed.dnd === "boolean") service.setDoNotDisturb(parsed.dnd)
            if (typeof parsed.sound === "boolean") service.setSoundEnabled(parsed.sound)
            service._hydrating = false
          }
        } catch (e) {}
      }
    }
  }

  function restorePopups() {
    restorePopupsProc.command = ["bash", "-c", "awk 1 \"$1\"/*.json 2>/dev/null || true", "--", popupStateDir]
    restorePopupsProc.running = true
  }

  Process {
    id: restorePopupsProc
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: function() {
        var entries = NotifyLogic.parsePopupFiles(text, 1)
        var now = Date.now()
        for (var i = 0; i < entries.length; i++) {
          var entry = entries[i]
          var duration = service.durationFor(entry.urgency, entry.expireTimeout)
          if (NotifyLogic.popupExpired(entry, duration, now)) {
            service.archivePopupFile(entry)
            continue
          }
          service.restoredPopups[NotifyLogic.popupFileName(entry)] = true
          popupModel.append(entry)
        }
      }
    }
  }

  Component.onCompleted: {
    if (service.shell && service.shell._services) {
      service.shell._services["omarchy-notify"] = service
      service.shell._services["omarchy.notifications"] = service
    }
  }

  // ---------------------------------------------------- DBus NotificationServer

  NotificationServer {
    id: server
    keepOnReload: false
    imageSupported: true
    actionsSupported: true
    bodyMarkupSupported: true
    bodyHyperlinksSupported: true
    persistenceSupported: true

    onNotification: function(notification) {
      service.handleNotification(notification)
    }
  }

  // ---------------------------------------------------- IPC Handlers

  IpcHandler {
    target: "notifications"

    function showHistory(): string {
      service.loadHistory()
      return "ok"
    }

    function clear(): string {
      service.clearAll()
      return "ok"
    }

    function dismissAll(): string {
      service.clearPopups()
      return "ok"
    }

    function dismissOne(): string {
      if (popupModel.count === 0) return "none"
      service.dismissPopup(0)
      return "ok"
    }

    function invokeLast(): string {
      if (popupModel.count === 0) return "none"
      service.invokePopupDefault(0)
      return "ok"
    }

    function dismiss(summary: string): string {
      var needle = String(summary || "")
      if (!needle) return "none"
      var hit = false
      for (var i = popupModel.count - 1; i >= 0; i--) {
        var row = popupModel.get(i)
        if (row && String(row.summary || "").indexOf(needle) !== -1) {
          service.dismissPopup(i)
          hit = true
        }
      }
      return hit ? "ok" : "none"
    }

    function setDnd(enable: string): string {
      service.setDoNotDisturb(enable === "true" || enable === "1")
      return "ok"
    }

    function toggleDnd(): string {
      service.setDoNotDisturb(!service.doNotDisturb)
      return service.doNotDisturb ? "enabled" : "disabled"
    }
  }

  IpcHandler {
    target: "omarchy-notify"

    function ping(): string {
      return "pong"
    }

    function clearAll(): string {
      service.clearAll()
      return "ok"
    }

    function toggleDnd(): string {
      service.setDoNotDisturb(!service.doNotDisturb)
      return service.doNotDisturb ? "enabled" : "disabled"
    }

    function setSound(enable: string): string {
      service.setSoundEnabled(enable === "true" || enable === "1")
      return service.soundEnabled ? "enabled" : "disabled"
    }

    function toggleSound(): string {
      service.setSoundEnabled(!service.soundEnabled)
      return service.soundEnabled ? "enabled" : "disabled"
    }

    function isSoundEnabled(): string {
      return service.soundEnabled ? "true" : "false"
    }

    function count(): string {
      return String(service.popupModel.count + service.historyModel.count)
    }
  }

  // ---------------------------------------------------- Top Water-Drop Toast Overlay

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: popupWindow
      required property var modelData
      screen: modelData
      visible: popupModel.count > 0

      WlrLayershell.namespace: "omarchy-notifications"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      anchors { top: true; bottom: true; left: true; right: true }

      // Keep surface click-through everywhere except over the drop area (starts at top of screen)
      mask: Region { item: dropArea }

      Item {
        id: dropArea
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Style.space(480)
        height: Math.max(Style.space(160), toastColumn.y + toastColumn.implicitHeight + Style.space(30))
        clip: false

        ColumnLayout {
          id: toastColumn
          anchors.top: parent.top
          anchors.topMargin: service.topClearance
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(10)
          clip: false

          Repeater {
            model: popupModel

            delegate: Item {
              id: cardSlot
              required property int index
              required property string app
              required property string appIcon
              required property string summary
              required property string body
              required property string image
              required property string glyph
              required property int urgency
              required property double expireTimeout
              required property double timestamp

              Layout.preferredWidth: dropCard.implicitWidth
              Layout.alignment: Qt.AlignHCenter
              implicitHeight: dropCard.implicitHeight

              readonly property real lifetime: service.durationFor(cardSlot.urgency, cardSlot.expireTimeout)
              property real remainingLifetime: 1.0
              readonly property bool ticking: cardSlot.lifetime > 0 && !dropCard.hovered

              onSummaryChanged: cardSlot.remainingLifetime = 1.0
              onBodyChanged: cardSlot.remainingLifetime = 1.0
              onImageChanged: cardSlot.remainingLifetime = 1.0

              Timer {
                interval: 50
                repeat: true
                running: cardSlot.ticking
                onTriggered: {
                  if (cardSlot.lifetime <= 0) return
                  cardSlot.remainingLifetime -= 50.0 / cardSlot.lifetime
                  if (cardSlot.remainingLifetime <= 0) {
                    cardSlot.remainingLifetime = 0
                    dropCard.requestClose()
                  }
                }
              }

              DropNotificationCard {
                id: dropCard
                anchors.horizontalCenter: parent.horizontalCenter
                app: cardSlot.app
                appIcon: cardSlot.appIcon
                summary: cardSlot.summary
                body: cardSlot.body
                image: cardSlot.image
                glyph: cardSlot.glyph
                urgency: cardSlot.urgency
                timestamp: cardSlot.timestamp
                lifetime: cardSlot.lifetime
                remainingFraction: cardSlot.remainingLifetime
                cornerRadius: service.cornerRadius
                fontFamily: service.shell && service.shell.bar ? service.shell.bar.fontFamily : ""

                onCloseRequested: service.dismissPopup(cardSlot.index)
                onCardClicked: service.invokePopupDefault(cardSlot.index)
              }
            }
          }
        }
      }
    }
  }
}
