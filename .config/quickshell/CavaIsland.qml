// CavaIsland.qml: audio visualizer island from Cava.qml. Shows only while
// something is playing.
import QtQuick

BarIsland {
    id: root

    padding: 12
    spacing: 2
    visible: opacity > 0
    opacity: Cava.active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    Repeater {
        model: Cava.bars

        Item {
            id: bar
            required property int index
            readonly property real value: Cava.values[index] ?? 0

            implicitWidth: 3
            implicitHeight: Resources.barHeight - 12

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Math.max(3, bar.value * parent.height)
                radius: width / 2
                color: Theme.primary
                opacity: 0.55 + 0.45 * bar.value
            }
        }
    }
}
