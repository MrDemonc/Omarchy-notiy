import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Ui
import "../NotifyLogic.js" as NotifyLogic
import "../NotifyHelper.js" as NotifyHelper

BorderSurface {
  id: root

  property string app: ""
  property string appIcon: ""
  property string summary: ""
  property string body: ""
  property string image: ""
  property string glyph: ""
  property int urgency: 1
  property double timestamp: 0
  property string fontFamily: ""
  property int cornerRadius: 0 // Straight corners Omarchy design

  signal closeRequested()
  signal cardClicked()

  readonly property bool hovered: mouseHover.hovered
  readonly property string resolvedAppIcon: NotifyHelper.resolveIcon(appIcon)
  readonly property string smallIconSource: image.length > 0 ? image : (resolvedAppIcon.length > 0 ? resolvedAppIcon : (appIcon.length > 0 ? Quickshell.iconPath(appIcon, true) : ""))
  readonly property bool hasIcon: smallIconSource.length > 0
  readonly property bool hasGlyph: glyph.length > 0
  readonly property string sanitizedBody: NotifyLogic.sanitizeBody(body, app, appIcon)
  readonly property string styledBody: sanitizedBody.replace(/\r\n|\r|\n/g, "<br/>")

  readonly property color textMain: Color.notifications.text
  readonly property color textDim: Qt.darker(textMain, 1.4)
  readonly property color cardBorderColor: urgency === 2 ? Color.urgent : Color.notifications.border
  readonly property color accentColor: urgency === 2 ? Color.urgent : (urgency === 0 ? textDim : Color.notifications.countdown)

  implicitWidth: parent ? parent.width : Style.space(350)
  implicitHeight: contentColumn.implicitHeight + borderTop + borderBottom + Style.space(12)
  radius: 0
  color: hovered ? Qt.rgba(Color.notifications.background.r, Color.notifications.background.g, Color.notifications.background.b, 0.95) : Color.notifications.background
  borderSpec: Border.surfaceSpec("notifications", "border", hovered ? Color.accent : cardBorderColor, Math.max(1, Style.space(1)))
  clip: true

  HoverHandler { id: mouseHover }

  // Click card to open application
  MouseArea {
    id: cardMouseArea
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton

    onClicked: {
      root.cardClicked()
    }
  }

  property bool copied: false

  Timer {
    id: copyResetTimer
    interval: 1400
    repeat: false
    onTriggered: root.copied = false
  }

  function copyMessage() {
    var rawBody = root.sanitizedBody || root.body || ""
    var content = rawBody.length > 0
      ? (root.summary && root.summary !== root.app ? root.summary + "\n" + rawBody : rawBody)
      : root.summary
    if (!content) return
    Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "--", content])
    root.copied = true
    copyResetTimer.restart()
  }

  ColumnLayout {
    id: contentColumn
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: Style.space(10)
    spacing: Style.space(6)

    // Top Row: App name + Relative time + "X" delete button
    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      Item {
        Layout.preferredWidth: Style.space(20)
        Layout.preferredHeight: Style.space(20)
        Layout.alignment: Qt.AlignVCenter

        Image {
          id: appImg
          anchors.fill: parent
          source: root.smallIconSource
          sourceSize.width: Style.space(20) * Screen.devicePixelRatio
          sourceSize.height: Style.space(20) * Screen.devicePixelRatio
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          smooth: true
          visible: root.hasIcon && appImg.status === Image.Ready
        }

        Text {
          anchors.centerIn: parent
          visible: !appImg.visible
          text: root.hasGlyph ? root.glyph : "󰂚"
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          color: root.accentColor
        }
      }

      Text {
        Layout.alignment: Qt.AlignVCenter
        text: NotifyHelper.cleanAppName(root.app)
        font.family: "Liberation Sans"
        font.pixelSize: Style.font.caption
        font.bold: true
        color: root.textDim
      }

      Item { Layout.fillWidth: true }

      Text {
        Layout.alignment: Qt.AlignVCenter
        text: NotifyHelper.formatRelativeTime(root.timestamp)
        color: root.textDim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }

      // Square copy message button (icon only)
      Rectangle {
        id: copyBtn
        Layout.preferredWidth: Style.space(20)
        Layout.preferredHeight: Style.space(20)
        Layout.alignment: Qt.AlignVCenter
        radius: 0
        color: copyHover.hovered ? Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.18) : (root.copied ? Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.25) : "transparent")
        border.width: copyHover.hovered || root.copied ? 1 : 0
        border.color: Color.accent
        z: 10

        HoverHandler { id: copyHover }

        Text {
          anchors.centerIn: parent
          text: root.copied ? "󰄬" : "󰆏"
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
          color: root.copied || copyHover.hovered ? Color.accent : root.textDim
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton

          onClicked: function(mouse) {
            mouse.accepted = true
            root.copyMessage()
          }
        }
      }

      // Square "X" delete button
      Rectangle {
        id: delBtn
        Layout.preferredWidth: Style.space(20)
        Layout.preferredHeight: Style.space(20)
        Layout.alignment: Qt.AlignVCenter
        radius: 0
        color: delHover.hovered ? Qt.rgba(1, 0.25, 0.25, 0.2) : "transparent"
        border.width: 1
        border.color: delHover.hovered ? Color.urgent : Color.notifications.border
        z: 10

        HoverHandler { id: delHover }

        Text {
          anchors.centerIn: parent
          text: "✕"
          font.pixelSize: Style.font.caption
          font.bold: true
          color: delHover.hovered ? Color.urgent : root.textDim
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton

          onClicked: function(mouse) {
            mouse.accepted = true
            root.closeRequested()
          }
        }
      }
    }

    // Content: Summary + Body
    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.space(2)

        Text {
          Layout.fillWidth: true
          visible: root.summary.length > 0
          text: root.summary
          font.family: "Liberation Sans"
          font.pixelSize: Style.font.title
          font.bold: true
          color: root.textMain
          wrapMode: Text.WordWrap
          elide: Text.ElideRight
          maximumLineCount: 2
        }

        Text {
          Layout.fillWidth: true
          visible: root.sanitizedBody.length > 0
          text: root.styledBody
          textFormat: Text.StyledText
          font.family: "Liberation Sans"
          font.pixelSize: Style.font.body
          color: Qt.darker(root.textMain, 1.25)
          wrapMode: Text.WordWrap
          elide: Text.ElideRight
          maximumLineCount: 3
        }
      }

      // Small thumbnail image if present (straight corners)
      Rectangle {
        Layout.preferredWidth: Style.space(42)
        Layout.preferredHeight: Style.space(42)
        Layout.alignment: Qt.AlignVCenter
        visible: root.image.length > 0 && histThumb.status === Image.Ready
        radius: 0
        clip: true
        color: "transparent"
        border.width: 1
        border.color: Color.notifications.border

        Image {
          id: histThumb
          anchors.fill: parent
          source: root.image
          sourceSize.width: Style.space(42) * Screen.devicePixelRatio
          sourceSize.height: Style.space(42) * Screen.devicePixelRatio
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          smooth: true
        }
      }
    }
  }
}
