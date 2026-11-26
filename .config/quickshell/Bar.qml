// Bar.qml
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Widgets

Scope {
    id: root

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            implicitHeight: Resources.barHeight
            color: "#00000000"

            Volume {}
            HyprlandWorkspaces {}
            // Media {}  // replaced by Dynamic Glacier island
            Pill {
                text: Clock.time;
                color: "white";
                position: posRight;
            }
        }
    }
}
