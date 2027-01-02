pragma Singleton
import QtQuick
import Quickshell

// Black, white, one grey, one font.
//   white      what you came to read
//   grey       off: paused music, muted volume, workspaces you're not on
//              (and, in pickers and popups, folders and app names)
//   inverted   look here
Singleton {
    readonly property color bg: "#000000"
    readonly property color fg: "#ffffff"
    readonly property color dim: "#8a8a8a"
    readonly property string family: "JetBrainsMono Nerd Font"
    readonly property int size: 11                // everything scales off this
    readonly property int barHeight: size + 10
}
