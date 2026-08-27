import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Ui
import "../NotifyLogic.js" as NotifyLogic
import "../NotifyHelper.js" as NotifyHelper

Item {
  id: root

  property string app: ""
  property string appIcon: ""
  property string summary: ""
  property string body: ""
  property string image: ""
  property string glyph: ""
  property int urgency: 1
  property double timestamp: 0
  property real lifetime: 8000
  property real remainingFraction: 1.0
  property string fontFamily: ""
  property int cornerRadius: 0 // Straight corners (Omarchy geometric design)

  signal closeRequested()
  signal cardClicked()
  signal actionInvoked(string identifier)

  readonly property bool hovered: cardHover.hovered || closeHover.hovered
  readonly property string resolvedAppIcon: NotifyHelper.resolveIcon(appIcon)
  readonly property string smallIconSource: image.length > 0 ? image : (resolvedAppIcon.length > 0 ? resolvedAppIcon : (appIcon.length > 0 ? Quickshell.iconPath(appIcon, true) : ""))
  readonly property bool hasIcon: smallIconSource.length > 0
  readonly property bool hasGlyph: glyph.length > 0
  readonly property string sanitizedBody: NotifyLogic.sanitizeBody(body, app, appIcon)
  readonly property string styledBody: sanitizedBody.replace(/\r\n|\r|\n/g, "<br/>")

  readonly property color cardBg: Color.notifications.background
  readonly property color cardBorderColor: urgency === 2 ? Color.urgent : Color.notifications.border
  readonly property color textMain: Color.notifications.text
  readonly property color textDim: Qt.darker(textMain, 1.35)
  readonly property color accentColor: urgency === 2 ? Color.urgent : (urgency === 0 ? textDim : Color.notifications.countdown)

  // Card dimensions
  implicitWidth: Style.space(400)
  implicitHeight: cardContainer.implicitHeight
  clip: false

  // Droplet animation variables
  property real dropY: -100
  property real dropScaleX: 0.88
  property real dropScaleY: 1.22
  property real dropOpacity: 0.0
  property bool exiting: false

  function requestClose() {
    if (exiting) return
    exiting = true
    exitAnim.start()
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

  // Droplet entrance animation ("Efecto Gota")
  SequentialAnimation {
    id: dropAnim
    running: true

    // Phase 1: Gravity acceleration downwards with teardrop elongation
    ParallelAnimation {
      NumberAnimation {
        target: root
        property: "dropY"
        from: -100
        to: 0
        duration: 300
        easing.type: Easing.InQuad
      }
      NumberAnimation {
        target: root
        property: "dropScaleY"
        from: 1.22
        to: 1.10
        duration: 300
        easing.type: Easing.InQuad
      }
      NumberAnimation {
        target: root
        property: "dropScaleX"
        from: 0.88
        to: 0.94
        duration: 300
        easing.type: Easing.InQuad
      }
      NumberAnimation {
        target: root
        property: "dropOpacity"
        from: 0.0
        to: 1.0
        duration: 160
      }
    }

    // Phase 2: Impact / Splash (Squash)
    ParallelAnimation {
      NumberAnimation {
        target: root
        property: "dropScaleY"
        to: 0.90
        duration: 80
        easing.type: Easing.OutQuad
      }
      NumberAnimation {
        target: root
        property: "dropScaleX"
        to: 1.10
        duration: 80
        easing.type: Easing.OutQuad
      }
    }

    // Trigger splash ripple at the top
    ScriptAction {
      script: splashRippleAnim.start()
    }

    // Phase 3: Fluid rebound bounce upwards
    ParallelAnimation {
      NumberAnimation {
        target: root
        property: "dropY"
        to: -6
        duration: 110
        easing.type: Easing.OutQuad
      }
      NumberAnimation {
        target: root
        property: "dropScaleY"
        to: 1.04
        duration: 110
        easing.type: Easing.OutQuad
      }
      NumberAnimation {
        target: root
        property: "dropScaleX"
        to: 0.97
        duration: 110
        easing.type: Easing.OutQuad
      }
    }

    // Phase 4: Gentle settling
    ParallelAnimation {
      NumberAnimation {
        target: root
        property: "dropY"
        to: 0
        duration: 140
        easing.type: Easing.InOutQuad
      }
      NumberAnimation {
        target: root
        property: "dropScaleY"
        to: 1.0
        duration: 140
        easing.type: Easing.OutBack
        easing.overshoot: 1.15
      }
      NumberAnimation {
        target: root
        property: "dropScaleX"
        to: 1.0
        duration: 140
        easing.type: Easing.OutBack
        easing.overshoot: 1.15
      }
    }
  }

  // Droplet evaporation exit animation
  SequentialAnimation {
    id: exitAnim
    running: false
    ParallelAnimation {
      NumberAnimation {
        target: root
        property: "dropY"
        to: -30
        duration: 160
        easing.type: Easing.InBack
      }
      NumberAnimation {
        target: root
        property: "dropScaleX"
        to: 0.8
        duration: 160
      }
      NumberAnimation {
        target: root
        property: "dropScaleY"
        to: 0.6
        duration: 160
      }
      NumberAnimation {
        target: root
        property: "dropOpacity"
        to: 0.0
        duration: 160
      }
    }
    ScriptAction {
      script: root.closeRequested()
    }
  }

  // Visual Card Body
  Item {
    id: cardContainer
    width: root.implicitWidth
    implicitHeight: cardSurface.implicitHeight
    opacity: root.dropOpacity
    clip: false

    transform: [
      Translate { y: root.dropY },
      Scale {
        origin.x: cardContainer.width / 2
        origin.y: 0
        xScale: root.dropScaleX
        yScale: root.dropScaleY
      }
    ]

    // Splash ripple effect on impact (straight corners)
    Rectangle {
      id: splashRipple
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: -Style.space(2)
      width: Style.space(24)
      height: Style.space(8)
      radius: 0
      color: "transparent"
      border.width: Style.space(2)
      border.color: root.accentColor
      opacity: 0.0
      scale: 1.0

      ParallelAnimation {
        id: splashRippleAnim
        running: false
        NumberAnimation {
          target: splashRipple
          property: "scale"
          from: 0.8
          to: 2.2
          duration: 300
          easing.type: Easing.OutCubic
        }
        NumberAnimation {
          target: splashRipple
          property: "opacity"
          from: 0.8
          to: 0.0
          duration: 300
          easing.type: Easing.OutQuad
        }
      }
    }

    // Top bead accent (straight corners)
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: -Style.space(2)
      width: Style.space(24)
      height: Style.space(3)
      radius: 0
      color: root.accentColor
      opacity: 0.9
      z: 2
    }

    // Main Card Surface (Omarchy straight corners)
    BorderSurface {
      id: cardSurface
      anchors.left: parent.left
      anchors.right: parent.right
      implicitHeight: contentRow.implicitHeight + borderTop + borderBottom + Style.space(16)
      radius: 0
      color: root.cardBg
      borderSpec: Border.surfaceSpec("notifications", "border", root.cardBorderColor, Math.max(1, Style.space(2)))
      clip: false

      HoverHandler { id: cardHover }

      // Card click area — triggers app launch
      MouseArea {
        id: cardClickArea
        anchors.fill: parent
        z: 0
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton

        onClicked: {
          root.cardClicked()
        }
      }

      scale: cardClickArea.pressed ? 0.98 : 1.0
      Behavior on scale {
        NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
      }

      // Notification Content (Sin encabezados pequeños repetitivos)
      RowLayout {
        id: contentRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(14)
        spacing: Style.space(12)

        // App Icon or Glyph
        Item {
          Layout.preferredWidth: Style.space(32)
          Layout.preferredHeight: Style.space(32)
          Layout.alignment: Qt.AlignTop

          Rectangle {
            anchors.fill: parent
            radius: 0
            color: Qt.rgba(Color.notifications.text.r, Color.notifications.text.g, Color.notifications.text.b, 0.06)
            border.width: 1
            border.color: Qt.rgba(Color.notifications.border.r, Color.notifications.border.g, Color.notifications.border.b, 0.5)

            Image {
              id: iconImage
              anchors.centerIn: parent
              width: Style.space(24)
              height: Style.space(24)
              source: root.smallIconSource
              sourceSize.width: Style.space(24) * Screen.devicePixelRatio
              sourceSize.height: Style.space(24) * Screen.devicePixelRatio
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              smooth: true
              visible: root.hasIcon && iconImage.status === Image.Ready
            }

            Text {
              anchors.centerIn: parent
              visible: !iconImage.visible
              text: root.hasGlyph ? root.glyph : "󰂚"
              font.family: root.fontFamily
              font.pixelSize: Style.font.heading
              color: root.accentColor
            }
          }
        }

        // Text details: Headline & Description (Tamaño legible, sin encabezado redundante)
        ColumnLayout {
          Layout.fillWidth: true
          Layout.alignment: Qt.AlignTop
          spacing: Style.space(4)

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
            color: Qt.darker(root.textMain, 1.15)
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            maximumLineCount: 3
          }
        }

        // Optional Thumbnail Image (straight corners)
        Rectangle {
          Layout.preferredWidth: Style.space(48)
          Layout.preferredHeight: Style.space(48)
          Layout.alignment: Qt.AlignTop
          visible: root.image.length > 0 && thumbImage.status === Image.Ready
          radius: 0
          clip: true
          color: "transparent"
          border.width: 1
          border.color: Color.notifications.border

          Image {
            id: thumbImage
            anchors.fill: parent
            source: root.image
            sourceSize.width: Style.space(48) * Screen.devicePixelRatio
            sourceSize.height: Style.space(48) * Screen.devicePixelRatio
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
          }
        }

        // Copy Button (icon only, straight corners)
        Rectangle {
          id: copyBtn
          Layout.preferredWidth: Style.space(26)
          Layout.preferredHeight: Style.space(26)
          Layout.alignment: Qt.AlignTop
          radius: 0
          color: copyHover.hovered ? Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.2) : (root.copied ? Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.3) : "transparent")
          border.width: 1
          border.color: copyHover.hovered || root.copied ? Color.accent : Color.notifications.border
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
            id: copyMouse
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

        // Close Button "X" (straight corners)
        Rectangle {
          id: closeBtn
          Layout.preferredWidth: Style.space(26)
          Layout.preferredHeight: Style.space(26)
          Layout.alignment: Qt.AlignTop
          radius: 0
          color: closeHover.hovered ? Qt.rgba(1, 0.25, 0.25, 0.25) : (closeMouse.pressed ? Qt.rgba(1, 0.25, 0.25, 0.4) : "transparent")
          border.width: 1
          border.color: closeHover.hovered ? Color.urgent : Color.notifications.border
          z: 10

          HoverHandler { id: closeHover }

          Text {
            anchors.centerIn: parent
            text: "✕"
            font.pixelSize: Style.font.caption
            font.bold: true
            color: closeHover.hovered ? Color.urgent : root.textDim
          }

          MouseArea {
            id: closeMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton

            onClicked: function(mouse) {
              mouse.accepted = true
              root.requestClose()
            }
          }
        }
      }

      // Progress countdown line at bottom (straight corners)
      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Style.space(2)
        radius: 0
        color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.25)
        visible: root.lifetime > 0

        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: parent.width * Math.max(0, Math.min(1, root.remainingFraction))
          radius: 0
          color: root.accentColor

          Behavior on width {
            NumberAnimation { duration: 50 }
          }
        }
      }
    }
  }
}
