import QtQuick
import QtQuick.Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: root
    implicitWidth: 1280
    implicitHeight: 800
    title: "Quickshell Settings"
    color: "#66000000"

    Column {
        anchors.centerIn: parent
        Text {
            text: "hello world"
            color: "#fff"
        }
        Button {
            text: "Set Wallpaper"
            onClicked: wallpaper_process.running = true
        }
        Button {
            text: "Set Spotlight Wallpaper"
            onClicked: spotlight_process.running = true
        }
        Button {
            text: "Set Konachan Wallpaper"
            onClicked: konachan_process.running = true
        }
    }

    Process {
        id: wallpaper_process
        command: ["bash", "/home/lumentae/.config/quickshell/scripts/set-wallpaper.sh"]
        running: false
    }

    Process {
        id: spotlight_process
        command: ["bash", "/home/lumentae/.config/quickshell/scripts/spotlight-wallpaper.sh"]
        running: false
    }

    Process {
        id: konachan_process
        command: ["bash", "/home/lumentae/.config/quickshell/scripts/konachan-wallpaper.sh"]
        running: false
    }
}
