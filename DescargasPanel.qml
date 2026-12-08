import QtQuick 2.14

// Panel de descargas con yt-dlp: progreso de cada descarga, cancelar,
// reproducir el archivo con mpv y abrir la carpeta.
Rectangle {
    id: r
    signal cerrar()

    color: 'black'
    border.color: 'white'
    border.width: 4
    radius: app.fs * 0.4
    height: Math.min(parent.height * 0.6, colTop.height + lv.contentHeight + app.fs * 2)
    MouseArea { anchors.fill: parent; onWheel: wheel.accepted = true }

    Column {
        id: colTop
        x: app.fs * 0.6
        y: app.fs * 0.6
        width: parent.width - app.fs * 1.2
        spacing: app.fs * 0.4
        Item {
            width: parent.width
            height: Math.max(txtTit.contentHeight, rowBtns.height)
            Text {
                id: txtTit
                anchors.verticalCenter: parent.verticalCenter
                text: '⬇ Descargas (' + descargas.count + ')'
                font.pixelSize: app.fs * 1.3
                font.bold: true
                color: 'white'
            }
            Row {
                id: rowBtns
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: app.fs * 0.3
                Boton { text: 'Abrir carpeta'; onClicked: app.abrirCarpetaDescargas() }
                Boton { text: 'Limpiar terminadas'; onClicked: app.limpiarDescargas() }
                Boton { text: 'Cerrar'; onClicked: r.cerrar() }
            }
        }
        Row {
            width: parent.width
            spacing: app.fs * 0.3
            Text {
                id: lblCmd
                anchors.verticalCenter: parent.verticalCenter
                text: 'Comando:'
                font.pixelSize: app.fs
                font.bold: true
                color: 'white'
            }
            Campo {
                id: tiCmd
                width: parent.width - lblCmd.width - btnDef.width - parent.spacing * 2
                text: apps.ytdlpCmd
                placeholder: 'comando de yt-dlp'
                onTextChanged: if (text.trim() !== '') apps.ytdlpCmd = text.trim()
            }
            Boton {
                id: btnDef
                text: 'Por defecto'
                onClicked: { apps.ytdlpCmd = app.ytdlpCmdDefecto(); tiCmd.text = apps.ytdlpCmd }
            }
        }
        Text {
            width: parent.width
            text: 'Se agrega: -f "bv*+ba/b" --merge-output-format mp4 --newline --referer <página> -o <carpeta> <url>. Carpeta: ' + app.carpetaDescargas()
            font.pixelSize: app.fs * 0.75
            font.bold: true
            color: '#cccccc'
            wrapMode: Text.WrapAnywhere
        }
    }

    ListView {
        id: lv
        anchors.top: colTop.bottom
        anchors.topMargin: app.fs * 0.5
        anchors.bottom: parent.bottom
        anchors.bottomMargin: app.fs * 0.6
        x: app.fs * 0.6
        width: parent.width - app.fs * 1.2
        model: descargas
        spacing: app.fs * 0.4
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: dD
            width: lv.width
            height: colD.height + app.fs * 0.6
            color: 'black'
            border.color: model.activo ? 'white' : '#888'
            border.width: 2
            radius: app.fs * 0.2
            Accessible.role: Accessible.ListItem
            Accessible.name: model.estado
            Column {
                id: colD
                x: app.fs * 0.4
                y: app.fs * 0.3
                width: parent.width - app.fs * 0.8
                spacing: app.fs * 0.3
                Text {
                    width: parent.width
                    text: model.tipo + '  ·  ' + (model.archivo !== '' ? model.archivo : model.url)
                    font.pixelSize: app.fs * 0.85
                    font.bold: true
                    color: 'white'
                    elide: Text.ElideMiddle
                }
                // Barra de progreso
                Rectangle {
                    width: parent.width
                    height: app.fs * 1.2
                    color: 'black'
                    border.color: 'white'
                    border.width: 2
                    Rectangle {
                        x: 3; y: 3
                        height: parent.height - 6
                        width: Math.max(0, (parent.width - 6) * Math.min(100, model.porc) / 100)
                        color: 'white'
                    }
                    Text {
                        anchors.centerIn: parent
                        text: model.porc.toFixed(1) + ' %'
                        font.pixelSize: app.fs * 0.8
                        font.bold: true
                        color: model.porc > 50 ? 'black' : 'white'
                    }
                }
                Text {
                    width: parent.width
                    text: model.estado
                    font.pixelSize: app.fs * 0.85
                    font.bold: true
                    color: 'white'
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
                Flow {
                    width: parent.width
                    spacing: app.fs * 0.3
                    Boton { text: 'Cancelar'; visible: model.activo; onClicked: app.cancelarDescarga(model.did) }
                    Boton {
                        text: '▶ mpv'
                        visible: !model.activo && model.ok && model.archivo !== ''
                        onClicked: app.lanzarMpv({ url: model.archivo, tipo: 'Archivo descargado' })
                    }
                    Boton { text: 'Copiar ruta'; visible: model.archivo !== ''; onClicked: app.copy(model.archivo) }
                    Boton { text: 'Copiar comando'; onClicked: app.copy(model.comando) }
                    Boton { text: 'Reintentar'; visible: !model.activo && !model.ok; onClicked: app.descargar({ url: model.url, tipo: model.tipo }) }
                }
            }
        }
    }
}
