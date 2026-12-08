import QtQuick 2.14
import "HtmlParser.js" as HP

// Vista de la página.
// Por defecto muestra una versión simplificada (texto, títulos, listas y enlaces)
// porque Unikey en Windows con MinGW no tiene QtWebEngine.
// El botón "WebView" intenta crear un QtWebView nativo si el sistema lo tiene.
Item {
    id: r
    property int modo: 0 // 0 = simplificada, 1 = solo texto, 2 = WebView
    property var webView: null
    property string contenido: ''

    Connections {
        target: app
        onDocVersionChanged: r.actualizar()
    }

    Row {
        id: rowModos
        spacing: app.fs * 0.3
        Boton { text: 'Simplificada'; selected: r.modo === 0; onClicked: { r.modo = 0; r.actualizar() } }
        Boton { text: 'Solo texto'; selected: r.modo === 1; onClicked: { r.modo = 1; r.actualizar() } }
        Boton { text: 'WebView'; selected: r.modo === 2; onClicked: r.probarWebView() }
        Boton {
            text: 'Copiar texto'
            enabledBtn: app.doc !== null
            onClicked: if (app.doc) app.copy(HP.innerText(app.doc.root, 2000000))
        }
    }

    Rectangle {
        id: marco
        anchors.top: rowModos.bottom
        anchors.topMargin: app.fs * 0.4
        anchors.bottom: parent.bottom
        width: parent.width
        color: 'black'
        border.color: 'white'
        border.width: 2
        clip: true

        Flickable {
            id: flk
            visible: r.modo !== 2
            anchors.fill: parent
            anchors.margins: app.fs * 0.5
            contentWidth: width
            contentHeight: txt.contentHeight + app.fs
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Text {
                id: txt
                width: flk.width - app.fs * 0.5
                text: r.contenido
                textFormat: r.modo === 1 ? Text.PlainText : Text.RichText
                wrapMode: Text.WordWrap
                font.pixelSize: app.fs
                font.bold: true
                color: 'white'
                linkColor: '#7fd4ff'
                onLinkActivated: app.loadUrl(link, true)
                Accessible.role: Accessible.StaticText
                Accessible.name: app.pageTitle
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    cursorShape: txt.hoveredLink !== '' ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
            }
            Keys.onUpPressed: contentY = Math.max(0, contentY - app.fs * 3)
            Keys.onDownPressed: contentY = Math.min(Math.max(0, contentHeight - height), contentY + app.fs * 3)
        }
        Rectangle {
            id: barra
            visible: r.modo !== 2 && flk.contentHeight > flk.height
            width: app.fs * 0.4
            radius: width / 2
            color: 'white'
            anchors.right: parent.right
            anchors.rightMargin: 3
            y: 3 + flk.visibleArea.yPosition * (parent.height - 6)
            height: Math.max(app.fs, flk.visibleArea.heightRatio * parent.height - 6)
        }
        Item {
            id: xWeb
            anchors.fill: parent
            anchors.margins: 2
            visible: r.modo === 2
        }
        Text {
            anchors.centerIn: parent
            width: parent.width * 0.8
            visible: app.doc === null && r.modo !== 2
            text: 'Todavía no se cargó ninguna página.\n\nEscribí una dirección arriba (por ejemplo example.com) y presioná Enter.\n\nAtajos: Ctrl+L dirección · F5 recargar · Ctrl+1..5 pestañas · Ctrl+F buscar · Ctrl+ / Ctrl- tamaño de letra · Esc salir'
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
    }

    function actualizar() {
        if (!app.doc) { r.contenido = ''; return }
        if (r.modo === 0) {
            let h = ''
            if (app.pageTitle !== '') h += '<h1>' + HP.escapeHtml(app.pageTitle) + '</h1>'
            let bodies = HP.findAll(app.doc.nodes, ['body'])
            let root = bodies.length > 0 ? bodies[0] : app.doc.root
            h += HP.simplifiedHtml(root, app.baseUrl, 150000)
            r.contenido = h
        } else if (r.modo === 1) {
            let bodies2 = HP.findAll(app.doc.nodes, ['body'])
            r.contenido = HP.innerText(bodies2.length > 0 ? bodies2[0] : app.doc.root, 500000)
        } else if (r.modo === 2 && r.webView) {
            try { r.webView.url = app.finalUrl } catch (e) {}
        }
        flk.contentY = 0
    }

    function probarWebView() {
        r.modo = 2
        if (r.webView) {
            if (app.finalUrl !== '') r.webView.url = app.finalUrl
            return
        }
        let code = 'import QtQuick 2.14\nimport QtWebView 1.1\nWebView { anchors.fill: parent }\n'
        try {
            r.webView = Qt.createQmlObject(code, xWeb, 'webview-inspector')
            if (app.finalUrl !== '') r.webView.url = app.finalUrl
            app.statusText = 'WebView nativo creado. Si queda en blanco, este sistema no tiene un motor web para QtWebView.'
        } catch (e) {
            r.webView = null
            r.modo = 0
            r.actualizar()
            app.statusText = 'QtWebView no está disponible en esta instalación de Unikey (normal con MinGW, sin QtWebEngine). Se usa la vista simplificada.'
            app.log('WebView no disponible: ' + e)
        }
    }
}
