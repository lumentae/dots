// Bar.qml: top bar that hides itself. Push the cursor against the top edge
// of a screen to reveal it; it slides away again shortly after the cursor
// leaves (but stays while a tray menu is open, and on empty workspaces).
//
//   qs ipc call bar toggle   pin / unpin the bar (also pin, unpin)
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool pinned: false

    IpcHandler {
        target: "bar"

        function toggle(): void { root.pinned = !root.pinned; }
        function pin(): void { root.pinned = true; }
        function unpin(): void { root.pinned = false; }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar

            required property var modelData
            readonly property HyprlandMonitor hyprMonitor: Hyprland.monitorFor(modelData)
            readonly property int gap: 6
            property string specialName: ""
            readonly property HyprlandWorkspace specialWorkspace: specialName === "" ? null
                : Hyprland.workspaces.values.find(w => w.name === specialName) ?? null
            readonly property bool workspaceEmpty: (hyprMonitor?.activeWorkspace?.toplevels?.values?.length ?? 0) === 0
                && (specialWorkspace?.toplevels?.values?.length ?? 0) === 0
            readonly property bool revealed: root.pinned
                || workspaceEmpty
                || hover.hovered
                || hideDelay.running
                || peek.running
                || tray.openMenus > 0
                || audio.menuOpen
                || systemMenu.menuOpen

            screen: modelData
            anchors {
                top: true
                left: true
                right: true
            }

            // Float over windows instead of reserving space for the bar
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:bar"
            WlrLayershell.layer: WlrLayer.Top

            implicitHeight: Resources.barHeight + gap * 2
            color: "transparent"

            // While hidden only a thin strip at the top edge takes input, so the
            // windows below stay clickable
            // Only the top edge strip and the visible islands take input, so the
            // gaps between islands click through to the windows underneath
            mask: Region {
                item: edgeStrip

                Region {
                    item: bar.revealed ? systemHit : null
                    radius: Resources.barHeight / 2
                }
                Region {
                    item: bar.revealed ? wsHit : null
                    radius: Resources.barHeight / 2
                }
                Region {
                    item: bar.revealed && trayIsland.visible ? trayHit : null
                    radius: Resources.barHeight / 2
                }
                Region {
                    item: bar.revealed ? audioHit : null
                    radius: Resources.barHeight / 2
                }
                Region {
                    item: bar.revealed ? clockHit : null
                    radius: Resources.barHeight / 2
                }
            }

            Connections {
                target: Hyprland
                function onRawEvent(event) {
                    if (event.name !== "activespecial")
                        return;
                    const data = event.data;
                    const comma = data.lastIndexOf(",");
                    if (data.slice(comma + 1) === bar.modelData.name)
                        bar.specialName = data.slice(0, comma);
                }
            }

            // Pick up a scratchpad that was already open when the bar started
            Connections {
                target: bar.hyprMonitor
                function onLastIpcObjectChanged() {
                    bar.specialName = bar.hyprMonitor.lastIpcObject?.specialWorkspace?.name ?? "";
                }
            }
            Component.onCompleted: Hyprland.refreshMonitors()

            // Show the bar briefly when this monitor switches workspace
            Connections {
                target: bar.hyprMonitor
                function onActiveWorkspaceChanged() { peek.restart(); }
            }

            Timer {
                id: peek
                interval: 1200
            }

            Timer {
                id: hideDelay
                interval: 450
            }

            Item {
                id: hitArea
                anchors.fill: parent

                // A press on the bar outside the tray closes an open tray menu
                // (tray icons and workspace chips handle their own clicks)
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onPressed: mouse => {
                        Resources.openTrayMenu?.close();
                        mouse.accepted = false;
                    }
                }

                HoverHandler {
                    id: hover
                    onHoveredChanged: if (!hovered) hideDelay.restart()
                }

                Item {
                    id: edgeStrip
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }
                    height: 2
                }

                // Input areas for the islands at their resting position, so the
                // mask doesn't slide with the reveal animation and miss the cursor
                IslandHit { id: systemHit; island: systemIsland; origin: content; y: bar.gap }
                IslandHit { id: wsHit; island: wsIsland; origin: content; y: bar.gap }
                IslandHit { id: trayHit; island: trayIsland; origin: content; y: bar.gap }
                IslandHit { id: audioHit; island: audioIsland; origin: content; y: bar.gap }
                IslandHit { id: clockHit; island: clockIsland; origin: content; y: bar.gap }

                Item {
                    id: content
                    anchors {
                        left: parent.left
                        right: parent.right
                        leftMargin: bar.gap
                        rightMargin: bar.gap
                    }
                    height: Resources.barHeight
                    y: bar.revealed ? bar.gap : -height - bar.gap
                    opacity: bar.revealed ? 1 : 0
                    visible: opacity > 0

                    Behavior on y {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    BarIsland {
                        id: systemIsland
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        padding: 4
                        SystemMenu { id: systemMenu }
                    }

                    HyprlandWorkspaces {
                        id: wsIsland
                        anchors.left: systemIsland.right
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    CavaIsland {
                        anchors.left: wsIsland.right
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Media {}  // replaced by Dynamic Glacier island

                    RowLayout {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        BarIsland {
                            id: trayIsland
                            visible: tray.hasItems
                            padding: 4
                            Tray { id: tray }
                        }

                        BarIsland {
                            id: audioIsland
                            padding: 4
                            Audio { id: audio }
                        }

                        BarIsland {
                            id: clockIsland
                            padding: 14
                            spacing: 10

                            Text {
                                text: Qt.formatDateTime(Clock.now, "ddd d MMM")
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            Rectangle {
                                implicitWidth: 4
                                implicitHeight: 4
                                radius: 2
                                color: Theme.primary
                            }

                            Row {
                                spacing: 1

                                FixedDigits {
                                    id: hm
                                    text: Qt.formatDateTime(Clock.now, "HH:mm")
                                    color: Theme.fg
                                    pixelSize: 14
                                    weight: Font.Bold
                                }

                                FixedDigits {
                                    text: Qt.formatDateTime(Clock.now, ":ss")
                                    color: Theme.fgMuted
                                    pixelSize: 11
                                    weight: Font.Medium
                                    // Sit the seconds on the same baseline as HH:mm
                                    y: hm.height - height - 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
