// HyprlandWorkspaces.qml: Material Expressive workspace switcher for the
// monitor this bar is on.
//   active workspace       primary pill with its number and app icons
//   workspace with windows its app icons, on a tonal pill when hovered
//   empty workspace        small dot
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

BarIsland {
    id: root

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.QsWindow?.window?.screen)
    readonly property int activeId: monitor?.activeWorkspace?.id ?? 1
    readonly property int group: Math.ceil(activeId / 10) - 1
    readonly property int maxIcons: 3
    readonly property int chipHeight: Resources.barHeight - 8

    padding: 4
    spacing: 2

    function workspace(id) {
        return Hyprland.workspaces.values.find(w => w.id === id) ?? null;
    }

    // Unique app ids of the windows on a workspace, in order
    function appIds(ws) {
        const ids = [];
        for (const t of ws?.toplevels?.values ?? []) {
            const id = t.wayland?.appId || t.lastIpcObject?.class || "";
            if (id !== "" && !ids.includes(id))
                ids.push(id);
        }
        return ids;
    }

    // Exact desktop entry first (heuristicLookup skips NoDisplay entries such
    // as org.kde.ksecretd), then the fuzzy match, then names from the app id
    function iconNameFor(appId) {
        const candidates = [
            DesktopEntries.byId(appId)?.icon,
            DesktopEntries.heuristicLookup(appId)?.icon,
            appId,
            appId.toLowerCase(),
            appId.split(".").pop().toLowerCase(),
        ];
        for (const name of candidates) {
            if (name && (name.startsWith("/") || Quickshell.hasThemeIcon(name)))
                return name;
        }
        return "";
    }

    function iconFor(appId) {
        return Quickshell.iconPath(iconNameFor(appId) || "application-x-executable");
    }

    // Turn an app color into a light pill tone that reads on the dark bar
    function pillColor(c) {
        const grey = c.hslSaturation < 0.12;
        return Qt.hsla(Math.max(c.hslHue, 0), grey ? 0.06 : Math.min(Math.max(c.hslSaturation, 0.4), 0.75), 0.76, 1);
    }

    // Dark text in the same hue for on top of pillColor()
    function pillTextColor(c) {
        return Qt.hsla(Math.max(c.hslHue, 0), Math.min(c.hslSaturation, 0.5), 0.14, 1);
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y < 0)
                Hyprland.dispatch(`hl.dsp.focus({ workspace = "r+1" })`);
            else if (event.angleDelta.y > 0)
                Hyprland.dispatch(`hl.dsp.focus({ workspace = "r-1" })`);
        }
    }

    Repeater {
        model: 10

        Item {
            id: cell
            required property int index
            readonly property int wsId: index + 1 + 10 * root.group
            readonly property var ws: root.workspace(wsId)
            readonly property var apps: root.appIds(ws)
            readonly property bool active: root.activeId === wsId
            readonly property bool occupied: apps.length > 0
            readonly property bool urgent: ws?.urgent ?? false
            readonly property bool hovered: hover.hovered
            readonly property bool expanded: active || occupied
            readonly property int extra: apps.length - Math.min(apps.length, root.maxIcons)

            // Blend of the accent colors of every app on this workspace
            readonly property var appColor: {
                IconColors.version;
                DesktopEntries.applications.values;
                return IconColors.blend(apps.map(a => IconColors.accentOf(root.iconNameFor(a))));
            }
            readonly property color activeColor: appColor !== undefined ? root.pillColor(appColor) : Theme.primary
            readonly property color activeTextColor: appColor !== undefined ? root.pillTextColor(appColor) : Theme.fgPrimary

            implicitHeight: root.chipHeight
            implicitWidth: expanded
                ? Math.max(root.chipHeight, chipContent.implicitWidth + (active ? 20 : 12))
                : root.chipHeight - 6

            Behavior on implicitWidth {
                SpringAnimation { spring: 4.5; damping: 0.38; epsilon: 0.25 }
            }

            Rectangle {
                id: chip
                anchors.centerIn: parent
                width: cell.expanded ? parent.width : (cell.hovered ? 10 : 6)
                height: cell.expanded ? root.chipHeight : width
                radius: height / 2
                color: cell.urgent ? Theme.error
                     : cell.active ? cell.activeColor
                     : cell.expanded ? (cell.hovered ? Theme.surfaceHigh : "transparent")
                     : Theme.alpha(Theme.fgMuted, cell.hovered ? 0.8 : 0.4)

                Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                RowLayout {
                    id: chipContent
                    anchors.centerIn: parent
                    spacing: 5
                    visible: cell.expanded

                    Text {
                        visible: cell.active
                        text: cell.wsId
                        color: cell.activeTextColor
                        Behavior on color { ColorAnimation { duration: 200 } }
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Repeater {
                        model: cell.apps.slice(0, root.maxIcons)

                        IconImage {
                            required property string modelData
                            implicitSize: 16
                            // Desktop entries load after startup; touching the list
                            // makes this re-resolve once they're in (or change)
                            source: {
                                DesktopEntries.applications.values;
                                return root.iconFor(modelData);
                            }
                            opacity: cell.active || cell.hovered ? 1 : 0.75
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                        }
                    }

                    Text {
                        visible: cell.extra > 0
                        text: "+" + cell.extra
                        color: cell.active ? cell.activeTextColor : Theme.fgMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }

            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: {
                    Resources.openTrayMenu?.close();
                    Hyprland.dispatch(`hl.dsp.focus({ workspace = ${cell.wsId} })`);
                }
            }
        }
    }
}
