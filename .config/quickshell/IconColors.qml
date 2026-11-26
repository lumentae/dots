// IconColors.qml: accent color of an app icon, and the blend of several.
//
// ColorQuantizer can only read real files (not image://icon/ URLs), so each
// icon name is first resolved to a file by a small lookup script, then sampled.
// Results are cached by icon name; accentOf() returns undefined until ready
// and the `version` property bumps whenever a new color arrives.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // icon name -> accent color
    property var accents: ({})
    // Icon names that have been asked for (drives the Instantiator below)
    property var requested: []
    property int version: 0

    function accentOf(iconName) {
        if (!iconName)
            return undefined;
        if (!requested.includes(iconName))
            Qt.callLater(() => {
                if (!root.requested.includes(iconName))
                    root.requested = root.requested.concat([iconName]);
            });
        return accents[iconName];
    }

    // Blend several accents: circular mean of hue (weighted by saturation),
    // plain mean of saturation and lightness
    function blend(colors) {
        const list = colors.filter(c => c !== undefined);
        if (list.length === 0)
            return undefined;
        let x = 0, y = 0, s = 0, l = 0, w = 0;
        for (const c of list) {
            const sat = Math.max(c.hslSaturation, 0.05);
            const h = Math.max(c.hslHue, 0) * 2 * Math.PI;
            x += Math.cos(h) * sat;
            y += Math.sin(h) * sat;
            w += sat;
            s += c.hslSaturation;
            l += c.hslLightness;
        }
        let hue = Math.atan2(y, x) / (2 * Math.PI);
        if (hue < 0)
            hue += 1;
        return Qt.hsla(hue, s / list.length, l / list.length, 1);
    }

    // Most vivid of the quantized colors: saturated, not too dark or light
    function pickAccent(colors) {
        let best = null, bestScore = -1;
        for (const c of colors) {
            const score = c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.55) * 1.4);
            if (score > bestScore) {
                best = c;
                bestScore = score;
            }
        }
        // Mostly grey icon: keep it neutral
        if (!best || best.hslSaturation < 0.12)
            return colors.length > 0 ? Qt.hsla(0, 0, 0.7, 1) : undefined;
        return best;
    }

    // Icon name -> file, preferring large raster/scalable sizes
    readonly property string lookupScript: '
        n=$1
        case $n in /*) [ -f "$n" ] && echo "$n"; exit ;; esac
        IFS=:
        for d in "$HOME/.local/share" $XDG_DATA_DIRS; do
          for t in breeze-dark breeze hicolor; do
            for s in 256x256 scalable 128x128 512x512 96x96 64x64 48x48 32x32 apps/48 apps/32 apps/64; do
              for e in png svg; do
                f="$d/icons/$t/$s/apps/$n.$e"; [ -f "$f" ] && { echo "$f"; exit; }
                f="$d/icons/$t/$s/$n.$e"; [ -f "$f" ] && { echo "$f"; exit; }
              done
            done
          done
          for e in png svg; do
            f="$d/pixmaps/$n.$e"; [ -f "$f" ] && { echo "$f"; exit; }
          done
        done'

    Instantiator {
        model: root.requested

        QtObject {
            id: job
            required property string modelData
            property string file: ""

            property Process lookup: Process {
                running: true
                command: ["sh", "-c", root.lookupScript, "sh", job.modelData]
                stdout: StdioCollector {
                    onStreamFinished: job.file = this.text.trim()
                }
            }

            property ColorQuantizer quantizer: ColorQuantizer {
                source: job.file !== "" ? "file://" + job.file : ""
                depth: 3
                rescaleSize: 64
                onColorsChanged: {
                    const accent = root.pickAccent(colors);
                    if (accent === undefined)
                        return;
                    const next = Object.assign({}, root.accents);
                    next[job.modelData] = accent;
                    root.accents = next;
                    root.version++;
                }
            }
        }
    }
}
