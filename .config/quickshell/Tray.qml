// Tray.qml: system tray (StatusNotifierItem).
// Left click activates the app (or opens its menu if it only has a menu),
// right click opens the menu, middle click is the secondary action.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

RowLayout {
    id: root

    // Number of tray menus open right now, so the bar stays shown while one is
    property int openMenus: 0
    readonly property bool hasItems: SystemTray.items.values.length > 0

    spacing: 2
    visible: hasItems

    Repeater {
        model: SystemTray.items

        Item {
            id: entry
            required property SystemTrayItem modelData

            implicitWidth: Resources.barHeight - 8
            implicitHeight: Resources.barHeight - 8

            Rectangle {
                anchors.fill: parent
                radius: mouse.containsMouse || menu.visible ? height / 2 : 8
                color: menu.visible ? Theme.secondaryContainer
                     : mouse.containsMouse ? Theme.surfaceHigh
                     : "transparent"
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: entry.modelData.icon
                asynchronous: true
                scale: mouse.pressed ? 0.85 : 1
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            }

            TrayMenu {
                id: menu
                trayItem: entry.modelData
                anchorItem: entry
                onVisibleChanged: root.openMenus = Math.max(0, root.openMenus + (visible ? 1 : -1))
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                onClicked: event => {
                    const item = entry.modelData;
                    if (event.button === Qt.MiddleButton) {
                        item.secondaryActivate();
                    } else if (event.button === Qt.RightButton || item.onlyMenu) {
                        if (menu.visible)
                            menu.close();
                        else if (item.hasMenu)
                            menu.open();
                    } else {
                        item.activate();
                    }
                }

                onWheel: wheel => entry.modelData.scroll(wheel.angleDelta.y, false)
            }
        }
    }
}
