import QtQuick

// One readout on the right of the bar: a name and a bold value.
// `hot` inverts it, `off` greys it. Values are padded by whoever sets them, so a number
// gaining a digit doesn't shove its neighbours around.
Rectangle {
    id: field

    property string name: ""
    property string value: ""
    property bool hot: false
    property bool off: false
    readonly property color ink: hot ? Theme.bg : off ? Theme.dim : Theme.fg

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    implicitWidth: row.implicitWidth + 10
    implicitHeight: Theme.size + 5
    color: hot ? Theme.fg : Theme.bg

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Label {
            visible: text !== ""
            text: field.name
            color: field.ink
        }
        Label {
            visible: text !== ""
            text: field.value
            color: field.ink
            font.bold: true
        }
    }
}
