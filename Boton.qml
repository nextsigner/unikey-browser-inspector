import QtQuick 2.14

// Botón de alto contraste: fondo negro, borde y texto blancos en negrita.
// Cuando está seleccionado se invierten los colores.
Rectangle {
    id: r
    property alias text: txt.text
    property bool selected: false
    property bool enabledBtn: true
    property int fs: app.fs
    signal clicked()

    width: txt.contentWidth + fs * 1.2
    height: fs * 2
    radius: fs * 0.25
    color: selected || ma.pressed ? 'white' : 'black'
    border.color: enabledBtn ? 'white' : '#777'
    border.width: ma.containsMouse || activeFocus ? 4 : 2
    opacity: enabledBtn ? 1.0 : 0.5

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: txt.text
    Accessible.onPressAction: if (enabledBtn) r.clicked()
    Keys.onReturnPressed: if (enabledBtn) r.clicked()
    Keys.onSpacePressed: if (enabledBtn) r.clicked()

    Text {
        id: txt
        anchors.centerIn: parent
        font.pixelSize: r.fs
        font.bold: true
        color: r.selected || ma.pressed ? 'black' : (r.enabledBtn ? 'white' : '#999')
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (r.enabledBtn) r.clicked()
    }
}
