import QtQuick

// The picker's contents: a line to type in, and the matches.
// Picker.qml puts this on screen; everything here is plain QtQuick.
//
// Matching is dmenu's: every space-separated word must appear somewhere in
// the item, and items equal to what you typed come first, then items that
// start with it, then the rest, each group in its original order.
//
//   enter         pick the highlighted item (or what you typed, if nothing matches)
//   shift+enter   return exactly what you typed
//   tab           copy the highlighted item into the input
//   ↑/↓  ctrl+p/n  ctrl+k/j   move        pgup/pgdn  move a page
//   ctrl+u        clear       ctrl+w  delete a word        esc / ctrl+c  cancel
Item {
    id: view

    property string prompt: ""
    property bool caseInsensitive: true
    property bool loading: false
    property int maxRows: 12
    // Rows the list area takes up. Set once per opening, from how many items
    // there are, and then left alone: the panel never resizes while you type
    // (a resize is a new buffer, and that's what reads as a flicker).
    property int rows: 12

    signal accepted(string text)
    signal canceled()

    // (Read input.text, not this, inside onTextChanged: a binding can lag a
    // handler on the same signal.)
    readonly property string query: input.text

    // The list itself lives in plain JS arrays: no bindings to update per item.
    property var _items: []
    property var _hay: []            // lowercased copy when case-insensitive
    property var _all: []            // 0..n-1, reused for an empty query
    property var results: []         // indices into _items, best first
    property int sel: 0
    // The list shows the best `shown` matches. Rebuilding a 20,000-row model on
    // every keystroke is what would make typing lag; nobody scrolls past 500.
    readonly property int shown: Math.min(results.length, 500)
    property var visibleResults: []

    // Which leading part of each row is grey: "path" everything up to the last
    // slash, "label" a "Word: " at the front, "" nothing.
    property string dimming: ""

    function reset(prompt, ci, rows, dimming) {
        view.dimming = dimming;
        // Empty the list before the arrays it points into, or its rows would
        // briefly look up items that are gone.
        visibleResults = []; results = [];
        _items = []; _hay = []; _all = [];
        view.prompt = prompt;
        caseInsensitive = ci;
        maxRows = rows > 0 ? rows : 12;
        view.rows = maxRows;
        sel = 0;
        loading = true;
        input.text = "";
        input.forceActiveFocus();
    }

    function setItems(list) {
        var n = list.length, hay = new Array(n), all = new Array(n);
        for (var i = 0; i < n; i++) {
            hay[i] = caseInsensitive ? list[i].toLowerCase() : list[i];
            all[i] = i;
        }
        _items = list; _hay = hay; _all = all;
        rows = Math.max(1, Math.min(n, maxRows));
        loading = false;
        refilter();
    }

    function focusInput() { input.forceActiveFocus(); }

    function refilter() {
        var text = input.text;
        var q = caseInsensitive ? text.toLowerCase() : text;
        var words = q.split(/\s+/).filter(w => w !== "");
        if (words.length === 0) {
            results = _all;
        } else {
            var exact = [], prefix = [], rest = [], hay = _hay, nw = words.length;
            for (var i = 0, n = hay.length; i < n; i++) {
                var h = hay[i], ok = true;
                for (var k = 0; k < nw; k++)
                    if (h.indexOf(words[k]) < 0) { ok = false; break; }
                if (!ok) continue;
                if (h === q) exact.push(i);
                else if (h.startsWith(q)) prefix.push(i);
                else rest.push(i);
            }
            results = exact.concat(prefix, rest);
        }
        visibleResults = results.length > 500 ? results.slice(0, 500) : results;
        sel = 0;
        list.positionViewAtBeginning();
    }

    function move(d) {
        if (shown === 0) return;
        sel = Math.max(0, Math.min(shown - 1, sel + d));
        list.positionViewAtIndex(sel, ListView.Contain);
    }

    function current() { return results.length > 0 ? _items[results[sel]] : ""; }

    function submit(typedOnly) {
        if (!typedOnly && results.length > 0) accepted(current());
        else if (input.text !== "") accepted(input.text);
    }

    // Item text with every typed word underlined where it first occurs.
    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    function markup(i, selected) {
        var text = _items[i], h = _hay[i];
        if (text === undefined) return "";
        // plain while selected: the row is inverted then
        var lead = selected ? null : dimming === "path" ? /^.*\//.exec(text) : dimming === "label" ? /^\w+: /.exec(text) : null;
        var cut = lead ? lead[0].length : 0;
        var part = (a, b) => {
            var m = Math.max(a, Math.min(b, cut));
            return (m > a ? "<font color=\"" + Theme.dim + "\">" + esc(text.slice(a, m)) + "</font>" : "") + esc(text.slice(m, b));
        };
        var typed = input.text;
        var words = (caseInsensitive ? typed.toLowerCase() : typed).split(/\s+/).filter(w => w !== "");
        if (words.length === 0) return part(0, text.length);
        var spans = [];
        for (var k = 0; k < words.length; k++) {
            var at = h.indexOf(words[k]);
            if (at >= 0) spans.push([at, at + words[k].length]);
        }
        spans.sort((a, b) => a[0] - b[0]);
        var out = "", pos = 0;
        for (var s = 0; s < spans.length; s++) {
            var a = Math.max(spans[s][0], pos), b = spans[s][1];
            if (b <= pos) continue;
            out += part(pos, a) + "<u>" + part(a, b) + "</u>";
            pos = b;
        }
        return out + part(pos, text.length);
    }

    FontMetrics { id: fm; font.family: Theme.family; font.pixelSize: Theme.size }
    readonly property int rowH: Math.ceil(fm.height) + 6

    implicitHeight: frame.height

    Rectangle {
        id: frame
        width: parent.width
        height: list.y + list.height + 5
        color: Theme.bg
        border { width: 1; color: Theme.fg }

        // music  what you type                                     12 / 4812
        Item {
            id: top
            x: 11
            width: parent.width - 22
            height: view.rowH + 8

            Label {
                id: name
                anchors.verticalCenter: parent.verticalCenter
                text: view.prompt
                font.bold: true
            }
            TextInput {
                id: input
                anchors { left: name.right; leftMargin: name.text ? 12 : 0; right: count.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                color: Theme.fg
                selectionColor: Theme.fg
                selectedTextColor: Theme.bg
                cursorVisible: activeFocus
                clip: true
                font { family: Theme.family; pixelSize: Theme.size }
                onTextChanged: view.refilter()

                Keys.onPressed: e => {
                    var ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                    switch (e.key) {
                    case Qt.Key_Escape: view.canceled(); break;
                    case Qt.Key_Return: case Qt.Key_Enter:
                        view.submit((e.modifiers & Qt.ShiftModifier) !== 0); break;
                    case Qt.Key_Tab:
                        if (view.results.length > 0) { text = view.current(); cursorPosition = text.length; }
                        break;
                    case Qt.Key_Down: view.move(1); break;
                    case Qt.Key_Up: view.move(-1); break;
                    case Qt.Key_PageDown: view.move(view.maxRows); break;
                    case Qt.Key_PageUp: view.move(-view.maxRows); break;
                    default:
                        if (!ctrl) return;
                        switch (e.key) {
                        case Qt.Key_N: case Qt.Key_J: view.move(1); break;
                        case Qt.Key_P: case Qt.Key_K: view.move(-1); break;
                        case Qt.Key_C: view.canceled(); break;
                        case Qt.Key_U: text = ""; break;
                        case Qt.Key_W: {
                            var before = text.slice(0, cursorPosition).replace(/\S+\s*$/, "");
                            var after = text.slice(cursorPosition);
                            text = before + after;
                            cursorPosition = before.length;
                            break;
                        }
                        default: return;
                        }
                    }
                    e.accepted = true;
                }
            }
            Label {
                id: count
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: view.loading ? "" : view.query === "" ? view._items.length : view.results.length + " / " + view._items.length
                color: Theme.dim
            }
        }

        Rectangle { y: top.height; width: parent.width; height: 1; color: Theme.fg }

        Label {
            x: 11
            y: list.y
            height: view.rowH
            verticalAlignment: Text.AlignVCenter
            visible: list.count === 0 && !view.loading
            text: view.query === "" ? "nothing to pick from" : "no match"
            color: Theme.dim
        }

        ListView {
            id: list
            x: 1
            y: top.height + 5
            width: parent.width - 2
            height: view.rows * view.rowH      // fixed for the whole opening; the list scrolls inside it
            clip: true
            model: view.visibleResults
            currentIndex: view.sel
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: index === view.sel
                width: list.width
                height: view.rowH
                color: selected ? Theme.fg : Theme.bg

                Label {
                    anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    text: view.markup(row.modelData, row.selected)
                    textFormat: Text.StyledText
                    elide: Text.ElideRight
                    color: row.selected ? Theme.bg : Theme.fg
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: view.sel = row.index
                    onClicked: view.submit(false)
                }
            }
        }
    }
}
