import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

// Notifications, top right, under the bar. This is the daemon that
// notify-send talks to (org.freedesktop.Notifications), and only one program
// can own that name, so don't also run mako/dunst/fnott.
//
//   left click     the app's default action, or dismiss
//   right click    dismiss        middle click   dismiss all
// Critical ones are inverted and stay until you dismiss them. Hovering holds
// the rest. No images and no log: once it's gone, it's gone.
//
// Do not disturb (`qs ipc call dnd toggle`, $mod+Shift+d) holds everything but
// critical ones and counts them in the bar. Turning it off shows them, up to
// eight at a time, the rest as those leave. Popups that only answer your own
// keys (track skips, night vision) are dropped instead: there's nothing to catch
// up on. It's off again after the bar restarts.
PanelWindow {
    id: popups

    readonly property int maxShown: 3           // as they come in
    readonly property int maxCatchUp: 8         // after do not disturb

    property bool dnd: false
    property bool catchingUp: false             // showing what was held
    property var waiting: []                    // ids of the held ones, oldest first
    readonly property int held: waiting.length

    function toggle() {
        dnd = !dnd;
        if (!dnd && held > 0) catchingUp = true;
        tidy();
    }
    // Forget held ones their app has withdrawn, then, unless we're still
    // holding, put the oldest on screen while there's room.
    function tidy() {
        var ids = all().map(n => n.id);
        var still = waiting.filter(id => ids.includes(id));
        var showing = ids.length - still.length;
        if (!dnd && still.length > 0) {
            var room = Math.max(0, maxCatchUp - showing);
            showing += Math.min(room, still.length);
            still = still.slice(room);
        }
        waiting = still;
        if (still.length === 0 && showing <= maxShown) catchingUp = false;
    }

    // Battery at 10%: a critical popup, so it shows over fullscreen windows and
    // through do not disturb. Plugging in takes it away.
    Connections {
        target: Sys
        function onBatteryCriticalChanged() {
            if (Sys.batteryCritical)
                Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "battery", Sys.battery + "% left",
                                         Sys.timeLeft !== "" ? "about " + Sys.timeLeft + ", plug in" : "plug in"]);
            else
                for (const n of popups.all()) if (n.appName === "battery") n.dismiss();
        }
    }

    IpcHandler {
        target: "dnd"
        function toggle(): void { popups.toggle(); }
        function on(): void { if (!popups.dnd) popups.toggle(); }
        function off(): void { if (popups.dnd) popups.toggle(); }
    }

    anchors { top: true; right: true }
    margins { top: 6; right: 6 }
    exclusionMode: ExclusionMode.Normal      // sit below the bar
    exclusiveZone: 0
    implicitWidth: 340
    implicitHeight: Math.max(1, stack.implicitHeight)
    visible: rep.count > waiting.length
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function all() { return Array.from(server.trackedNotifications.values); }

    // The hints scripts use to say "replace my previous notification":
    //   notify-send -h string:x-canonical-private-synchronous:media ...
    function stackTag(n) {
        var h = n.hints || {};
        return String(h["x-dunst-stack-tag"] || h["x-canonical-private-synchronous"]
                      || h["synchronous"] || h["private-synchronous"] || "");
    }

    NotificationServer {
        id: server
        keepOnReload: false                  // don't re-pop everything on every config edit
        actionsSupported: true
        bodySupported: true

        onNotification: n => {
            var tag = popups.stackTag(n);
            if (tag !== "")
                for (const old of popups.all())
                    if (old !== n && popups.stackTag(old) === tag) old.expire();

            if (n.urgency !== NotificationUrgency.Critical) {
                var answer = tag !== "" || n.transient;
                if (popups.dnd && answer) return;               // untracked: dropped
                if (!answer && (popups.dnd || popups.held > 0)) {
                    if (!popups.waiting.includes(n.id)) popups.waiting = popups.waiting.concat([n.id]);
                    n.tracked = true;
                    return;
                }
            }
            n.tracked = true;

            // Never more than this on screen: the oldest non-critical goes.
            var limit = popups.catchingUp ? popups.maxCatchUp : popups.maxShown;
            var shown = popups.all().filter(x => x.urgency !== NotificationUrgency.Critical && !popups.waiting.includes(x.id));
            for (var i = 0; i < shown.length - limit; i++) shown[i].expire();
        }
    }

    Column {
        id: stack
        width: parent.width
        spacing: 6

        Repeater {
            id: rep
            model: server.trackedNotifications
            onItemRemoved: Qt.callLater(popups.tidy)

            Rectangle {
                id: card
                required property var modelData
                readonly property var n: modelData
                readonly property bool critical: !!n && n.urgency === NotificationUrgency.Critical
                readonly property bool held: !!n && popups.waiting.includes(n.id)
                readonly property color ink: critical ? Theme.bg : Theme.fg
                // `actions` is a QML list, so go through Array.prototype explicitly.
                readonly property var buttons: n ? Array.prototype.filter.call(n.actions, a => a.identifier !== "default") : []
                readonly property var defaultAction: n ? Array.prototype.find.call(n.actions, a => a.identifier === "default") : undefined

                // ms. Apps ask in ms on the wire (notify-send -t 2500); Quickshell's
                // docs say expireTimeout is seconds. Accept either: nobody asks for a
                // popup lasting over 10 minutes, so anything above 600 is ms.
                readonly property real askedMs: !n || n.expireTimeout <= 0 ? 0
                    : n.expireTimeout > 600 ? n.expireTimeout : n.expireTimeout * 1000
                readonly property real lifetime: critical ? 0
                    : askedMs > 0 ? Math.min(120000, Math.max(1500, askedMs)) : 6000

                visible: !held
                width: stack.width
                height: body.implicitHeight + 16
                color: critical ? Theme.fg : Theme.bg
                border { width: 1; color: Theme.fg }

                Timer {
                    id: countdown
                    interval: Math.max(1, card.lifetime)
                    running: card.lifetime > 0 && !card.held && !hover.hovered
                    onTriggered: if (card.n) card.n.expire()
                }
                // An update to the same notification starts its time over.
                Connections {
                    target: card.n
                    function onSummaryChanged() { if (countdown.running) countdown.restart(); }
                    function onBodyChanged() { if (countdown.running) countdown.restart(); }
                }

                HoverHandler { id: hover }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: m => {
                        if (m.button === Qt.MiddleButton) { for (const x of popups.all()) x.dismiss(); }
                        else if (m.button === Qt.LeftButton && card.defaultAction) card.defaultAction.invoke();
                        else card.n.dismiss();
                    }
                }

                Column {
                    id: body
                    x: 10; y: 8
                    width: parent.width - 20
                    spacing: 3

                    Item {
                        width: parent.width
                        height: summary.implicitHeight
                        Label {
                            id: summary
                            width: parent.width - app.implicitWidth - 12
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: card.n ? card.n.summary : ""
                            color: card.ink
                            font.bold: true
                        }
                        Label {
                            id: app
                            anchors.right: parent.right
                            text: card.n ? card.n.appName.toLowerCase() : ""
                            color: card.critical ? Theme.bg : Theme.dim
                        }
                    }
                    Label {
                        visible: text !== ""
                        width: parent.width
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        text: card.n ? card.n.body : ""
                        color: card.ink
                    }
                    Flow {
                        visible: card.buttons.length > 0
                        width: parent.width
                        spacing: 6
                        topPadding: 4
                        Repeater {
                            model: card.buttons
                            Rectangle {
                                id: button
                                required property var modelData
                                width: buttonText.implicitWidth + 16
                                height: buttonText.implicitHeight + 6
                                color: press.containsMouse ? card.ink : "transparent"
                                border { width: 1; color: card.ink }
                                Label {
                                    id: buttonText
                                    anchors.centerIn: parent
                                    text: button.modelData.text
                                    color: press.containsMouse ? card.color : card.ink
                                }
                                MouseArea {
                                    id: press
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: button.modelData.invoke()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
