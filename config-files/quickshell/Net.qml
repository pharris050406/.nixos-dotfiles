pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Network state from scripts/net.sh, which prints   iface|ping_ms
// (-1 = no answer, - = pings are blocked but the internet works).
// The address and speeds are only looked up while `watching` (the bar sets it
// while you hover the ping), so they cost nothing the rest of the time.
Singleton {
    id: net

    property string iface: ""
    property real ping: -1                  // ms; -1 = no answer
    property bool _heard: false
    property int _missed: 0

    readonly property bool offline: _heard && iface === ""
    // There's a route but the internet isn't answering (3 pings lost in a row).
    readonly property bool unreachable: _heard && iface !== "" && _missed >= 3

    Process {
        running: true
        command: [Quickshell.shellPath("scripts/net.sh")]
        stdout: SplitParser {
            onRead: data => {
                var p = data.trim().split("|");
                if (p.length !== 2) return;
                net.iface = p[0];
                net.ping = p[1] === "-" ? -1 : Number(p[1]);
                net._missed = net.iface !== "" && p[1] === "-1" ? net._missed + 1 : 0;
                net._heard = true;
            }
        }
    }

    // ---------------- while watching ----------------
    property bool watching: false
    property string address: ""
    property real down: -1                  // bytes/s; -1 = not measured yet
    property real up: -1
    property var _last: null

    onWatchingChanged: _look()
    onIfaceChanged: _look()
    function _look() {
        _last = null; down = -1; up = -1;
        if (!watching || iface === "") return;
        counters.reload();
        addr.running = true;
    }

    // One line per interface:   wlan0: rx_bytes packets errs drop fifo frame compressed multicast tx_bytes ...
    FileView {
        id: counters
        path: "/proc/net/dev"
        onLoaded: {
            if (!net.watching) return;
            for (const line of counters.text().split("\n")) {
                var i = line.indexOf(":");
                if (i < 0 || line.slice(0, i).trim() !== net.iface) continue;
                var f = line.slice(i + 1).trim().split(/\s+/);
                var now = { t: Date.now(), rx: Number(f[0]), tx: Number(f[8]) };
                if (net._last && now.t > net._last.t) {
                    var dt = (now.t - net._last.t) / 1000;
                    net.down = Math.max(0, (now.rx - net._last.rx) / dt);
                    net.up = Math.max(0, (now.tx - net._last.tx) / dt);
                }
                net._last = now;
                return;
            }
        }
    }
    Timer {
        interval: net.down < 0 ? 400 : 1000     // the first reading comes quickly
        repeat: true
        running: net.watching && net.iface !== ""
        onTriggered: counters.reload()
    }
    Process {
        id: addr
        command: ["ip", "-4", "-o", "addr", "show", "dev", net.iface]
        stdout: StdioCollector {
            onStreamFinished: { var m = /inet ([\d.]+)/.exec(text); net.address = m ? m[1] : "no address"; }
        }
    }
}
