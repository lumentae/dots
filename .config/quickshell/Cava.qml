// Cava.qml: one shared cava process for every bar. Runs cava with cava.conf
// (raw output) and exposes the latest frame as `values`, each 0-1.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int bars: 16
    property var values: new Array(bars).fill(0)
    // True while there's sound, and for a moment after it stops so the bar
    // doesn't flicker between songs
    readonly property bool active: playing || quietDelay.running
    property bool playing: false

    Process {
        id: cava
        running: true
        command: ["cava", "-p", Quickshell.shellDir + "/cava.conf"]

        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                const next = new Array(root.bars);
                let any = false;
                for (let i = 0; i < root.bars; i++) {
                    const v = Math.min(1, (parseInt(parts[i]) || 0) / 100);
                    next[i] = v;
                    if (v > 0.02)
                        any = true;
                }
                root.values = next;
                if (any !== root.playing) {
                    root.playing = any;
                    if (!any)
                        quietDelay.restart();
                }
            }
        }

        // Start cava again if it exits (PipeWire restarted) or couldn't start
        // (not installed yet)
        onRunningChanged: if (!running) restart.start()
    }

    Timer {
        id: restart
        interval: 2000
        onTriggered: cava.running = true
    }

    Timer {
        id: quietDelay
        interval: 2500
    }
}
