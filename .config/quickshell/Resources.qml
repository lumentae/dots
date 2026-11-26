pragma Singleton
import Quickshell

Singleton {
    property int barHeight: 32
    // The tray menu that is open right now (only one at a time)
    property var openTrayMenu: null
}