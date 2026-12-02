// AudioMenu.qml: popup for Audio.qml, styled like TrayMenu. Lists output and
// input devices (click one to make it the default) with a volume slider for
// the current default of each. Clicking anywhere else closes it.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

PopupWindow {
    id: popup

    required property Item anchorItem
    property var sinks: []
    property var sources: []
    property bool shown: false

    function open() {
        if (Resources.openTrayMenu && Resources.openTrayMenu !== popup)
            Resources.openTrayMenu.close();
        Resources.openTrayMenu = popup;
        shown = true;
        visible = true;
        grabDelay.restart();
    }

    function close() {
        if (!shown)
            return;
        shown = false;
        grabDelay.stop();
        grab.active = false;
        if (Resources.openTrayMenu === popup)
            Resources.openTrayMenu = null;
        closeTimer.restart();
    }

    function nodeName(node) {
        return node?.description || node?.nickname || node?.name || "Unknown";
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 10

    implicitWidth: Math.max(300, Math.min(420, column.implicitWidth + 12))
    implicitHeight: column.implicitHeight + 12
    color: "transparent"
    visible: false

    Timer {
        id: grabDelay
        interval: 60
        onTriggered: if (popup.shown) grab.active = true
    }

    Timer {
        id: closeTimer
        interval: 140
        onTriggered: popup.visible = false
    }

    HyprlandFocusGrab {
        id: grab
        windows: [popup, popup.anchorItem.QsWindow.window]
        onCleared: popup.close()
    }

    Rectangle {
        anchors.fill: parent
        radius: 20
        color: Theme.surface
        border.width: 1
        border.color: Theme.alpha(Theme.outline, 0.8)

        transformOrigin: Item.Top
        scale: popup.shown ? 1 : 0.92
        opacity: popup.shown ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
        Behavior on opacity { NumberAnimation { duration: 140 } }

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: 6
            spacing: 2

            Section {
                title: "Output"
                node: Pipewire.defaultAudioSink
                devices: popup.sinks
                symbol: muted => muted ? "volume_off" : "volume_up"
                onPicked: node => Pipewire.preferredDefaultAudioSink = node
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: 9
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    height: 1
                    color: Theme.alpha(Theme.outline, 0.9)
                }
            }

            Section {
                title: "Input"
                node: Pipewire.defaultAudioSource
                devices: popup.sources
                symbol: muted => muted ? "mic_off" : "mic"
                onPicked: node => Pipewire.preferredDefaultAudioSource = node
            }
        }
    }

    // A heading with mute button and volume slider for the default device,
    // then one row per device
    component Section: ColumnLayout {
        id: section

        property string title
        property PwNode node
        property var devices: []
        property var symbol
        signal picked(PwNode node)

        Layout.fillWidth: true
        spacing: 2

        Text {
            text: section.title
            color: Theme.fgMuted
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
            Layout.leftMargin: 14
            Layout.topMargin: 6
            Layout.bottomMargin: 2
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Layout.rightMargin: 14
            Layout.bottomMargin: 4
            spacing: 8
            visible: section.node?.audio != null

            Rectangle {
                implicitWidth: 30
                implicitHeight: 30
                radius: 15
                color: muteArea.containsMouse ? Theme.surfaceHigh : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: section.symbol(section.node?.audio?.muted ?? false)
                    iconSize: 18
                    fill: 1
                    color: section.node?.audio?.muted ? Theme.fgMuted : Theme.primary
                }

                MouseArea {
                    id: muteArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: section.node.audio.muted = !section.node.audio.muted
                }
            }

            VolumeSlider {
                audio: section.node?.audio ?? null
                Layout.fillWidth: true
            }

            Text {
                text: Math.round((section.node?.audio?.volume ?? 0) * 100) + "%"
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 32
            }
        }

        Repeater {
            model: section.devices

            DeviceRow {
                required property PwNode modelData
                label: popup.nodeName(modelData)
                current: modelData === section.node
                onActivated: section.picked(modelData)
            }
        }

        Text {
            visible: section.devices.length === 0
            text: "No devices"
            color: Theme.fgMuted
            font.family: Theme.fontFamily
            font.pixelSize: 12
            Layout.leftMargin: 14
            Layout.bottomMargin: 4
        }
    }

    component VolumeSlider: Item {
        id: slider

        property PwNodeAudio audio
        readonly property real value: audio?.volume ?? 0

        implicitHeight: 20

        function setFrom(x) {
            if (audio)
                audio.volume = Math.max(0, Math.min(1, x / width));
        }

        Rectangle {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 6
            radius: 3
            color: Theme.surfaceHigh

            Rectangle {
                width: Math.min(1, slider.value) * parent.width
                height: parent.height
                radius: parent.radius
                color: slider.audio?.muted ? Theme.fgMuted : Theme.primary
            }
        }

        Rectangle {
            x: Math.min(1, slider.value) * (slider.width - width)
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14
            radius: 7
            color: slider.audio?.muted ? Theme.fgMuted : Theme.primary
            scale: drag.pressed ? 1.2 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
        }

        MouseArea {
            id: drag
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => slider.setFrom(mouse.x)
            onPositionChanged: mouse => { if (pressed) slider.setFrom(mouse.x); }
            onWheel: wheel => {
                if (slider.audio)
                    slider.audio.volume = Math.max(0, Math.min(1, slider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)));
            }
        }
    }

    component DeviceRow: Rectangle {
        id: deviceRow

        property string label
        property bool current: false
        signal activated

        Layout.fillWidth: true
        implicitWidth: rowContent.implicitWidth + 28
        implicitHeight: 36
        radius: area.containsMouse ? 14 : 10
        color: area.containsMouse ? Theme.secondaryContainer : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        RowLayout {
            id: rowContent
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10

            MaterialSymbol {
                text: deviceRow.current ? "check" : ""
                iconSize: 18
                color: Theme.primary
                Layout.preferredWidth: 18
            }

            Text {
                text: deviceRow.label
                elide: Text.ElideRight
                color: area.containsMouse ? Theme.fgSecondaryContainer : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: deviceRow.current ? Font.DemiBold : Font.Medium
                Layout.fillWidth: true
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: deviceRow.activated()
        }
    }
}
