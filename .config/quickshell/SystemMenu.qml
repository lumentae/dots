// SystemMenu.qml: NixOS logo at the left of the bar that opens a menu like the
// Apple menu on macOS: about, force quit, sleep, restart, shut down, lock and
// log out. Restart, shut down and log out ask for a second click.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

Item {
    id: root

    readonly property bool menuOpen: popup.visible
    // The row waiting for its confirming second click
    property string armed: ""

    function arm(label) {
        armed = label;
        disarm.restart();
    }

    implicitWidth: Resources.barHeight - 8
    implicitHeight: Resources.barHeight - 8

    // Focus this bar's monitor first, so windows the command opens (About This
    // PC) appear on the screen whose menu was clicked
    function run(command) {
        popup.close();
        const monitor = root.QsWindow.window?.screen?.name ?? "";
        const focus = monitor ? `hyprctl dispatch 'hl.dsp.focus({ monitor = "${monitor}" })' >/dev/null; ` : "";
        Quickshell.execDetached(["sh", "-c", focus + command]);
    }

    Rectangle {
        anchors.fill: parent
        radius: mouse.containsMouse || popup.visible ? height / 2 : 8
        color: popup.visible ? Theme.secondaryContainer
             : mouse.containsMouse ? Theme.surfaceHigh
             : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }

    // The white snowflake, tinted to the bar's text colour
    IconImage {
        id: logo
        anchors.centerIn: parent
        implicitSize: 16
        source: Quickshell.iconPath("nix-snowflake-white")
        visible: false
    }

    MultiEffect {
        anchors.fill: logo
        source: logo
        colorization: 1
        colorizationColor: popup.visible ? Theme.fgSecondaryContainer : Theme.fg
        scale: mouse.pressed ? 0.85 : 1
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.visible && popup.shown ? popup.close() : popup.open()
    }

    PopupWindow {
        id: popup

        property bool shown: false

        function open() {
            if (Resources.openTrayMenu && Resources.openTrayMenu !== popup)
                Resources.openTrayMenu.close();
            Resources.openTrayMenu = popup;
            root.armed = "";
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

        anchor.item: root
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        anchor.margins.top: 10

        implicitWidth: Math.max(240, column.implicitWidth + 12)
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

        // A confirm click must come soon after the first
        Timer {
            id: disarm
            interval: 3000
            onTriggered: root.armed = ""
        }

        HyprlandFocusGrab {
            id: grab
            windows: [popup, root.QsWindow.window]
            onCleared: popup.close()
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: Theme.surface
            border.width: 1
            border.color: Theme.alpha(Theme.outline, 0.8)

            transformOrigin: Item.TopLeft
            scale: popup.shown ? 1 : 0.92
            opacity: popup.shown ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
            Behavior on opacity { NumberAnimation { duration: 140 } }

            ColumnLayout {
                id: column
                anchors.fill: parent
                anchors.margins: 6
                spacing: 2

                SysRow { symbol: "info"; label: "About This PC"; onActivated: root.run("kitty --class about-this-pc --title \"About This PC\" sh -c \"fastfetch; read -rsn1\"") }
                Separator {}
                SysRow { symbol: "dangerous"; label: "Force Quit…"; hint: "click a window"; onActivated: root.run("hyprctl kill") }
                Separator {}
                SysRow { symbol: "bedtime"; label: "Sleep"; onActivated: root.run("systemctl suspend") }
                SysRow { id: restart; symbol: "restart_alt"; label: "Restart…"; confirm: true; onActivated: root.run("systemctl reboot") }
                SysRow { symbol: "power_settings_new"; label: "Shut Down…"; confirm: true; onActivated: root.run("systemctl poweroff") }
                Separator {}
                SysRow { symbol: "lock"; label: "Lock Screen"; hint: "Super L"; onActivated: root.run("hyprlock") }
                SysRow {
                    symbol: "logout"
                    label: "Log Out " + (Quickshell.env("USER") ?? "") + "…"
                    hint: "Super M"
                    confirm: true
                    onActivated: root.run("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'")
                }
            }
        }
    }

    component Separator: Item {
        Layout.fillWidth: true
        implicitHeight: 9
        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 24
            height: 1
            color: Theme.alpha(Theme.outline, 0.9)
        }
    }

    component SysRow: Rectangle {
        id: row

        property string symbol
        property string label
        property string hint: ""
        property bool confirm: false
        readonly property bool armed: root.armed === label
        signal activated

        Layout.fillWidth: true
        implicitWidth: content.implicitWidth + 28
        implicitHeight: 36
        radius: area.containsMouse || armed ? 14 : 10
        color: armed ? Theme.alpha(Theme.error, 0.18)
             : area.containsMouse ? Theme.secondaryContainer
             : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        RowLayout {
            id: content
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10

            MaterialSymbol {
                text: row.symbol
                iconSize: 18
                color: row.armed ? Theme.error : Theme.fg
                Layout.preferredWidth: 18
            }

            Text {
                text: row.armed ? "Click again to confirm" : row.label
                color: row.armed ? Theme.error
                     : area.containsMouse ? Theme.fgSecondaryContainer : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
                Layout.fillWidth: true
            }

            Text {
                visible: row.hint !== "" && !row.armed
                text: row.hint
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (row.confirm && !row.armed) {
                    root.arm(row.label);
                } else {
                    row.activated();
                }
            }
        }
    }
}
