pragma Singleton
import QtQuick
import Quickshell

// Two colours, one font. Nothing is tinted or dimmed: if something wants your
// attention it's inverted (black on white).
Singleton {
    readonly property color bg: "#000000"
    readonly property color fg: "#ffffff"
    readonly property string family: "JetBrainsMono Nerd Font"
    readonly property int size: 11                // everything scales off this
    readonly property int barHeight: size + 10
}
