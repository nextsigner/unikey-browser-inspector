import QtQuick 2.14
import "HtmlParser.js" as HP

// Resumen de la página: respuesta HTTP, encabezados, metadatos y estadísticas de etiquetas.
Item {
    id: r
    property string info: ''

    Connections {
        target: app
        onDocVersionChanged: r.construir()
    }

    Row {
        id: rowTools
        spacing: app.fs * 0.3
        Boton { text: 'Copiar informe'; enabledBtn: r.info !== ''; onClicked: app.copy(r.info) }
    }

    Rectangle {
        anchors.top: rowTools.bottom
        anchors.topMargin: app.fs * 0.4
        anchors.bottom: parent.bottom
        width: parent.width
        color: 'black'
        border.color: 'white'
        border.width: 2
        clip: true
        Flickable {
            id: flk
            anchors.fill: parent
            anchors.margins: app.fs * 0.5
            contentHeight: txt.contentHeight + app.fs
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Text {
                id: txt
                width: flk.width
                text: r.info !== '' ? r.info : 'Cargá una página para ver su información.'
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                font.pixelSize: app.fs * 0.9
                font.bold: true
                color: 'white'
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    function meta(name) {
        let ms = HP.findAll(app.doc.nodes, ['meta'])
        for (let i = 0; i < ms.length; i++) {
            let n = HP.attr(ms[i], 'name') || HP.attr(ms[i], 'property')
            if (n.toLowerCase() === name) return HP.attr(ms[i], 'content')
        }
        return ''
    }

    function construir() {
        if (!app.doc) { r.info = ''; return }
        let d = app.doc
        let s = ''
        s += 'RESPUESTA\n'
        s += 'Dirección pedida: ' + app.url + '\n'
        s += 'Dirección final: ' + app.finalUrl + '\n'
        if (app.baseUrl !== app.finalUrl) s += 'Base (<base href>): ' + app.baseUrl + '\n'
        s += 'Estado HTTP: ' + (app.httpStatus > 0 ? app.httpStatus : 'desconocido') + '\n'
        s += 'Tipo de contenido: ' + (app.contentType || 'desconocido') + '\n'
        s += 'Tamaño: ' + app.formatBytes(app.html.length) + ' (' + app.html.length + ' caracteres, ' + d.lineStarts.length + ' líneas)\n'
        s += 'Tiempo de carga: ' + app.loadMs + ' ms\n'
        s += 'Método de carga: ' + app.loadMethod + '\n\n'

        s += 'DOCUMENTO\n'
        s += 'Título: ' + (app.pageTitle || '(sin título)') + '\n'
        let htmls = HP.findAll(d.nodes, ['html'])
        if (htmls.length > 0 && HP.attr(htmls[0], 'lang')) s += 'Idioma: ' + HP.attr(htmls[0], 'lang') + '\n'
        let ms = HP.findAll(d.nodes, ['meta'])
        for (let i = 0; i < ms.length; i++) {
            if (HP.hasAttr(ms[i], 'charset')) s += 'Codificación: ' + HP.attr(ms[i], 'charset') + '\n'
        }
        let desc = meta('description') || meta('og:description')
        if (desc) s += 'Descripción: ' + desc + '\n'
        let kw = meta('keywords')
        if (kw) s += 'Palabras clave: ' + kw + '\n'
        let vp = meta('viewport')
        if (vp) s += 'Viewport: ' + vp + '\n'
        let gen = meta('generator')
        if (gen) s += 'Generador: ' + gen + '\n'
        let doctypes = d.nodes.filter(function (n) { return n.type === 'doctype' })
        s += 'Doctype: ' + (doctypes.length > 0 ? doctypes[0].text : '(no tiene)') + '\n\n'

        // Estadísticas
        let counts = {}
        let nEl = 0, nText = 0, nCom = 0, maxDepth = 0
        for (let j = 0; j < d.nodes.length; j++) {
            let nd = d.nodes[j]
            if (nd.depth > maxDepth) maxDepth = nd.depth
            if (nd.type === 'element') { nEl++; counts[nd.tag] = (counts[nd.tag] || 0) + 1 }
            else if (nd.type === 'text') nText++
            else if (nd.type === 'comment') nCom++
        }
        s += 'ESTADÍSTICAS\n'
        s += 'Elementos: ' + nEl + ' · Nodos de texto: ' + nText + ' · Comentarios: ' + nCom + ' · Profundidad máxima: ' + (maxDepth + 1) + '\n'
        let imgs = HP.findAll(d.nodes, ['img'])
        let sinAlt = imgs.filter(function (n) { return !HP.hasAttr(n, 'alt') }).length
        s += 'Imágenes sin texto alternativo (alt): ' + sinAlt + ' de ' + imgs.length + '\n'
        let tags = Object.keys(counts).sort(function (a, b) { return counts[b] - counts[a] })
        s += '\nEtiquetas más usadas:\n'
        for (let k = 0; k < Math.min(30, tags.length); k++) s += '  <' + tags[k] + '>  ' + counts[tags[k]] + '\n'

        s += '\nENCABEZADOS HTTP\n'
        s += (app.headersText || '(no disponibles)').replace(/\r/g, '') + '\n'
        r.info = s
        flk.contentY = 0
    }
}
