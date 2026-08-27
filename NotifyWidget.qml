// Bar Widget and Notification Center popup for Omarchy
// Provides status bar icon with badge counter, sound toggle, and full-featured Notification Center panel.

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons

import "components"
import "NotifyHelper.js" as NotifyHelper

BarWidget {
  id: root
  moduleName: "omarchy-notify"

  readonly property color fg: root.bar ? root.bar.foreground : Color.foreground
  readonly property color bg: root.bar ? root.bar.background : Color.background
  readonly property color dim: Qt.darker(root.fg, 1.4)
  readonly property color subdim: Qt.darker(root.fg, 1.7)
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family

  // Service lookup
  readonly property var notifService: {
    if (bar && bar.shell) {
      var s = bar.shell.serviceFor("omarchy-notify")
      if (s) return s
      s = bar.shell.firstPartyServiceFor("omarchy.notifications")
      if (s) return s
    }
    return null
  }

  readonly property bool dnd: notifService ? notifService.doNotDisturb : false
  readonly property bool soundOn: notifService ? notifService.soundEnabled : true
  readonly property int activeCount: notifService && notifService.popupModel ? notifService.popupModel.count : 0
  readonly property int historyCount: notifService && notifService.historyModel ? notifService.historyModel.count : 0
  readonly property int totalCount: activeCount + historyCount

  property bool popupOpen: false

  onPopupOpenChanged: {
    if (popupOpen && notifService) {
      notifService.loadHistory()
    }
  }

  function togglePopup() {
    popupOpen = !popupOpen
  }

  function close() {
    popupOpen = false
  }

  function open() {
    popupOpen = true
  }

  function closePopup() {
    popupOpen = false
  }

  // Dimensions on the bar
  implicitWidth: barButton.implicitWidth
  implicitHeight: barButton.implicitHeight

  // ---------------------------------------------------- Bar Button
  BarIconButton {
    id: barButton
    anchors.fill: parent
    bar: root.bar
    text: root.dnd ? "󰂛" : (root.totalCount > 0 ? "󰂞" : "󰂚")
    active: root.popupOpen || root.totalCount > 0
    useActiveColor: root.totalCount > 0 && !root.dnd

    tooltipText: root.dnd
      ? "Do Not Disturb active (Silenced)"
      : (root.totalCount > 0
          ? ("Notifications (" + root.totalCount + ")")
          : "No pending notifications")

    onPressed: function(button) {
      if (button === Qt.MiddleButton) {
        if (root.notifService) {
          root.notifService.setDoNotDisturb(!root.notifService.doNotDisturb)
        }
      } else {
        root.togglePopup()
      }
    }
  }

  // Notification count badge overlay (straight corners)
  Rectangle {
    id: badge
    visible: root.totalCount > 0 && !root.dnd
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: root.vertical ? Style.space(2) : Style.space(2)
    anchors.rightMargin: root.vertical ? Style.space(2) : Style.space(2)
    width: Math.max(height, countLabel.implicitWidth + Style.space(6))
    height: Style.space(13)
    radius: 0
    color: Color.accent
    z: 20

    Text {
      id: countLabel
      anchors.centerIn: parent
      text: root.totalCount > 99 ? "99+" : String(root.totalCount)
      color: Color.background
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }
  }

  // ---------------------------------------------------- Notification Center Popup
  KeyboardPanel {
    id: panel
    anchorItem: barButton
    owner: root
    bar: root.bar
    open: root.popupOpen
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(Style.space(520))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()

      Keys.onEscapePressed: function(event) {
        root.close()
        event.accepted = true
      }

      ColumnLayout {
        id: popupContent
        anchors.fill: parent
        anchors.margins: Style.space(12)
        spacing: Style.space(10)

        // Header: Title + Badge + Sound toggle + DND toggle + Clear All
        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(6)

          // Bell Icon
          Text {
            Layout.alignment: Qt.AlignVCenter
            text: root.dnd ? "󰂛" : "󰂚"
            font.family: root.fontFamily
            font.pixelSize: Style.font.icon
            color: root.dnd ? Color.urgent : Color.accent
          }

          // Header Title
          Text {
            Layout.alignment: Qt.AlignVCenter
            text: "Notifications"
            font.family: "Liberation Sans"
            font.pixelSize: Style.font.heading
            font.bold: true
            color: Color.popups.text
          }

          // Count Chip (straight corners)
          Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: countChipText.implicitWidth + Style.space(10)
            height: Style.space(20)
            radius: 0
            color: root.totalCount > 0 ? Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.2) : Qt.rgba(Color.popups.text.r, Color.popups.text.g, Color.popups.text.b, 0.1)
            border.width: 1
            border.color: root.totalCount > 0 ? Color.accent : "transparent"

            Text {
              id: countChipText
              anchors.centerIn: parent
              text: String(root.totalCount)
              color: root.totalCount > 0 ? Color.accent : root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }

          Item { Layout.fillWidth: true }

          // Sound Toggle button
          BorderSurface {
            Layout.preferredHeight: Style.space(28)
            Layout.preferredWidth: soundRow.implicitWidth + Style.space(14)
            radius: 0
            color: soundHover.hovered ? Qt.rgba(Color.popups.text.r, Color.popups.text.g, Color.popups.text.b, 0.12) : "transparent"
            borderSpec: Border.surfaceSpec("popups", "border", root.soundOn ? Color.accent : Color.popups.border, 1)

            HoverHandler { id: soundHover }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.notifService) {
                  root.notifService.setSoundEnabled(!root.notifService.soundEnabled)
                }
              }
            }

            RowLayout {
              id: soundRow
              anchors.centerIn: parent
              spacing: Style.space(5)

              Text {
                text: root.soundOn ? "" : ""
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                color: root.soundOn ? Color.accent : root.dim
              }

              Text {
                text: root.soundOn ? "Sound" : "Muted"
                font.family: "Liberation Sans"
                font.pixelSize: Style.font.caption
                font.bold: root.soundOn
                color: root.soundOn ? Color.accent : root.dim
              }
            }
          }

          // Do Not Disturb toggle button
          BorderSurface {
            Layout.preferredHeight: Style.space(28)
            Layout.preferredWidth: dndRow.implicitWidth + Style.space(14)
            radius: 0
            color: dndHover.hovered ? Qt.rgba(Color.popups.text.r, Color.popups.text.g, Color.popups.text.b, 0.12) : "transparent"
            borderSpec: Border.surfaceSpec("popups", "border", root.dnd ? Color.urgent : Color.popups.border, 1)

            HoverHandler { id: dndHover }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.notifService) {
                  root.notifService.setDoNotDisturb(!root.notifService.doNotDisturb)
                }
              }
            }

            RowLayout {
              id: dndRow
              anchors.centerIn: parent
              spacing: Style.space(4)

              Text {
                text: "󰂛"
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                color: root.dnd ? Color.urgent : root.dim
              }

              Text {
                text: root.dnd ? "Silenced" : "DND"
                font.family: "Liberation Sans"
                font.pixelSize: Style.font.caption
                font.bold: root.dnd
                color: root.dnd ? Color.urgent : root.dim
              }
            }
          }

          // Clear All button
          BorderSurface {
            Layout.preferredHeight: Style.space(28)
            Layout.preferredWidth: clearRow.implicitWidth + Style.space(14)
            visible: root.totalCount > 0
            radius: 0
            color: clearHover.hovered ? Qt.rgba(Color.popups.text.r, Color.popups.text.g, Color.popups.text.b, 0.12) : "transparent"
            borderSpec: Border.surfaceSpec("popups", "border", Color.popups.border, 1)

            HoverHandler { id: clearHover }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.notifService) {
                  root.notifService.clearAll()
                }
              }
            }

            RowLayout {
              id: clearRow
              anchors.centerIn: parent
              spacing: Style.space(4)

              Text {
                text: "󰎟"
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                color: clearHover.hovered ? Color.urgent : root.dim
              }

              Text {
                text: "Clear"
                font.family: "Liberation Sans"
                font.pixelSize: Style.font.caption
                color: clearHover.hovered ? Color.urgent : root.dim
              }
            }
          }
        }

        PanelSeparator {
          Layout.fillWidth: true
        }

        // Notification List (or Empty State)
        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          // Scrollable Notification List
          Flickable {
            id: flickArea
            anchors.fill: parent
            visible: root.totalCount > 0
            contentWidth: width
            contentHeight: listColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
              id: listColumn
              width: flickArea.width
              spacing: Style.space(8)

              // Active Toasts Section (if any live on-screen)
              Repeater {
                model: root.notifService ? root.notifService.popupModel : null

                delegate: Item {
                  id: activeSlot
                  required property int index
                  required property string app
                  required property string appIcon
                  required property string summary
                  required property string body
                  required property string image
                  required property string glyph
                  required property int urgency
                  required property double timestamp

                  Layout.fillWidth: true
                  implicitHeight: activeCard.implicitHeight

                  HistoryNotificationCard {
                    id: activeCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    app: activeSlot.app
                    appIcon: activeSlot.appIcon
                    summary: activeSlot.summary
                    body: activeSlot.body
                    image: activeSlot.image
                    glyph: activeSlot.glyph
                    urgency: activeSlot.urgency
                    timestamp: activeSlot.timestamp
                    fontFamily: root.fontFamily

                    onCloseRequested: {
                      if (root.notifService) root.notifService.dismissPopup(activeSlot.index)
                    }
                    onCardClicked: {
                      if (root.notifService) root.notifService.invokePopupDefault(activeSlot.index)
                      root.close()
                    }
                  }
                }
              }

              // History Notifications Section
              Repeater {
                model: root.notifService ? root.notifService.historyModel : null

                delegate: Item {
                  id: histSlot
                  required property int index
                  required property string app
                  required property string appIcon
                  required property string summary
                  required property string body
                  required property string image
                  required property string glyph
                  required property int urgency
                  required property double timestamp

                  Layout.fillWidth: true
                  implicitHeight: histCard.implicitHeight

                  HistoryNotificationCard {
                    id: histCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    app: histSlot.app
                    appIcon: histSlot.appIcon
                    summary: histSlot.summary
                    body: histSlot.body
                    image: histSlot.image
                    glyph: histSlot.glyph
                    urgency: histSlot.urgency
                    timestamp: histSlot.timestamp
                    fontFamily: root.fontFamily

                    onCloseRequested: {
                      if (root.notifService) root.notifService.removeHistoryItem(histSlot.index)
                    }
                    onCardClicked: {
                      if (root.notifService) root.notifService.invokeHistoryItem(histSlot.index)
                      root.close()
                    }
                  }
                }
              }
            }
          }

          // Empty State View
          ColumnLayout {
            anchors.centerIn: parent
            visible: root.totalCount === 0
            spacing: Style.space(10)

            Item {
              Layout.preferredWidth: Style.space(64)
              Layout.preferredHeight: Style.space(64)
              Layout.alignment: Qt.AlignHCenter

              Rectangle {
                anchors.fill: parent
                radius: 0
                color: Qt.rgba(Color.popups.text.r, Color.popups.text.g, Color.popups.text.b, 0.05)

                Text {
                  anchors.centerIn: parent
                  text: root.dnd ? "󰂛" : "󰂚"
                  font.family: root.fontFamily
                  font.pixelSize: Style.space(28)
                  color: root.dnd ? Color.urgent : root.dim
                  opacity: 0.7
                }
              }
            }

            Text {
              Layout.alignment: Qt.AlignHCenter
              text: root.dnd ? "Do Not Disturb" : "No Notifications"
              font.family: "Liberation Sans"
              font.pixelSize: Style.font.title
              font.bold: true
              color: Color.popups.text
            }

            Text {
              Layout.alignment: Qt.AlignHCenter
              text: root.dnd
                ? "Incoming notifications are silenced and will not show alerts."
                : "You have no pending notifications. All caught up."
              font.family: "Liberation Sans"
              font.pixelSize: Style.font.caption
              color: root.dim
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
              Layout.maximumWidth: Style.space(260)
            }
          }
        }

        PanelSeparator {
          Layout.fillWidth: true
        }

        // Footer: Status and keyboard shortcut hint
        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Text {
            Layout.alignment: Qt.AlignVCenter
            text: root.dnd ? "󰂛 Do Not Disturb" : (root.totalCount > 0 ? (root.totalCount + " notifications") : "Inbox clean")
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            color: root.dim
          }

          Item { Layout.fillWidth: true }

          Text {
            Layout.alignment: Qt.AlignVCenter
            text: "Esc to close"
            font.family: "Liberation Sans"
            font.pixelSize: Style.font.caption
            color: Qt.darker(root.dim, 1.2)
          }
        }
      }
    }
  }
}
