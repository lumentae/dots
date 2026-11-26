// Colors are named fg* rather than on* because QML reads property names
// starting with "on" + capital letter as signal handlers.
// Theme.qml: bar colors from matugen (Colors.qml), with fallbacks for
// before colors.json has loaded or when it doesn't exist yet.
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    function pick(value, fallback) {
        // Only take real hex colors; anything else (still loading, missing
        // key) falls back
        return (typeof value === "string" && value.startsWith("#")) ? value : fallback;
    }

    function alpha(c, a) {
        const col = Qt.color(c);
        return Qt.rgba(col.r, col.g, col.b, a);
    }

    readonly property color surface: pick(Colors.md3.surface_container, "#1f1f24")
    readonly property color surfaceHigh: pick(Colors.md3.surface_container_highest, "#34343a")
    readonly property color fg: pick(Colors.md3.on_surface, "#e3e2e8")
    readonly property color fgMuted: pick(Colors.md3.on_surface_variant, "#c5c6d2")
    readonly property color outline: pick(Colors.md3.outline_variant, "#444650")
    readonly property color primary: pick(Colors.md3.primary, "#b4c5ff")
    readonly property color fgPrimary: pick(Colors.md3.on_primary, "#132c6a")
    readonly property color error: pick(Colors.md3.error, "#ffb4ab")
    readonly property color primaryContainer: pick(Colors.md3.primary_container, "#334478")
    readonly property color fgPrimaryContainer: pick(Colors.md3.on_primary_container, "#dbe1ff")
    readonly property color secondaryContainer: pick(Colors.md3.secondary_container, "#3e4660")
    readonly property color fgSecondaryContainer: pick(Colors.md3.on_secondary_container, "#d8dfff")
    readonly property color tertiary: pick(Colors.md3.tertiary, "#e1bbdc")

    // SF Pro Text is Apple's cut for small sizes (nix/pkgs/sf-pro); fontconfig
    // falls back to the default sans if it isn't installed yet
    readonly property string fontFamily: "SF Pro Text"
    readonly property real islandOpacity: 0.86
}
