import QtQuick 2.14

// Campo de texto de alto contraste (blanco sobre negro, en negrita).
Rectangle {
    id: r
    property alias text: ti.text
    property alias input: ti
    property string placeholder: ''
    property int fs: app.fs
    signal accepted()

    height: fs * 2
    color: 'black'
    border.color: 'white'
    border.width: ti.activeFocus ? 4 : 2
    radius: fs * 0.25
    clip: true

    Accessible.role: Accessible.EditableText
    Accessible.name: placeholder

    TextInput {
        id: ti
        anchors.fill: parent
        anchors.leftMargin: r.fs * 0.5
        anchors.rightMargin: r.fs * 0.5
        verticalAlignment: TextInput.AlignVCenter
        font.pixelSize: r.fs
        font.bold: true
        color: 'white'
        selectionColor: 'white'
        selectedTextColor: 'black'
        selectByMouse: true
        clip: true
        onAccepted: r.accepted()
        Keys.onEscapePressed: {
            if (text !== '') text = ''
            else focus = false
        }
    }
    Text {
        anchors.fill: ti
        verticalAlignment: Text.AlignVCenter
        text: r.placeholder
        font.pixelSize: r.fs
        font.bold: true
        color: '#888'
        visible: ti.text === '' && !ti.activeFocus
        elide: Text.ElideRight
    }
}
