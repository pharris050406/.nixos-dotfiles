import QtQuick
import Quickshell
import Quickshell.I3
import Quickshell.Io
import Quickshell.Wayland

//  1 [2]     5            1:23 / 5:18   Title - Artist     00:48 sat 2 jan  dnd 2  awake     ping  12 ms  vol  45%  cpu  3%  mem  7%  bat 83%
//  ━━━━━━━━━━━━━━━━━━━━━━━
// Black and white, with grey for whatever is off. Inverted means "look here": the focused workspace, and
// any readout that's in trouble (cpu or memory pinned, offline, low battery).
// The line along the bottom is the song; click it to seek.
//
// Everything has a fixed place: nothing shifts because something else changed.
// Nothing redraws unless what it shows has changed, and the only thing that
// ever moves is a title too long to fit.
// This is also the notification daemon (Popups.qml) and the menu behind
// $mod+d, $mod+m and $mod+z (Picker.qml, scripts/menu).
PanelWindow {
    id: bar

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: Theme.bg
    WlrLayershell.namespace: "bar"

    // ---------------- workspaces ----------------
    // Ten fixed places; the ones you aren't using are blank.
    // click: go there   wheel: next/previous   urgent: outlined
    Row {
        id: spaces
        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }

        Repeater {
            model: 10
            Rectangle {
                id: space
                required property int index
                readonly property var ws: I3.workspaces.values.find(w => w.number === index + 1)
                readonly property bool focused: ws ? ws.focused : false
                width: Theme.size + 9
                height: Theme.size + 5
                color: focused ? Theme.fg : Theme.bg
                border.width: ws && ws.urgent ? 1 : 0
                border.color: Theme.fg
                Label {
                    visible: space.ws !== undefined
                    anchors.centerIn: parent
                    text: space.index + 1
                    color: space.focused ? Theme.bg : space.ws && space.ws.urgent ? Theme.fg : Theme.dim
                    font.bold: space.focused
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: space.ws !== undefined
                    onClicked: I3.dispatch("workspace number " + (space.index + 1))
                }
            }
        }
    }
    MouseArea {
        anchors.fill: spaces
        acceptedButtons: Qt.NoButton
        onWheel: w => I3.dispatch(w.angleDelta.y > 0 ? "workspace prev_on_output" : "workspace next_on_output")
    }

    // ---------------- now playing ----------------
    // left: play/pause   right: next   middle: previous   wheel: 5 s per notch
    Item {
        id: now
        visible: Media.active
        anchors { left: spaces.right; leftMargin: 12; right: clock.left; rightMargin: 24; verticalCenter: parent.verticalCenter }
        height: Theme.size + 5

        readonly property color ink: Media.playing ? Theme.fg : Theme.dim

        // seconds -> "1:23" or "1:02:03"
        function stamp(sec) {
            var s = Math.max(0, Math.floor(sec)), h = Math.floor(s / 3600);
            var mm = String(Math.floor(s % 3600 / 60)), ss = String(s % 60).padStart(2, "0");
            return h > 0 ? h + ":" + mm.padStart(2, "0") + ":" + ss : mm + ":" + ss;
        }

        // Elapsed / total. Time, title and line all go grey while paused. Its place is
        // wide enough for 59:59 / 59:59, so titles always start at the same
        // spot; only tracks over an hour need more.
        Item {
            id: clockwork
            readonly property string total: Media.length > 0 ? now.stamp(Media.length) : ""
            readonly property string elapsed: {
                song.tick; Media.moved;
                return now.stamp(Media.estimate()).padStart(total.length);
            }
            width: cell.advanceWidth * (Media.length >= 3600 ? 17 : 13) + 14
            height: parent.height
            TextMetrics { id: cell; text: "0"; font { family: Theme.family; pixelSize: Theme.size } }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                Label { text: clockwork.elapsed; color: now.ink }
                Label { visible: clockwork.total !== ""; text: " / " + clockwork.total; color: now.ink }
            }
        }
        // A title that doesn't fit before the clock rests at its start for a few
        // seconds, scrolls round once, and rests again. Paused, it holds still
        // and ends in "…". For no scrolling at all, set `scrolls` to false.
        Item {
            id: title
            property bool scrolls: true
            readonly property int room: Math.max(0, now.width - x)
            readonly property int full: Math.ceil(text.implicitWidth)
            readonly property bool overflows: full > room
            readonly property int lap: full + strip.spacing

            anchors.left: clockwork.right
            width: Math.min(full, room)
            height: parent.height
            clip: overflows

            Row {
                id: strip
                anchors.verticalCenter: parent.verticalCenter
                spacing: 48
                Label {
                    id: text
                    width: title.overflows && !scroll.running ? title.room : title.full
                    elide: Text.ElideRight
                    text: Media.track
                    color: now.ink
                }
                // A second copy follows the first. After one lap it sits exactly
                // where the first one started, so going back to 0 can't be seen.
                Label { visible: scroll.running; text: Media.track }
            }
            SequentialAnimation {
                id: scroll
                running: title.scrolls && title.overflows && Media.playing
                loops: Animation.Infinite
                onStopped: strip.x = 0
                PauseAnimation { duration: 4000 }
                NumberAnimation { target: strip; property: "x"; from: 0; to: -title.lap; duration: title.lap * 25 }   // 40 px/s
            }
            Connections {
                target: Media
                function onTrackChanged() { if (scroll.running) scroll.restart(); }
            }
        }
        MouseArea {
            width: title.x + title.width
            height: parent.height
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: m => {
                if (m.button === Qt.LeftButton) Media.toggle();
                else if (m.button === Qt.RightButton) Media.next();
                else Media.previous();
            }
            // A notch is 120 units, but touchpads send it in pieces: add them up.
            property real turned: 0
            onWheel: w => {
                turned += w.angleDelta.y;
                var notches = Math.trunc(turned / 120);
                if (notches === 0) return;
                turned -= notches * 120;
                Media.nudge(5 * notches);
            }
        }
    }

    // ---------------- clock ----------------
    SystemClock { id: time; precision: SystemClock.Minutes }
    Row {
        id: clock
        anchors.centerIn: parent
        spacing: 8
        Label { text: Qt.formatDateTime(time.date, "HH:mm"); font.bold: true }
        Label { text: Qt.formatDateTime(time.date, "ddd d MMM").toLowerCase() }
    }

    // ---------------- do not disturb ----------------
    // Only there while it's on, with how many popups it's holding.
    // $mod+Shift+d or a click turns it off and shows them.
    Field {
        visible: popups.dnd
        anchors { left: clock.right; leftMargin: 16 }
        name: "dnd"
        value: popups.held > 0 ? popups.held : ""
        MouseArea { anchors.fill: parent; onClicked: popups.toggle() }
    }

    // ---------------- stay awake ----------------
    // $mod+i: no idle lock, screen-off or suspend until you turn it off (same
    // key, or click "awake"). Closing the lid and $mod+Escape still lock.
    // Off again after the bar restarts.
    property bool awake: false
    IdleInhibitor { window: bar; enabled: bar.awake }
    IpcHandler {
        target: "awake"
        function toggle(): void { bar.awake = !bar.awake; }
    }
    Field {
        visible: bar.awake
        anchors { left: clock.right; leftMargin: 76 }     // clear of "dnd 99"
        name: "awake"
        MouseArea { anchors.fill: parent; onClicked: bar.awake = false }
    }

    // ---------------- readouts ----------------
    Row {
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        height: Theme.size + 5
        spacing: 6

        // Hover for your address and the current speeds. It's first in the row
        // so that it unfolds into empty space and nothing else moves.
        Field {
            readonly property bool open: look.hovered && !Net.offline
            name: Net.offline ? "offline" : open ? Net.address : Net.unreachable ? "no internet" : "ping"
            value: open ? "↓ " + rate(Net.down) + "  ↑ " + rate(Net.up)
                 : hot ? "" : (Net.ping < 0 ? "--" : String(Math.round(Net.ping))).padStart(3) + " ms"
            hot: Net.offline || Net.unreachable
            HoverHandler { id: look }
            Binding { target: Net; property: "watching"; value: look.hovered }

            // bytes/s in four characters: "  0K" " 87K" "1.4M" " 32M"
            function rate(b) {
                if (b < 0) return "  --";
                var k = b / 1024, m = k / 1024;
                return (k < 999.5 ? Math.round(k) + "K" : m < 9.95 ? m.toFixed(1) + "M" : Math.round(m) + "M").padStart(4);
            }
        }

        // click: mute   wheel: 5%   Flashes when the volume keys change it.
        Field {
            name: "vol"
            value: !Audio.ready ? "  --" : Audio.muted ? "mute" : String(Audio.volume).padStart(3) + "%"
            hot: flash.running
            off: Audio.ready && Audio.muted
            Timer { id: flash; interval: 900 }
            Connections {
                target: Audio
                function onExternalChange() { flash.restart(); }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: Audio.toggleMute()
                onWheel: w => Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5))
            }
        }

        Field { name: "cpu"; value: String(Sys.cpu).padStart(3) + "%"; hot: Sys.cpuHot }
        Field { name: "mem"; value: String(Sys.mem).padStart(3) + "%"; hot: Sys.memHot }

        // laptops only; + is charging; hover for the time left
        Field {
            visible: Sys.hasBattery
            name: "bat"
            value: (left.hovered && Sys.timeLeft !== "" ? Sys.timeLeft : (Sys.charging ? "+" : "") + Sys.battery + "%").padStart(5)
            hot: Sys.batteryLow
            HoverHandler { id: left }
        }
    }

    // ---------------- the song, along the bottom edge ----------------
    Item {
        id: song
        visible: Media.active && Media.length > 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 5

        property int tick: 0
        Timer {
            // one pixel of line at a time, and often enough for the seconds
            interval: Media.length > 0 ? Math.max(50, Math.min(250, Media.length * 1000 / Math.max(1, song.width))) : 250
            repeat: true
            running: Media.playing
            onTriggered: song.tick++
        }
        Rectangle {
            anchors { left: parent.left; bottom: parent.bottom }
            height: seek.containsMouse ? 3 : 1
            width: {
                song.tick; Media.moved;               // re-read the playhead when either changes
                return song.visible ? Math.round(song.width * Media.estimate() / Media.length) : 0;
            }
            color: now.ink
        }
        MouseArea {
            id: seek
            anchors.fill: parent
            hoverEnabled: true
            onClicked: m => Media.seek(m.x / width * Media.length)
        }
        // where you'd land
        Field {
            anchors.verticalCenter: undefined
            visible: seek.containsMouse
            x: Math.max(0, Math.min(song.width - width, Math.round(seek.mouseX - width / 2)))
            y: -height
            hot: true
            value: now.stamp(seek.mouseX / Math.max(1, song.width) * Media.length)
        }
    }

    Popups { id: popups; screen: bar.screen }
    Picker { screen: bar.screen }
}
