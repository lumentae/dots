// TrayMenu.qml: themed popup menu for a tray item, replacing the plain Qt menu.
// Submenus open in place with a back row. Clicking anywhere else closes it.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

PopupWindow {
    id: popup

    required property var trayItem
    required property Item anchorItem

    // Submenus we've stepped into; the last one is shown
    property var stack: []
    property bool shown: false

    function open() {
        if (Resources.openTrayMenu && Resources.openTrayMenu !== popup)
            Resources.openTrayMenu.close();
        Resources.openTrayMenu = popup;
        stack = [];
        shown = true;
        visible = true;
        // Grab only once the popup is mapped and any previous menu's grab is
        // gone; activating in the same instant gets it cleared straight away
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

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 10

    implicitWidth: Math.max(220, column.implicitWidth + 12)
    implicitHeight: column.implicitHeight + 12
    color: "transparent"
    visible: false

    Timer {
        id: grabDelay
        interval: 60
        onTriggered: if (popup.shown) grab.active = true
    }

    // Let the closing animation finish before unmapping
    Timer {
        id: closeTimer
        interval: 140
        onTriggered: popup.visible = false
    }

    // Any click outside the menu and the bar clears the grab and closes it.
    // The bar is included so a click on another tray icon reaches it (and
    // switches menus) instead of only clearing the grab; clicks elsewhere on
    // the bar close the menu via Bar.qml.
    HyprlandFocusGrab {
        id: grab
        windows: [popup, popup.anchorItem.QsWindow.window]
        onCleared: popup.close()
    }

    QsMenuOpener {
        id: opener
        menu: popup.stack.length > 0 ? popup.stack[popup.stack.length - 1] : popup.trayItem.menu
    }

    Rectangle {
        id: surface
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

            // Back row inside a submenu
            MenuRow {
                visible: popup.stack.length > 0
                label: "Back"
                symbol: "arrow_back"
                onActivated: popup.stack = popup.stack.slice(0, -1)
            }

            Repeater {
                model: opener.children

                Loader {
                    id: loader
                    required property var modelData
                    Layout.fillWidth: true
                    sourceComponent: modelData.isSeparator ? separator : row

                    Component {
                        id: separator
                        Item {
                            implicitHeight: 9
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width - 24
                                height: 1
                                color: Theme.alpha(Theme.outline, 0.9)
                            }
                        }
                    }

                    Component {
                        id: row
                        MenuRow {
                            entry: loader.modelData
                            onActivated: {
                                if (entry.hasChildren) {
                                    popup.stack = popup.stack.concat([entry]);
                                } else {
                                    entry.triggered();
                                    popup.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component MenuRow: Rectangle {
        id: menuRow

        property var entry: null
        property string label: entry?.text ?? ""
        property string symbol: ""
        readonly property bool enabledEntry: entry?.enabled ?? true
        readonly property bool checkable: (entry?.buttonType ?? 0) !== 0
        readonly property bool checked: entry?.checkState === Qt.Checked
        signal activated

        Layout.fillWidth: true
        implicitWidth: content.implicitWidth + 28
        implicitHeight: 36
        radius: area.containsMouse ? 14 : 10
        color: area.containsMouse && enabledEntry
            ? Theme.secondaryContainer
            : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        RowLayout {
            id: content
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10
            opacity: menuRow.enabledEntry ? 1 : 0.4

            MaterialSymbol {
                visible: menuRow.symbol !== "" || menuRow.checkable
                text: menuRow.symbol !== "" ? menuRow.symbol
                    : menuRow.checked ? "check" : ""
                iconSize: 18
                color: menuRow.checkable ? Theme.primary : Theme.fg
                Layout.preferredWidth: 18
            }

            IconImage {
                visible: (menuRow.entry?.icon ?? "") !== "" && !menuRow.checkable
                source: menuRow.entry?.icon ?? ""
                implicitSize: 16
            }

            Text {
                text: menuRow.label.replace(/_(?=\w)/, "")
                color: area.containsMouse ? Theme.fgSecondaryContainer : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
                Layout.fillWidth: true
            }

            MaterialSymbol {
                visible: menuRow.entry?.hasChildren ?? false
                text: "chevron_right"
                iconSize: 18
                color: Theme.fgMuted
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: menuRow.enabledEntry
            cursorShape: Qt.PointingHandCursor
            onClicked: menuRow.activated()
        }
    }
}
