// FixedDigits.qml: text where every digit sits in a slot as wide as the widest
// digit, so a clock never changes width as the numbers tick.
import QtQuick

Row {
    id: root

    property string text: ""
    property color color: Theme.fg
    property int pixelSize: 13
    property int weight: Font.Normal

    FontMetrics {
        id: metrics
        font.family: Theme.fontFamily
        font.pixelSize: root.pixelSize
        font.weight: root.weight
    }

    // Widest of 0-9 in this font
    readonly property real digitWidth: {
        let w = 0;
        for (let i = 0; i <= 9; i++)
            w = Math.max(w, metrics.advanceWidth(String(i)));
        return Math.ceil(w);
    }

    Repeater {
        model: root.text.split("")

        Text {
            required property string modelData
            readonly property bool isDigit: modelData >= "0" && modelData <= "9"
            width: isDigit ? root.digitWidth : implicitWidth
            horizontalAlignment: Text.AlignHCenter
            text: modelData
            color: root.color
            font.family: Theme.fontFamily
            font.pixelSize: root.pixelSize
            font.weight: root.weight
        }
    }
}
