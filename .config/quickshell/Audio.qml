// Audio.qml: bar button for the default output and input. Click opens a menu
// to pick the output and input device and set their volume. Scroll changes
// the output volume and middle click mutes it.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

Item {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool menuOpen: menu.visible

    // Hardware and virtual devices, not app streams
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream)

    function outputSymbol(node) {
        const audio = node?.audio;
        if (!audio || audio.muted || audio.volume <= 0)
            return "volume_off";
        return audio.volume < 0.34 ? "volume_mute"
             : audio.volume < 0.67 ? "volume_down"
             : "volume_up";
    }

    implicitWidth: row.implicitWidth + 16
    implicitHeight: Resources.barHeight - 8

    // Track every device so volume, mute and names stay current
    PwObjectTracker {
        objects: root.sinks.concat(root.sources)
    }

    Rectangle {
        anchors.fill: parent
        radius: mouse.containsMouse || menu.visible ? height / 2 : 8
        color: menu.visible ? Theme.secondaryContainer
             : mouse.containsMouse ? Theme.surfaceHigh
             : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        MaterialSymbol {
            text: root.outputSymbol(root.sink)
            iconSize: 17
            fill: 1
            color: menu.visible ? Theme.fgSecondaryContainer : Theme.fg
        }

        MaterialSymbol {
            visible: root.source !== null
            text: root.source?.audio?.muted ? "mic_off" : "mic"
            iconSize: 16
            fill: 1
            color: root.source?.audio?.muted ? Theme.fgMuted
                 : menu.visible ? Theme.fgSecondaryContainer : Theme.fg
        }
    }

    AudioMenu {
        id: menu
        anchorItem: root
        sinks: root.sinks
        sources: root.sources
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onClicked: event => {
            if (event.button === Qt.MiddleButton) {
                if (root.sink?.audio)
                    root.sink.audio.muted = !root.sink.audio.muted;
            } else if (menu.visible) {
                menu.close();
            } else {
                menu.open();
            }
        }

        onWheel: wheel => {
            const audio = root.sink?.audio;
            if (!audio)
                return;
            const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            audio.volume = Math.max(0, Math.min(1, audio.volume + step));
            if (audio.muted && step > 0)
                audio.muted = false;
        }
    }
}
