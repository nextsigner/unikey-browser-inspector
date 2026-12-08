import QtQuick 2.14
import "HtmlParser.js" as HP

// Listas de elementos de la página agrupados por tipo.
Item {
    id: r
    property int cat: 0
    property var cats: ['Enlaces', 'Imágenes', 'Scripts', 'Estilos', 'Meta', 'Títulos', 'Formularios', 'Medios']
    property var counts: [0, 0, 0, 0, 0, 0, 0, 0]
    property var all: [[], [], [], [], [], [], [], []]
    property var items: []

    Connections {
        target: app
        onDocVersionChanged: r.construir()
    }

    Flow {
        id: flowCats
        width: parent.width
        spacing: app.fs * 0.3
        Repeater {
            model: r.cats.length
            Boton {
                text: r.cats[index] + ' (' + r.counts[index] + ')'
                selected: r.cat === index
                onClicked: { r.cat = index; r.filtrar() }
            }
        }
    }
    Row {
        id: rowFiltro
        anchors.top: flowCats.bottom
        anchors.topMargin: app.fs * 0.3
        spacing: app.fs * 0.3
        Campo {
            id: tiFiltro
            width: app.fs * 16
            placeholder: 'Filtrar esta lista'
            onTextChanged: r.filtrar()
        }
        Boton {
            text: 'Copiar lista'
            enabledBtn: r.items.length > 0
            onClicked: {
                let a = []
                for (let i = 0; i < r.items.length; i++) a.push(r.items[i].titulo + (r.items[i].url ? '\t' + r.items[i].url : ''))
                app.copy(a.join('\n'))
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: r.items.length + ' elemento(s)'
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
        }
    }

    Rectangle {
        anchors.top: rowFiltro.bottom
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
            anchors.margins: app.fs * 0.3
            model: r.items.length
            clip: true
            spacing: app.fs * 0.3
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: dItem
                property var it: r.items[index]
                width: lv.width - app.fs * 0.4
                height: Math.max(colItem.height, img.visible ? img.height : 0) + app.fs * 0.6
                color: 'black'
                border.color: '#aaa'
                border.width: 1
                radius: app.fs * 0.2
                Accessible.role: Accessible.ListItem
                Accessible.name: it ? it.titulo : ''
                Image {
                    id: img
                    visible: r.cat === 1 && dItem.it && dItem.it.url !== ''
                    source: visible ? dItem.it.url : ''
                    x: app.fs * 0.3
                    anchors.verticalCenter: parent.verticalCenter
                    width: visible ? app.fs * 5 : 0
                    height: width
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.width: 256
                    sourceSize.height: 256
                    Rectangle { anchors.fill: parent; color: 'transparent'; border.color: 'white'; border.width: 1 }
                }
                Column {
                    id: colItem
                    x: img.x + img.width + app.fs * 0.4
                    width: parent.width - x - app.fs * 0.3
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: app.fs * 0.2
                    Text {
                        width: parent.width
                        text: dItem.it ? dItem.it.titulo : ''
                        textFormat: Text.PlainText
                        font.pixelSize: app.fs
                        font.bold: true
                        color: 'white'
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text !== ''
                        text: dItem.it ? dItem.it.sub : ''
                        textFormat: Text.PlainText
                        font.pixelSize: app.fs * 0.75
                        font.bold: true
                        color: '#cccccc'
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                    Flow {
                        width: parent.width
                        spacing: app.fs * 0.3
                        Boton {
                            fs: app.fs * 0.8
                            text: 'Inspeccionar URL'
                            visible: dItem.it && dItem.it.url !== '' && /^https?:|^file:/.test(dItem.it.url)
                            onClicked: app.loadUrl(dItem.it.url, true)
                        }
                        Boton {
                            fs: app.fs * 0.8
                            text: 'Ver en DOM'
                            onClicked: app.selectNode(dItem.it.node, true)
                        }
                        Boton {
                            fs: app.fs * 0.8
                            text: 'Ver en código'
                            onClicked: app.showInCode(dItem.it.node)
                        }
                        Boton {
                            fs: app.fs * 0.8
                            text: 'Copiar URL'
                            visible: dItem.it && dItem.it.url !== ''
                            onClicked: app.copy(dItem.it.url)
                        }
                        Boton {
                            fs: app.fs * 0.8
                            text: 'Abrir afuera'
                            visible: dItem.it && dItem.it.url !== '' && /^https?:/.test(dItem.it.url)
                            onClicked: Qt.openUrlExternally(dItem.it.url)
                        }
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: r.items.length === 0
            text: app.doc ? 'No hay elementos de este tipo.' : 'Cargá una página para ver sus elementos.'
            font.pixelSize: app.fs
            font.bold: true
            color: 'white'
        }
    }

    function focusSearch() {
        tiFiltro.input.forceActiveFocus()
        tiFiltro.input.selectAll()
    }

    function u2(v) {
        if (!v) return ''
        v = v.trim()
        if (v === '' || v.indexOf('javascript:') === 0) return ''
        if (v.indexOf('data:') === 0) return v
        return HP.resolveUrl(app.baseUrl, v)
    }

    function construir() {
        let a = [[], [], [], [], [], [], [], []]
        if (app.doc) {
            let ns = app.doc.nodes
            for (let i = 0; i < ns.length; i++) {
                let nd = ns[i]
                if (nd.type !== 'element') continue
                let t = nd.tag
                if (t === 'a' && HP.hasAttr(nd, 'href')) {
                    let tx = HP.innerText(nd, 200).trim()
                    if (tx === '') tx = HP.attr(nd, 'title') || HP.attr(nd, 'aria-label') || '(sin texto)'
                    a[0].push({ titulo: tx, sub: u2(HP.attr(nd, 'href')), url: u2(HP.attr(nd, 'href')), node: nd })
                } else if (t === 'img' || (t === 'source' && nd.parent && nd.parent.tag === 'picture')) {
                    let src = HP.attr(nd, 'src') || HP.attr(nd, 'data-src') || (HP.attr(nd, 'srcset').split(/[\s,]+/)[0] || '')
                    let alt = HP.attr(nd, 'alt')
                    let dim = (HP.attr(nd, 'width') ? HP.attr(nd, 'width') + '×' + HP.attr(nd, 'height') + ' · ' : '')
                    a[1].push({ titulo: alt !== '' ? alt : '(imagen sin texto alternativo)', sub: dim + u2(src), url: u2(src), node: nd })
                } else if (t === 'script') {
                    let s = HP.attr(nd, 'src')
                    if (s !== '') {
                        a[2].push({ titulo: 'Script externo' + (HP.attr(nd, 'type') ? ' (' + HP.attr(nd, 'type') + ')' : ''), sub: u2(s), url: u2(s), node: nd })
                    } else {
                        let code = nd.children.length > 0 ? nd.children[0].text : ''
                        a[2].push({ titulo: 'Script en línea (' + code.length + ' caracteres)' + (HP.attr(nd, 'type') ? ' · ' + HP.attr(nd, 'type') : ''),
                                    sub: code.substr(0, 200).replace(/\s+/g, ' '), url: '', node: nd })
                    }
                } else if (t === 'link') {
                    let rel = HP.attr(nd, 'rel')
                    let h = HP.attr(nd, 'href')
                    if (/stylesheet/i.test(rel)) a[3].push({ titulo: 'Hoja de estilos', sub: u2(h), url: u2(h), node: nd })
                    else a[4].push({ titulo: 'link rel="' + rel + '"', sub: u2(h), url: u2(h), node: nd })
                } else if (t === 'style') {
                    let css = nd.children.length > 0 ? nd.children[0].text : ''
                    a[3].push({ titulo: 'Estilo en línea (' + css.length + ' caracteres)', sub: css.substr(0, 200).replace(/\s+/g, ' '), url: '', node: nd })
                } else if (t === 'meta') {
                    let name = HP.attr(nd, 'name') || HP.attr(nd, 'property') || HP.attr(nd, 'http-equiv') || (HP.hasAttr(nd, 'charset') ? 'charset' : 'meta')
                    let content = HP.attr(nd, 'content') || HP.attr(nd, 'charset')
                    a[4].push({ titulo: name, sub: content, url: '', node: nd })
                } else if (/^h[1-6]$/.test(t)) {
                    a[5].push({ titulo: t.toUpperCase() + ': ' + HP.innerText(nd, 300).trim(), sub: '', url: '', node: nd })
                } else if (t === 'form') {
                    let act = HP.attr(nd, 'action')
                    a[6].push({ titulo: 'Formulario ' + (HP.attr(nd, 'method') || 'GET').toUpperCase() + (HP.attr(nd, 'id') ? ' #' + HP.attr(nd, 'id') : ''), sub: act ? u2(act) : '(misma página)', url: act ? u2(act) : '', node: nd })
                } else if (t === 'input' || t === 'select' || t === 'textarea' || t === 'button') {
                    let desc = t + (HP.attr(nd, 'type') ? '[' + HP.attr(nd, 'type') + ']' : '')
                    let nm = HP.attr(nd, 'name') || HP.attr(nd, 'id')
                    let extra = HP.attr(nd, 'placeholder') || HP.attr(nd, 'value') || (t === 'button' ? HP.innerText(nd, 100) : '')
                    a[6].push({ titulo: '   ' + desc + (nm ? '  ' + nm : ''), sub: extra, url: '', node: nd })
                } else if (t === 'iframe' || t === 'video' || t === 'audio' || t === 'embed' || t === 'object' || (t === 'source' && nd.parent && nd.parent.tag !== 'picture')) {
                    let s2 = HP.attr(nd, 'src') || HP.attr(nd, 'data')
                    a[7].push({ titulo: t + (HP.attr(nd, 'title') ? ': ' + HP.attr(nd, 'title') : ''), sub: u2(s2), url: u2(s2), node: nd })
                }
            }
        }
        r.all = a
        let c = []
        for (let k = 0; k < a.length; k++) c.push(a[k].length)
        r.counts = c
        filtrar()
    }

    function filtrar() {
        let list = r.all[r.cat] || []
        let q = tiFiltro.text.toLowerCase().trim()
        if (q !== '') {
            list = list.filter(function (it) {
                return it.titulo.toLowerCase().indexOf(q) >= 0 || (it.sub && it.sub.toLowerCase().indexOf(q) >= 0)
            })
        }
        r.items = list
        lv.contentY = 0
    }
}
