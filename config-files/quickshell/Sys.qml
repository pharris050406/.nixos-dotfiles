pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU, memory and battery, read straight from /proc and /sys with FileView on
// a timer, so polling costs no processes at all.
Singleton {
    id: sys

    // ---------------- cpu ----------------
    // Average load over the last 3 s. "Hot" after two readings in a row over
    // 85%, and it stays hot until load falls under 70%, so a compile spike
    // doesn't make the bar flicker.
    property int cpu: 0
    property bool cpuHot: false
    property real _idle: 0
    property real _total: 0
    property int _hotRun: 0

    // /proc/stat, first line:
    //   cpu  user nice system idle iowait irq softirq steal guest guest_nice
    // guest/guest_nice are already counted in user/nice, so they're left out.
    // Idle includes iowait (waiting on disk isn't work).
    FileView {
        id: statFile
        path: "/proc/stat"
        onLoaded: {
            var m = /^cpu\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/.exec(statFile.text());
            if (!m) return;
            var total = 0;
            for (var i = 1; i <= 8; i++) total += Number(m[i]);
            var idle = Number(m[4]) + Number(m[5]);
            if (sys._total > 0 && total > sys._total) {
                sys.cpu = Math.max(0, Math.min(100, Math.round(100 * (1 - (idle - sys._idle) / (total - sys._total)))));
                sys._hotRun = sys.cpu > 85 ? sys._hotRun + 1 : 0;
                if (sys._hotRun >= 2) sys.cpuHot = true;
                else if (sys.cpu < 70) sys.cpuHot = false;
            }
            sys._total = total;
            sys._idle = idle;
        }
    }

    // ---------------- memory ----------------
    // used = MemTotal - MemAvailable (the kernel's own estimate of what could be
    // handed out without swapping, so page cache doesn't count as used), minus
    // the GPU driver's reclaimable page pool on kernels that report it.
    property int mem: 0
    property bool memHot: false

    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            var txt = memFile.text();
            var kb = key => { var m = new RegExp("^" + key + ":\\s+(\\d+)", "m").exec(txt); return m ? Number(m[1]) : 0; };
            var total = kb("MemTotal");
            if (total <= 0) return;
            sys.mem = Math.round(100 * Math.max(0, total - kb("MemAvailable") - kb("GPUReclaim")) / total);
            if (sys.mem >= 88) sys.memHot = true;
            else if (sys.mem < 82) sys.memHot = false;
        }
    }

    Timer {
        interval: 3000; running: true; repeat: true
        onTriggered: { statFile.reload(); memFile.reload(); }
    }

    // ---------------- battery ----------------
    // Found once at startup: the first power_supply of type Battery that isn't
    // a mouse or headset. A desktop has none, and then nothing is polled.
    property bool hasBattery: false
    property int battery: 0
    property bool charging: false
    property bool discharging: false
    property string timeLeft: ""                // "3h12m", "12h05" or "42m", only while discharging
    readonly property bool batteryLow: hasBattery && discharging && battery <= 20
    readonly property bool batteryCritical: hasBattery && discharging && battery <= 10
    property string _dir: ""

    Process {
        running: true
        command: ["sh", "-c",
            "for d in /sys/class/power_supply/*; do " +
            "  t=; s=; read -r t 2>/dev/null < \"$d/type\"; read -r s 2>/dev/null < \"$d/scope\"; " +
            "  [ \"$t\" = Battery ] && [ \"$s\" != Device ] && { echo \"$d\"; exit 0; }; " +
            "done"]
        stdout: SplitParser { onRead: data => sys._dir = data.trim() }
    }

    // uevent has every field in one read:
    //   POWER_SUPPLY_STATUS=Discharging   POWER_SUPPLY_CAPACITY=83
    //   POWER_SUPPLY_ENERGY_NOW / POWER_NOW  (µWh, µW)   or
    //   POWER_SUPPLY_CHARGE_NOW / CURRENT_NOW (µAh, µA), depending on the firmware
    FileView {
        id: batFile
        path: sys._dir !== "" ? sys._dir + "/uevent" : ""
        printErrors: false
        onLoaded: {
            var v = {};
            for (const line of batFile.text().split("\n")) {
                var i = line.indexOf("=");
                if (i > 0) v[line.slice(0, i).replace("POWER_SUPPLY_", "")] = line.slice(i + 1).trim();
            }
            if (v.PRESENT === "0") { sys.hasBattery = false; return; }
            var num = k => v[k] === undefined || v[k] === "" ? NaN : Math.abs(Number(v[k]));

            var cap = num("CAPACITY");
            if (isNaN(cap)) cap = 100 * num("ENERGY_NOW") / num("ENERGY_FULL");
            if (isNaN(cap)) cap = 100 * num("CHARGE_NOW") / num("CHARGE_FULL");
            sys.battery = isNaN(cap) ? 0 : Math.max(0, Math.min(100, Math.round(cap)));
            sys.charging = v.STATUS === "Charging";
            sys.discharging = v.STATUS === "Discharging";

            // Time left: what's in the tank over the rate it's draining.
            var h = num("ENERGY_NOW") / num("POWER_NOW");
            if (!isFinite(h)) h = num("CHARGE_NOW") / num("CURRENT_NOW");
            var min = Math.round(h * 60);
            sys.timeLeft = !sys.discharging || !isFinite(h) || h <= 0 ? ""
                : min >= 60 ? Math.floor(min / 60) + "h" + String(min % 60).padStart(2, "0") + (min < 600 ? "m" : "") : min + "m";
            sys.hasBattery = true;
        }
    }
    Timer {
        interval: 5000; repeat: true
        running: sys._dir !== ""
        onTriggered: batFile.reload()
    }
}
