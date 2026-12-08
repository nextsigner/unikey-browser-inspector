import QtQuick 2.14
import "HtmlParser.js" as HP

// Código fuente de la página: original o formateado (indentado según el árbol DOM).
// Permite buscar texto y marca el nodo seleccionado en el árbol DOM.
Item {
    id: r
    property int modo: 0 // 0 = original, 1 = formateado
    property var rows: []      // [{n: número de línea o -1, t: texto, node: nodo (formateado)}]
    property var lineToRow: [] // línea original -> fila
    property var matches: []
    property int matchIndex: -1
    property int selFrom: -1
    property int selTo: -1
    property int maxChunk: 1000

    Connections {
        target: app
        onDocVersionChanged: r.construir()
        onSelVersionChanged: r.marcarSeleccion(false)
    }

    Row {
        id: rowTools
        spacing: app.fs * 0.3
        Boton { text: 'Original'; selected: r.modo === 0; onClicked: { r.modo = 0; r.construir(); r.marcarSeleccion(true) } }
        Boton { text: 'Formateado'; selected: r.modo === 1; onClicked: { r.modo = 1; r.construir(); r.marcarSeleccion(true) } }
        Campo {
            id: tiBuscar
            width: app.fs * 14
            placeholder: 'Buscar en el código'
            onAccepted: r.siguiente(1)
            onTextChanged: tBuscar.restart()
        }
        Boton { text: '▲'; Accessible.name: 'Resultado anterior'; enabledBtn: r.matches.length > 0; onClicked: r.siguiente(-1) }
        Boton { text: '▼'; Accessible.name: 'Resultado siguiente'; enabledBtn: r.matches.length > 0; onClicked: r.siguiente(1) }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: tiBuscar.text === '' ? '' : (r.matches.length === 0 ? 'Sin resultados' : (r.matchIndex + 1) + ' de ' + r.matches.length)
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
        }
        Boton { text: 'Copiar todo'; enabledBtn: app.html !== ''; onClicked: app.copy(r.modo === 0 ? app.html : r.textoFormateado()) }
    }

    Timer { id: tBuscar; interval: 350; onTriggered: r.buscar() }

    Rectangle {
        anchors.top: rowTools.bottom
        anchors.topMargin: app.fs * 0.4
        anchors.bottom: parent.bottom
        width: parent.width
        color: 'black'
        border.color: 'white'
        border.width: 2
        clip: true

        ListView {
            id: lv
            anchors.fill: parent
            anchors.margins: 4
            model: r.rows.length
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: app.fs * 20
            property int numW: app.fs * 0.7 * 7
            delegate: Rectangle {
                id: dRow
                property var row: r.rows[index]
                property bool isSel: index >= r.selFrom && index <= r.selTo
                property bool isMatch: r.matches.length > 0 && r.matchIndex >= 0 && r.matches[r.matchIndex] === index
                width: lv.width - app.fs * 0.5
                height: Math.max(tCode.contentHeight, app.fs * 1.1)
                color: isMatch ? 'white' : (isSel ? '#333' : 'black')
                border.color: isSel ? 'white' : 'transparent'
                border.width: isSel ? 1 : 0
                Text {
                    id: tNum
                    width: lv.numW
                    text: dRow.row && dRow.row.n >= 0 ? (dRow.row.n + 1) : ''
                    font.pixelSize: app.fs * 0.75
                    font.bold: true
                    font.family: 'Courier New'
                    color: dRow.isMatch ? 'black' : '#bbbbbb'
                    horizontalAlignment: Text.AlignRight
                }
                Text {
                    id: tCode
                    x: lv.numW + app.fs * 0.6
                    width: parent.width - x
                    text: dRow.row ? dRow.row.t : ''
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    font.pixelSize: app.fs * 0.8
                    font.bold: true
                    font.family: 'Courier New'
                    color: dRow.isMatch ? 'black' : 'white'
                }
                MouseArea {
                    anchors.fill: parent
                    onDoubleClicked: r.seleccionarDesdeFila(index)
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: r.rows.length === 0
            text: 'Sin código para mostrar.'
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
        }
    }

    function focusSearch() {
        tiBuscar.input.forceActiveFocus()
        tiBuscar.input.selectAll()
    }

    function construir() {
        let rs = []
        let l2r = []
        if (!app.doc) { r.rows = []; r.lineToRow = []; return }
        if (r.modo === 0) {
            let lines = app.html.split('\n')
            for (let i = 0; i < lines.length; i++) {
                let t = lines[i].replace(/\r$/, '').replace(/\t/g, '    ')
                l2r.push(rs.length)
                if (t.length <= r.maxChunk) {
                    rs.push({ n: i, t: t })
                } else {
                    for (let k = 0; k < t.length; k += r.maxChunk) {
                        rs.push({ n: k === 0 ? i : -1, t: t.substr(k, r.maxChunk), line: i })
                    }
                }
            }
        } else {
            formatear(app.doc.root, rs)
        }
        r.rows = rs
        r.lineToRow = l2r
        r.selFrom = -1
        r.selTo = -1
        buscar()
    }

    function attrsStr(nd) {
        let s = ''
        for (let i = 0; i < nd.attrs.length; i++) {
            let a = nd.attrs[i]
            s += ' ' + a.name + (a.value !== '' ? '="' + a.value.replace(/"/g, '&quot;') + '"' : '')
        }
        return s
    }

    function formatear(root, rs) {
        function ind(d) { return new Array(Math.max(0, d) + 1).join('  ') }
        function push(t, node) {
            if (t.length <= r.maxChunk) {
                rs.push({ n: rs.length, t: t, node: node })
            } else {
                for (let k = 0; k < t.length; k += r.maxChunk) rs.push({ n: k === 0 ? rs.length : -1, t: t.substr(k, r.maxChunk), node: node })
            }
        }
        function walk(nd) {
            nd.fmtStart = rs.length
            if (nd.type === 'text') {
                if (nd.raw) {
                    let ls = nd.text.split('\n')
                    for (let i = 0; i < ls.length; i++) push(ind(nd.depth) + ls[i].trim(), nd)
                } else {
                    push(ind(nd.depth) + nd.text, nd)
                }
            } else if (nd.type === 'comment') {
                push(ind(nd.depth) + '<!-- ' + nd.text.replace(/\s+/g, ' ') + ' -->', nd)
            } else if (nd.type === 'doctype') {
                push(ind(nd.depth) + '<!' + nd.text + '>', nd)
            } else {
                let open = ind(nd.depth) + '<' + nd.tag + attrsStr(nd) + '>'
                if (HP.VOID_TAGS[nd.tag]) {
                    push(open, nd)
                } else if (nd.children.length === 0) {
                    push(open + '</' + nd.tag + '>', nd)
                } else if (nd.children.length === 1 && nd.children[0].type === 'text'
                           && !nd.children[0].raw && nd.children[0].text.length < 100) {
                    nd.children[0].fmtStart = rs.length
                    nd.children[0].fmtEnd = rs.length
                    push(open + nd.children[0].text + '</' + nd.tag + '>', nd)
                } else {
                    push(open, nd)
                    for (let i = 0; i < nd.children.length; i++) walk(nd.children[i])
                    push(ind(nd.depth) + '</' + nd.tag + '>', nd)
                }
            }
            nd.fmtEnd = rs.length - 1
        }
        for (let i = 0; i < root.children.length; i++) walk(root.children[i])
    }

    function textoFormateado() {
        let a = []
        for (let i = 0; i < r.rows.length; i++) a.push(r.rows[i].t)
        return a.join('\n')
    }

    function buscar() {
        let q = tiBuscar.text.toLowerCase()
        let m = []
        if (q !== '') {
            for (let i = 0; i < r.rows.length; i++) {
                if (r.rows[i].t.toLowerCase().indexOf(q) >= 0) m.push(i)
            }
        }
        r.matches = m
        r.matchIndex = m.length > 0 ? 0 : -1
        if (m.length > 0) lv.positionViewAtIndex(m[0], ListView.Center)
    }

    function siguiente(dir) {
        if (r.matches.length === 0) { buscar(); return }
        r.matchIndex = (r.matchIndex + dir + r.matches.length) % r.matches.length
        lv.positionViewAtIndex(r.matches[r.matchIndex], ListView.Center)
    }

    function rangoDeNodo(nd) {
        if (!nd || !app.doc) return [-1, -1]
        if (r.modo === 1) {
            if (nd.fmtStart === undefined) return [-1, -1]
            return [nd.fmtStart, nd.fmtEnd]
        }
        let l0 = HP.lineOf(app.doc.lineStarts, nd.start)
        let l1 = HP.lineOf(app.doc.lineStarts, Math.max(nd.start, nd.end - 1))
        let r0 = r.lineToRow[l0]
        let r1 = l1 + 1 < r.lineToRow.length ? r.lineToRow[l1 + 1] - 1 : r.rows.length - 1
        return [r0, r1]
    }

    function marcarSeleccion(posicionar) {
        let rg = rangoDeNodo(app.selNode)
        r.selFrom = rg[0]
        r.selTo = rg[1]
        if (posicionar && rg[0] >= 0) lv.positionViewAtIndex(rg[0], ListView.Beginning)
    }

    function goToNode(nd) {
        marcarSeleccion(true)
    }

    // Doble clic en una línea: selecciona el elemento más interno que la contiene
    function seleccionarDesdeFila(index) {
        if (!app.doc) return
        let row = r.rows[index]
        if (r.modo === 1) {
            if (row.node) app.selectNode(row.node, true)
            return
        }
        let line = row.n >= 0 ? row.n : row.line
        let pos = app.doc.lineStarts[line]
        let best = null
        for (let i = 0; i < app.doc.nodes.length; i++) {
            let nd = app.doc.nodes[i]
            if (nd.type !== 'element') continue
            if (nd.line === line) { best = nd; break }       // primer elemento que empieza en esa línea
            if (nd.line > line) break
            if (nd.start <= pos && nd.end > pos) best = nd    // el más interno que la contiene
        }
        if (best) app.selectNode(best, true)
    }
}
