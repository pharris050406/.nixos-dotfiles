import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

// The lock screen: the time, the date, and a row of segments to type into.
// Started by the `lockscreen` script as its own process,
//     quickshell -p ~/.config/quickshell/lock.qml
// so nothing in the bar can affect it, and it costs nothing until you lock.
//
// How it stays secure:
//  * The compositor does the locking (Wayland ext-session-lock), not this
//    program. If this process crashed, sway would keep the session locked
//    (solid colour) instead of showing it; the script then falls back to swaylock.
//  * The one way to unlock is PAM saying Success for your password
//    (PAM service "quickshell-lock", set up in modules/nixos/session.nix).
//  * The password is never drawn, logged or passed as a process argument. It
//    lives in memory from typing until it's handed to PAM, then it's cleared.
//    Each key makes a random segment jump, so not even its length shows.
ShellRoot {
    id: root

    // ---------------- state for the lockscreen script ----------------
    // "locked" once the compositor confirms every screen is covered (the
    // script waits for that before letting the machine sleep), "unlocked"
    // just before letting go.
    FileView {
        id: stateFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-lock.state"
        printErrors: false
    }

    // ---------------- authentication ----------------
    property string buffer: ""          // what's been typed
    property string pending: ""         // password waiting for PAM to ask for it
    property string phase: "idle"       // idle | checking | denied | error | open
    property string note: ""            // PAM's own message, when it has one worth showing

    function clear() { buffer = ""; }

    function submit() {
        if (phase === "checking" || phase === "open") return;
        if (pam.active && pam.responseRequired) {        // PAM asked a follow-up question
            var r = buffer;
            buffer = "";
            phase = "checking";
            pam.respond(r);
            return;
        }
        if (buffer === "") return;
        pending = buffer;
        buffer = "";
        note = "";
        phase = "checking";
        if (!pam.start()) {
            pending = "";
            phase = "error";
            note = "couldn't start authentication";
        }
    }

    PamContext {
        id: pam
        config: "quickshell-lock"

        onPamMessage: {
            if (responseRequired) {
                if (root.pending !== "") {                // the password prompt: answer it
                    var p = root.pending;
                    root.pending = "";
                    respond(p);
                } else {                                  // anything further: show it, wait for input
                    root.note = message;
                    root.phase = "idle";
                }
            } else if (messageIsError) {
                root.note = message;
            }
        }

        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success) {
                root.phase = "open";
                stateFile.setText("unlocked\n");
                lock.locked = false;
                quit.start();
            } else if (result === PamResult.Failed) {
                root.phase = "denied";
            } else {
                root.phase = "error";
                if (result === PamResult.MaxTries) root.note = "too many attempts";
                else if (root.note === "") root.note = "authentication error";
            }
        }
    }
    Timer { id: quit; interval: 300; onTriggered: Qt.quit() }

    // ---------------- key blips (shared by every screen) ----------------
    readonly property int blips: 16
    property int blip: -1
    property bool blipBad: false
    function flash(bad) {
        blip = Math.floor(Math.random() * blips);
        blipBad = bad;
        blipOff.restart();
    }
    Timer { id: blipOff; interval: 260; onTriggered: root.blip = -1 }

    // ---------------- clock: wakes once a minute ----------------
    property date now: new Date()
    Timer {
        running: true
        interval: 60000 - Date.now() % 60000 + 50
        repeat: true
        onTriggered: {
            root.now = new Date();
            interval = 60000 - Date.now() % 60000 + 50;
        }
    }

    // ---------------- the lock ----------------
    WlSessionLock {
        id: lock
        locked: true
        onSecureChanged: if (secure) stateFile.setText("locked\n")

        WlSessionLockSurface {
            id: surface
            color: Theme.bg

            // Swallow every click, scroll and hover.
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                onPressed: keys.forceActiveFocus()
                onWheel: w => w.accepted = true
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Component.onCompleted: forceActiveFocus()
                Keys.onPressed: e => {
                    e.accepted = true;
                    if (root.phase === "checking" || root.phase === "open") return;
                    var ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.submit();
                    else if (e.key === Qt.Key_Escape || (ctrl && e.key === Qt.Key_U)) { root.clear(); root.flash(true); }
                    else if (e.key === Qt.Key_Backspace) { root.buffer = root.buffer.slice(0, -1); root.flash(true); }
                    else if (!ctrl && e.text !== "" && e.text.charCodeAt(0) >= 32) {
                        root.buffer += e.text;
                        if (root.phase === "denied" || root.phase === "error") root.phase = "idle";
                        root.flash(false);
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 10

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(root.now, "HH:mm")
                    font { pixelSize: Theme.size * 7; weight: Font.Light }
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(root.now, "dddd d MMMM").toLowerCase()
                }

                Item { width: 1; height: 24 }

                // Hairlines while empty, solid once there's something typed. Each
                // key makes one jump at random; a deletion makes one drop out.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    height: 11
                    Repeater {
                        model: root.blips
                        Rectangle {
                            required property int index
                            readonly property bool hit: index === root.blip
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: hit ? (root.blipBad ? 0 : 11) : root.buffer !== "" || root.phase === "checking" ? 3 : 1
                            color: Theme.fg
                        }
                    }
                }

                // Always takes up its line, so nothing moves when it speaks.
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    readonly property bool bad: root.phase === "denied" || root.phase === "error"
                    width: word.width + 16
                    height: word.height + 6
                    color: bad ? Theme.fg : Theme.bg
                    Label {
                        id: word
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 300)
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                        color: parent.bad ? Theme.bg : Theme.fg
                        text: root.phase === "checking" ? "checking"
                            : root.note !== "" ? root.note
                            : root.phase === "denied" ? "wrong password" : ""
                    }
                }
            }
        }
    }
}
