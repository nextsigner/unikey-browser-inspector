import QtQuick 2.14
import "Videos.js" as VD

// Cartel que aparece cuando se detectan URLs de video (m3u8, mpd, mp4, etc.).
// Cada URL tiene botones para copiarla y pegarla en la terminal.
Rectangle {
    id: r
    property var videos: []
    signal cerrar()

    color: 'black'
    border.color: 'white'
    border.width: 4
    radius: app.fs * 0.4
    height: Math.min(parent.height * 0.8, colTit.height + lv.contentHeight + app.fs * 2)
    // Bloquea los clics hacia lo que está debajo del cartel
    MouseArea { anchors.fill: parent; onWheel: wheel.accepted = true }

    Accessible.role: Accessible.AlertMessage
    Accessible.name: txtTit.text

    Column {
        id: colTit
        x: app.fs * 0.6
        y: app.fs * 0.6
        width: parent.width - app.fs * 1.2
        spacing: app.fs * 0.4
        Item {
            width: parent.width
            height: Math.max(txtTit.contentHeight, rowBtns.height)
            Text {
                id: txtTit
                width: parent.width - rowBtns.width - app.fs
                anchors.verticalCenter: parent.verticalCenter
                text: '🎬 Se detectaron ' + r.videos.length + (r.videos.length === 1 ? ' URL de video' : ' URLs de video')
                font.pixelSize: app.fs * 1.3
                font.bold: true
                color: 'white'
                wrapMode: Text.WordWrap
            }
            Row {
                id: rowBtns
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: app.fs * 0.3
                Boton {
                    text: 'Copiar todas'
                    onClicked: {
                        let a = []
                        for (let i = 0; i < r.videos.length; i++) a.push(r.videos[i].url)
                        app.copy(a.join('\n'))
                    }
                }
                Boton {
                    text: apps.autoMpv ? 'mpv auto: SÍ' : 'mpv auto: NO'
                    selected: apps.autoMpv
                    onClicked: apps.autoMpv = !apps.autoMpv
                }
                Boton { text: 'Cerrar'; onClicked: r.cerrar() }
            }
        }
        Text {
            width: parent.width
            text: '"▶ mpv" la reproduce con mpv y "⬇ Descargar" la baja con yt-dlp (los .swf no, necesitan Flash). "Copiar" copia la URL tal cual. "Copiar con comillas" la pone entre comillas simples para pegarla en la terminal sin que los & o ? de la URL rompan el comando.'
            font.pixelSize: app.fs * 0.8
            font.bold: true
            color: '#cccccc'
            wrapMode: Text.WordWrap
        }
    }

    ListView {
        id: lv
        anchors.top: colTit.bottom
        anchors.topMargin: app.fs * 0.5
        anchors.bottom: parent.bottom
        anchors.bottomMargin: app.fs * 0.6
        x: app.fs * 0.6
        width: parent.width - app.fs * 1.2
        model: r.videos.length
        spacing: app.fs * 0.4
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: dV
            property var v: r.videos[index]
            width: lv.width
            height: colV.height + app.fs * 0.6
            color: 'black'
            border.color: 'white'
            border.width: 2
            radius: app.fs * 0.2
            Accessible.role: Accessible.ListItem
            Accessible.name: dV.v ? dV.v.tipo + ' ' + dV.v.url : ''
            Column {
                id: colV
                x: app.fs * 0.4
                y: app.fs * 0.3
                width: parent.width - app.fs * 0.8
                spacing: app.fs * 0.3
                Text {
                    width: parent.width
                    text: dV.v ? (index + 1) + '. ' + dV.v.tipo + '   ·   encontrada en: ' + dV.v.origen : ''
                    font.pixelSize: app.fs * 0.85
                    font.bold: true
                    color: '#cccccc'
                    wrapMode: Text.WordWrap
                }
                TextEdit {
                    width: parent.width
                    text: dV.v ? dV.v.url : ''
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.WrapAnywhere
                    font.pixelSize: app.fs
                    font.bold: true
                    color: 'white'
                    selectionColor: 'white'
                    selectedTextColor: 'black'
                }
                Flow {
                    width: parent.width
                    spacing: app.fs * 0.3
                    Boton {
                        text: '▶ mpv'
                        visible: VD.reproducible(dV.v)
                        Accessible.name: 'Reproducir con mpv'
                        onClicked: app.reproducirMpv(dV.v)
                    }
                    Boton {
                        text: '⬇ Descargar'
                        visible: VD.reproducible(dV.v)
                        Accessible.name: 'Descargar con yt-dlp'
                        onClicked: app.descargar(dV.v)
                    }
                    Boton { text: 'Copiar'; onClicked: app.copy(dV.v.url) }
                    Boton { text: 'Copiar con comillas'; onClicked: app.copy("'" + dV.v.url.replace(/'/g, "'\\''") + "'") }
                    Boton {
                        text: 'Inspeccionar'
                        visible: /^https?:/.test(dV.v.url)
                        onClicked: { r.cerrar(); app.loadUrl(dV.v.url, true) }
                    }
                    Boton {
                        text: 'Abrir afuera'
                        visible: /^https?:/.test(dV.v.url)
                        onClicked: Qt.openUrlExternally(dV.v.url)
                    }
                }
            }
        }
    }
}
