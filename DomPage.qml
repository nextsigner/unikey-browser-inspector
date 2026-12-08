import QtQuick 2.14
import "HtmlParser.js" as HP

// Árbol DOM navegable con panel de detalles del nodo seleccionado.
// Teclado en el árbol: ↑ ↓ moverse · → expandir · ← contraer / ir al padre · Enter ver en código
Item {
    id: r
    property var flat: []
    property var results: []
    property int resIndex: -1

    Connections {
        target: app
        onDocVersionChanged: {
            r.results = []
            r.resIndex = -1
            r.refreshTree(false)
        }
        onSelVersionChanged: r.actualizarDetalles()
    }

    Row {
        id: rowTools
        spacing: app.fs * 0.3
        Campo {
            id: tiSel
            width: app.fs * 16
            placeholder: 'div.clase, #id, a[href] o texto'
            onAccepted: r.buscar()
        }
        Boton { text: 'Buscar'; onClicked: r.buscar() }
        Boton { text: '▲'; Accessible.name: 'Resultado anterior'; enabledBtn: r.results.length > 0; onClicked: r.irResultado(-1) }
        Boton { text: '▼'; Accessible.name: 'Resultado siguiente'; enabledBtn: r.results.length > 0; onClicked: r.irResultado(1) }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: r.resIndex < 0 ? '' : (r.resIndex + 1) + ' de ' + r.results.length
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
        }
        Boton { text: 'Expandir todo'; enabledBtn: app.doc !== null; onClicked: { HP.setExpandedAll(app.doc.nodes, true); r.refreshTree(true) } }
        Boton {
            text: 'Contraer todo'
            enabledBtn: app.doc !== null
            onClicked: {
                HP.setExpandedAll(app.doc.nodes, false)
                if (app.selNode) HP.reveal(app.selNode)
                r.refreshTree(true)
            }
        }
    }

    Rectangle {
        id: marcoArbol
        anchors.top: rowTools.bottom
        anchors.topMargin: app.fs * 0.4
        anchors.bottom: parent.bottom
        width: parent.width * 0.58
        color: 'black'
        border.color: lv.activeFocus ? 'white' : '#aaa'
        border.width: lv.activeFocus ? 4 : 2
        clip: true

        ListView {
            id: lv
            anchors.fill: parent
            anchors.margins: 4
            model: r.flat.length
            clip: true
            focus: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            Accessible.role: Accessible.Tree
            Accessible.name: 'Árbol DOM'
            delegate: Rectangle {
                id: dNode
                property var nd: r.flat[index]
                property bool isSel: app.selNode === nd && app.selVersion >= 0
                property bool hasKids: nd && nd.type === 'element' && nd.children.length > 0
                width: lv.width
                height: tLabel.contentHeight + app.fs * 0.3
                color: isSel ? 'white' : 'black'
                Accessible.role: Accessible.TreeItem
                Accessible.name: tLabel.text
                Text {
                    id: tFlecha
                    x: (dNode.nd ? dNode.nd.depth : 0) * app.fs * 0.9
                    width: app.fs * 1.2
                    anchors.verticalCenter: parent.verticalCenter
                    text: dNode.hasKids ? (dNode.nd.expanded ? '▾' : '▸') : ' '
                    font.pixelSize: app.fs
                    font.bold: true
                    color: dNode.isSel ? 'black' : 'white'
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -app.fs * 0.2
                        onClicked: r.toggle(dNode.nd)
                    }
                }
                Text {
                    id: tLabel
                    x: tFlecha.x + tFlecha.width
                    width: parent.width - x - app.fs * 0.3
                    anchors.verticalCenter: parent.verticalCenter
                    text: dNode.nd ? HP.label(dNode.nd) + (dNode.hasKids && !dNode.nd.expanded ? '  (' + dNode.nd.children.length + ')' : '') : ''
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: app.fs * 0.9
                    font.bold: true
                    font.italic: dNode.nd && dNode.nd.type !== 'element'
                    color: dNode.isSel ? 'black' : (dNode.nd && dNode.nd.type === 'element' ? 'white' : '#cccccc')
                }
                MouseArea {
                    anchors.fill: tLabel
                    onClicked: { lv.forceActiveFocus(); app.selectNode(dNode.nd, false); lv.currentIndex = index }
                    onDoubleClicked: r.toggle(dNode.nd)
                }
            }
            Keys.onUpPressed: r.mover(-1)
            Keys.onDownPressed: r.mover(1)
            Keys.onRightPressed: {
                let nd = app.selNode
                if (nd && nd.type === 'element' && nd.children.length > 0) {
                    if (!nd.expanded) r.toggle(nd)
                    else r.mover(1)
                }
            }
            Keys.onLeftPressed: {
                let nd = app.selNode
                if (!nd) return
                if (nd.type === 'element' && nd.expanded && nd.children.length > 0) r.toggle(nd)
                else if (nd.parent && nd.parent.tag !== '#document') app.selectNode(nd.parent, false)
            }
            Keys.onReturnPressed: if (app.selNode) app.showInCode(app.selNode)
        }
        Text {
            anchors.centerIn: parent
            visible: r.flat.length === 0
            text: 'Sin árbol DOM.'
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
        }
    }

    // ---------- Panel de detalles ----------
    Rectangle {
        id: marcoDet
        anchors.top: marcoArbol.top
        anchors.bottom: parent.bottom
        anchors.left: marcoArbol.right
        anchors.leftMargin: app.fs * 0.4
        anchors.right: parent.right
        color: 'black'
        border.color: 'white'
        border.width: 2
        clip: true

        Flickable {
            id: flkDet
            anchors.fill: parent
            anchors.margins: app.fs * 0.4
            contentHeight: colDet.height + app.fs
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Column {
                id: colDet
                width: flkDet.width
                spacing: app.fs * 0.4
                visible: app.selNode !== null
                Text {
                    id: tTitulo
                    width: parent.width
                    font.pixelSize: app.fs * 1.1
                    font.bold: true
                    color: 'white'
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                }
                Text {
                    id: tRuta
                    width: parent.width
                    font.pixelSize: app.fs * 0.75
                    font.bold: true
                    color: '#cccccc'
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                }
                Flow {
                    width: parent.width
                    spacing: app.fs * 0.3
                    Boton { text: 'Ver en código'; onClicked: app.showInCode(app.selNode) }
                    Boton { text: 'Padre'; enabledBtn: app.selNode && app.selNode.parent && app.selNode.parent.tag !== '#document'; onClicked: app.selectNode(app.selNode.parent, false) }
                    Boton { text: 'Copiar HTML'; onClicked: app.copy(HP.outerHtml(app.html, app.selNode, 5000000)) }
                    Boton { text: 'Copiar texto'; onClicked: app.copy(HP.innerText(app.selNode, 2000000)) }
                    Boton { text: 'Copiar ruta'; onClicked: app.copy(HP.path(app.selNode)) }
                    Boton {
                        id: btnAbrir
                        property string link: ''
                        visible: link !== ''
                        text: 'Abrir enlace'
                        onClicked: app.loadUrl(link, true)
                    }
                }
                Text {
                    text: 'Atributos'
                    font.pixelSize: app.fs
                    font.bold: true
                    font.underline: true
                    color: 'white'
                    visible: repAttrs.count > 0
                }
                Repeater {
                    id: repAttrs
                    model: []
                    Text {
                        width: colDet.width
                        text: modelData.name + (modelData.value !== '' ? ' = ' + modelData.value : '')
                        font.pixelSize: app.fs * 0.85
                        font.bold: true
                        color: 'white'
                        wrapMode: Text.WrapAnywhere
                        textFormat: Text.PlainText
                    }
                }
                Text {
                    text: 'Texto'
                    font.pixelSize: app.fs
                    font.bold: true
                    font.underline: true
                    color: 'white'
                    visible: tTexto.text !== ''
                }
                Text {
                    id: tTexto
                    width: parent.width
                    font.pixelSize: app.fs * 0.85
                    font.bold: true
                    color: 'white'
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
                Text {
                    text: 'HTML'
                    font.pixelSize: app.fs
                    font.bold: true
                    font.underline: true
                    color: 'white'
                }
                Text {
                    id: tHtml
                    width: parent.width
                    font.pixelSize: app.fs * 0.75
                    font.bold: true
                    font.family: 'Courier New'
                    color: 'white'
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                }
            }
            Text {
                width: flkDet.width
                visible: app.selNode === null
                text: 'Tocá un nodo del árbol para ver sus atributos, su texto y su HTML.'
                font.pixelSize: app.fs
                font.bold: true
                color: 'white'
                wrapMode: Text.WordWrap
            }
        }
    }

    function focusSearch() {
        tiSel.input.forceActiveFocus()
        tiSel.input.selectAll()
    }

    function refreshTree(keepSel) {
        if (!app.doc) { r.flat = []; return }
        r.flat = HP.flatten(app.doc.root)
        if (keepSel && app.selNode) {
            let i = r.flat.indexOf(app.selNode)
            if (i >= 0) {
                lv.currentIndex = i
                lv.positionViewAtIndex(i, ListView.Contain)
            }
        }
    }

    function posicionar(nd) {
        let i = r.flat.indexOf(nd)
        if (i >= 0) {
            lv.currentIndex = i
            lv.positionViewAtIndex(i, ListView.Contain)
        }
    }

    function toggle(nd) {
        if (!nd || nd.type !== 'element' || nd.children.length === 0) return
        nd.expanded = !nd.expanded
        let y = lv.contentY
        refreshTree(false)
        lv.contentY = y
    }

    function mover(dir) {
        if (r.flat.length === 0) return
        let i = app.selNode ? r.flat.indexOf(app.selNode) : -1
        i = Math.max(0, Math.min(r.flat.length - 1, i + dir))
        app.selectNode(r.flat[i], false)
        lv.positionViewAtIndex(i, ListView.Contain)
    }

    function buscar() {
        if (!app.doc) return
        r.results = HP.querySelectorAll(app.doc.nodes, tiSel.text)
        r.resIndex = r.results.length > 0 ? 0 : -1
        if (r.results.length > 0) app.selectNode(r.results[0], false)
        app.statusText = r.results.length + ' resultado(s) para "' + tiSel.text + '"'
    }

    function irResultado(dir) {
        if (r.results.length === 0) return
        r.resIndex = (r.resIndex + dir + r.results.length) % r.results.length
        app.selectNode(r.results[r.resIndex], false)
    }

    function actualizarDetalles() {
        let nd = app.selNode
        if (!nd) return
        if (nd.type === 'element') {
            tTitulo.text = '<' + nd.tag + '>  ·  línea ' + (nd.line + 1) + '  ·  ' + nd.children.length + ' hijo(s)'
        } else {
            tTitulo.text = (nd.type === 'text' ? 'Texto' : nd.type === 'comment' ? 'Comentario' : 'Declaración') + '  ·  línea ' + (nd.line + 1)
        }
        tRuta.text = HP.path(nd)
        repAttrs.model = nd.attrs ? nd.attrs : []
        tTexto.text = nd.type === 'element' ? HP.innerText(nd, 3000) : nd.text.substr(0, 3000)
        tHtml.text = HP.outerHtml(app.html, nd, 6000)
        let link = ''
        if (nd.type === 'element') {
            let v = HP.attr(nd, 'href') || HP.attr(nd, 'src') || HP.attr(nd, 'action')
            if (v !== '' && v.indexOf('javascript:') !== 0) link = HP.resolveUrl(app.baseUrl, v)
        }
        btnAbrir.link = link
        flkDet.contentY = 0
    }
}
