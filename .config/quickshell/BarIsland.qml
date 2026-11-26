// BarIsland.qml: rounded, translucent container for a group of bar widgets.
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    default property alias content: row.data
    property int padding: 6
    property alias spacing: row.spacing

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Resources.barHeight
    radius: height / 2
    color: Theme.alpha(Theme.surface, Theme.islandOpacity)
    border.width: 1
    border.color: Theme.alpha(Theme.outline, 0.7)

    Behavior on implicitWidth {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
    }
}
