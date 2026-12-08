// unikey-browser-inspector
// Inspector de páginas web para Unikey (Qt 5.14.2).
// Carga una página web y permite inspeccionar su código, su árbol DOM,
// sus elementos (enlaces, imágenes, scripts, estilos, meta, etc.) y los
// datos de la respuesta HTTP. No necesita QtWebEngine.
// Desarrollado para nextsigner.

import QtQuick 2.14
import QtQuick.Window 2.14
import Qt.labs.settings 1.1
import "HtmlParser.js" as HP
import "Videos.js" as VD

Window {
    id: app
    visible: true
    visibility: 'Maximized'
    width: Screen.width
    height: Screen.height
    title: 'Unikey Browser Inspector' + (pageTitle !== '' ? ' - ' + pageTitle : '')
    color: 'black'

    // Tamaño de letra grande, ajustable con Ctrl+ y Ctrl-
    property int fs: apps.fsMitad > 0 ? apps.fsMitad : Math.max(11, Math.round(Screen.height * 0.014))

    // Estado de la página cargada
    property string url: ''
    property string finalUrl: ''
    property string baseUrl: ''
    property string html: ''
    property string pageTitle: ''
    property int httpStatus: 0
    property string contentType: ''
    property string headersText: ''
    property string loadMethod: ''
    property int loadMs: 0
    property bool loading: false
    property string statusText: 'Escribí una dirección web y presioná Enter.'
    property var doc: null
    property var selNode: null
    property int docVersion: 0
    property int selVersion: 0
    property var hist: []
    property int histIndex: -1
    property int tab: 0
    property double t0: 0
    property var curlProc: null
    property string curlBuffer: ''
    property var videos: []          // URLs de video detectadas [{url, tipo, origen}]
    property bool cartelVideos: false
    property int mpvEstado: -1       // -1 sin probar, 0 no está instalado, 1 disponible
    property var mpvPendiente: null
    property var mpvLanzadas: ({})   // URLs ya lanzadas automáticamente en esta sesión

    Settings {
        id: apps
        category: 'unikey-browser-inspector'
        property int fsMitad: 0 // tamaño elegido con A-/A+ (0 = automático)
        property string lastUrl: 'https://example.com'
        property int lastTab: 0
        property string favoritos: ''
        property bool autoMpv: true      // lanzar mpv solo al detectar un video
        property string mpvPath: ''      // vacío = 'mpv' (o mpv/mpv.exe junto a unikey en Windows)
    }

    // ---------- Barra superior ----------
    Column {
        id: colTop
        width: parent.width - app.fs
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: app.fs * 0.5
        spacing: app.fs * 0.4

        Row {
            id: rowUrl
            spacing: app.fs * 0.3
            width: parent.width
            Boton {
                id: btnAtras
                text: '◀'
                enabledBtn: app.histIndex > 0
                Accessible.name: 'Atrás'
                onClicked: app.goBack()
            }
            Boton {
                id: btnAdelante
                text: '▶'
                enabledBtn: app.histIndex < app.hist.length - 1
                Accessible.name: 'Adelante'
                onClicked: app.goForward()
            }
            Boton {
                text: app.loading ? '✕' : '⟳'
                Accessible.name: app.loading ? 'Detener' : 'Recargar'
                onClicked: app.loading ? app.stopLoading() : app.reload()
            }
            Campo {
                id: tiUrl
                width: rowUrl.width - x - btnIr.width - btnExt.width - rowUrl.spacing * 2
                placeholder: 'https://...'
                text: apps.lastUrl
                onAccepted: app.loadUrl(text, true)
            }
            Boton {
                id: btnIr
                text: 'Ir'
                onClicked: app.loadUrl(tiUrl.text, true)
            }
            Boton {
                id: btnExt
                text: 'Abrir afuera'
                Accessible.name: 'Abrir en el navegador del sistema'
                enabledBtn: app.finalUrl !== ''
                onClicked: Qt.openUrlExternally(app.finalUrl)
            }
        }

        Row {
            id: rowTabs
            spacing: app.fs * 0.3
            Repeater {
                model: ['Vista', 'Código', 'DOM', 'Elementos', 'Info']
                Boton {
                    text: modelData
                    selected: app.tab === index
                    onClicked: app.setTab(index)
                }
            }
            Item { width: app.fs; height: 1 }
            Boton { text: 'A-'; Accessible.name: 'Achicar letra'; onClicked: app.setFs(app.fs - 1) }
            Boton { text: 'A+'; Accessible.name: 'Agrandar letra'; onClicked: app.setFs(app.fs + 1) }
            Boton {
                text: '🎬 Videos (' + app.videos.length + ')'
                visible: app.videos.length > 0
                selected: app.cartelVideos
                Accessible.name: 'Mostrar URLs de video detectadas'
                onClicked: app.cartelVideos = !app.cartelVideos
            }
            Boton {
                text: apps.autoMpv ? 'mpv auto: SÍ' : 'mpv auto: NO'
                selected: apps.autoMpv
                Accessible.name: 'Reproducir automáticamente con mpv los videos detectados'
                onClicked: apps.autoMpv = !apps.autoMpv
            }
            Boton {
                text: 'Guardar HTML'
                enabledBtn: app.html !== ''
                onClicked: app.saveHtml()
            }
        }
    }

    // ---------- Contenido ----------
    Item {
        id: xContent
        anchors.top: colTop.bottom
        anchors.topMargin: app.fs * 0.4
        anchors.bottom: barraEstado.top
        anchors.bottomMargin: app.fs * 0.3
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: app.fs * 0.5
        anchors.rightMargin: app.fs * 0.5

        VistaPage { id: vistaPage; anchors.fill: parent; visible: app.tab === 0 }
        CodigoPage { id: codigoPage; anchors.fill: parent; visible: app.tab === 1 }
        DomPage { id: domPage; anchors.fill: parent; visible: app.tab === 2 }
        ElementosPage { id: elementosPage; anchors.fill: parent; visible: app.tab === 3 }
        InfoPage { id: infoPage; anchors.fill: parent; visible: app.tab === 4 }

        CartelVideos {
            id: cartelVideos
            z: 100
            width: parent.width
            anchors.top: parent.top
            videos: app.videos
            visible: app.cartelVideos && app.videos.length > 0
            onCerrar: app.cartelVideos = false
        }
    }

    // ---------- Barra de estado ----------
    Rectangle {
        id: barraEstado
        width: parent.width
        height: txtEstado.contentHeight + app.fs * 0.6
        anchors.bottom: parent.bottom
        color: 'black'
        border.color: 'white'
        border.width: 2
        Text {
            id: txtEstado
            anchors.verticalCenter: parent.verticalCenter
            x: app.fs * 0.5
            width: parent.width - app.fs
            text: (app.loading ? '⏳ ' : '') + app.statusText
            font.pixelSize: app.fs * 0.85
            font.bold: true
            color: 'white'
            elide: Text.ElideRight
            Accessible.role: Accessible.StatusBar
            Accessible.name: text
        }
    }

    Timer {
        id: tTimeout
        interval: 25000
        onTriggered: {
            if (app.loading && xhrActive) {
                app.log('Tiempo agotado con XMLHttpRequest. Probando con curl...')
                xhrActive = false
                if (currentXhr) currentXhr.abort()
                app.loadWithCurl(app.url)
            }
        }
        property bool xhrActive: false
        property var currentXhr: null
    }

    // ---------- Atajos ----------
    Shortcut { sequence: 'Ctrl+L'; onActivated: { tiUrl.input.forceActiveFocus(); tiUrl.input.selectAll() } }
    Shortcut { sequence: 'F5'; onActivated: app.reload() }
    Shortcut { sequence: 'Alt+Left'; onActivated: app.goBack() }
    Shortcut { sequence: 'Alt+Right'; onActivated: app.goForward() }
    Shortcut { sequence: 'Ctrl++'; onActivated: app.setFs(app.fs + 1) }
    Shortcut { sequence: 'Ctrl+='; onActivated: app.setFs(app.fs + 1) }
    Shortcut { sequence: 'Ctrl+-'; onActivated: app.setFs(app.fs - 1) }
    Shortcut { sequence: 'Ctrl+1'; onActivated: app.setTab(0) }
    Shortcut { sequence: 'Ctrl+2'; onActivated: app.setTab(1) }
    Shortcut { sequence: 'Ctrl+3'; onActivated: app.setTab(2) }
    Shortcut { sequence: 'Ctrl+4'; onActivated: app.setTab(3) }
    Shortcut { sequence: 'Ctrl+5'; onActivated: app.setTab(4) }
    Shortcut { sequence: 'Ctrl+F'; onActivated: app.focusSearch() }
    Shortcut { sequence: 'Ctrl+S'; onActivated: app.saveHtml() }
    Shortcut {
        sequence: 'Esc'
        onActivated: {
            // Si se está escribiendo en un campo, Esc limpia el campo o le quita el foco
            let f = app.activeFocusItem
            if (f && f.hasOwnProperty('selectByMouse') && f.hasOwnProperty('cursorPosition')) {
                if (f.text !== '') f.text = ''
                else f.focus = false
                return
            }
            if (app.loading) { app.stopLoading(); return }
            if (app.cartelVideos) { app.cartelVideos = false; return }
            app.salir()
        }
    }

    Component.onCompleted: {
        app.tab = apps.lastTab
        let argUrl = ''
        let args = Qt.application.arguments
        for (let i = 0; i < args.length; i++) {
            if (args[i].indexOf('-url=') === 0) argUrl = args[i].substring(5)
        }
        tiUrl.input.forceActiveFocus()
        tiUrl.input.selectAll()
        if (argUrl !== '') {
            tiUrl.text = argUrl
            loadUrl(argUrl, true)
        }
    }

    // ================= Funciones =================

    function log(s) {
        console.log('[browser-inspector] ' + s)
        try { if (typeof u !== 'undefined' && u) u.log('[browser-inspector] ' + s) } catch (e) {}
    }

    function salir() {
        try {
            if (typeof u !== 'undefined' && u && typeof presetAppName !== 'undefined'
                    && u.getProperty('from' + presetAppName)) {
                app.close()
                return
            }
        } catch (e) {}
        Qt.quit()
    }

    function setFs(v) {
        v = Math.max(8, Math.min(80, v))
        apps.fsMitad = v
    }

    function setTab(i) {
        app.tab = i
        apps.lastTab = i
    }

    function focusSearch() {
        if (app.tab === 1) codigoPage.focusSearch()
        else if (app.tab === 2) domPage.focusSearch()
        else if (app.tab === 3) elementosPage.focusSearch()
    }

    function normalizeUrl(s) {
        s = (s || '').trim()
        if (s === '') return ''
        if (/^[a-zA-Z]:[\\\/]/.test(s)) return 'file:///' + s.replace(/\\/g, '/')
        if (s.charAt(0) === '/') return 'file://' + s
        if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(s)) return s
        if (s.indexOf(' ') >= 0 || s.indexOf('.') < 0) {
            return 'https://duckduckgo.com/html/?q=' + encodeURIComponent(s)
        }
        return 'https://' + s
    }

    function loadUrl(s, addToHistory) {
        let nu = normalizeUrl(s)
        if (nu === '') return
        if (addToHistory) {
            let h = app.hist.slice(0, app.histIndex + 1)
            if (h.length === 0 || h[h.length - 1] !== nu) h.push(nu)
            app.hist = h
            app.histIndex = h.length - 1
        }
        tiUrl.text = nu
        apps.lastUrl = nu
        fetch(nu)
    }

    function goBack() {
        if (app.histIndex <= 0) return
        app.histIndex--
        let h = app.hist
        app.hist = []
        app.hist = h
        loadUrl(app.hist[app.histIndex], false)
    }

    function goForward() {
        if (app.histIndex >= app.hist.length - 1) return
        app.histIndex++
        let h = app.hist
        app.hist = []
        app.hist = h
        loadUrl(app.hist[app.histIndex], false)
    }

    function reload() {
        if (app.url !== '') fetch(app.url)
        else loadUrl(tiUrl.text, true)
    }

    function stopLoading() {
        tTimeout.stop()
        tTimeout.xhrActive = false
        if (tTimeout.currentXhr) {
            try { tTimeout.currentXhr.abort() } catch (e) {}
            tTimeout.currentXhr = null
        }
        if (app.curlProc) {
            try { app.curlProc.upkill() } catch (e) {}
            try { app.curlProc.destroy() } catch (e) {}
            app.curlProc = null
        }
        app.loading = false
        app.statusText = 'Carga detenida.'
    }

    function fetch(nu) {
        stopLoading()
        app.url = nu
        app.videos = []
        app.cartelVideos = false
        app.loading = true
        app.t0 = Date.now()
        app.statusText = 'Cargando ' + nu + ' ...'
        log('Cargando ' + nu)

        // Archivo local
        if (nu.indexOf('file:') === 0) {
            let path = decodeURIComponent(nu.replace(/^file:\/\/\/?/, Qt.platform.os === 'windows' ? '' : '/'))
            let data = ''
            try {
                if (typeof u !== 'undefined' && u && u.fileExist(path)) data = u.getFile(path)
            } catch (e) {}
            if (data === '') {
                loadWithXhr(nu)
                return
            }
            onLoaded(data, nu, 200, 'Archivo local: ' + path, 'text/html (archivo)', 'archivo local')
            return
        }
        loadWithXhr(nu)
    }

    function loadWithXhr(nu) {
        let xhr = new XMLHttpRequest()
        tTimeout.currentXhr = xhr
        tTimeout.xhrActive = true
        tTimeout.restart()
        xhr.onreadystatechange = function () {
            if (xhr.readyState === XMLHttpRequest.HEADERS_RECEIVED) {
                app.statusText = 'Recibiendo datos de ' + nu + ' ...'
            }
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (tTimeout.currentXhr !== xhr || !tTimeout.xhrActive) return
            tTimeout.stop()
            tTimeout.xhrActive = false
            tTimeout.currentXhr = null
            if (xhr.status === 0 || (xhr.responseText === '' && xhr.status >= 300)) {
                log('XMLHttpRequest falló (status ' + xhr.status + '). Probando con curl...')
                loadWithCurl(nu)
                return
            }
            onLoaded(xhr.responseText, nu, xhr.status, xhr.getAllResponseHeaders(),
                     xhr.getResponseHeader('Content-Type') || '', 'XMLHttpRequest (Qt)')
        }
        try {
            xhr.open('GET', nu)
            xhr.setRequestHeader('Accept', 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8')
            xhr.setRequestHeader('Accept-Language', 'es-AR,es;q=0.9,en;q=0.8')
            xhr.send()
        } catch (e) {
            log('Error en XMLHttpRequest: ' + e)
            tTimeout.stop()
            tTimeout.xhrActive = false
            loadWithCurl(nu)
        }
    }

    function getCurlPath() {
        if (Qt.platform.os === 'windows') {
            try {
                let p = u.getPath(1) + '/curl-8.14.1_2-win64-mingw/bin/curl.exe'
                if (u.fileExist(p)) return p
            } catch (e) {}
            return 'curl.exe'
        }
        return 'curl'
    }

    function loadWithCurl(nu) {
        app.statusText = 'Cargando con curl: ' + nu + ' ...'
        app.curlBuffer = ''
        let code = 'import QtQuick 2.14\n'
        code += 'import unik.UnikQProcess 1.0\n'
        code += 'UnikQProcess {\n'
        code += '  id: proc\n'
        code += '  onLogDataChanged: app.curlBuffer += logData\n'
        code += '  onFinished: app.onCurlFinished(proc)\n'
        code += '  onErrorOccurred: app.onCurlError(proc, error)\n'
        code += '}\n'
        let proc = null
        try {
            proc = Qt.createQmlObject(code, app, 'curl-proc')
        } catch (e) {
            log('No se pudo crear UnikQProcess: ' + e)
        }
        if (!proc) {
            onLoadError('No se pudo cargar la página. XMLHttpRequest falló y curl no está disponible.')
            return
        }
        app.curlProc = proc
        app.loadMethod = 'curl'
        let args = ['-s', '-L', '--compressed', '--max-time', '40',
                    '-A', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36 UnikeyInspector',
                    '-H', 'Accept-Language: es-AR,es;q=0.9,en;q=0.8',
                    '-D', '-', nu]
        proc.run(getCurlPath(), args, false)
    }

    function onCurlFinished(proc) {
        if (proc !== app.curlProc) return
        app.curlProc = null
        let out = app.curlBuffer
        app.curlBuffer = ''
        try { proc.destroy(100) } catch (e) {}
        if (out === '') {
            onLoadError('No se pudo cargar la página (sin respuesta). Revisá la dirección o tu conexión.')
            return
        }
        // Separar encabezados (uno por cada redirección) del cuerpo
        let headers = ''
        let status = 0
        let ctype = ''
        let finalU = app.url
        while (/^HTTP\/[\d.]+\s+\d+/.test(out)) {
            let sep = out.indexOf('\r\n\r\n')
            let sepLen = 4
            if (sep < 0) { sep = out.indexOf('\n\n'); sepLen = 2 }
            if (sep < 0) break
            let block = out.substring(0, sep)
            out = out.substring(sep + sepLen)
            headers = block
            let m = /^HTTP\/[\d.]+\s+(\d+)/.exec(block)
            if (m) status = parseInt(m[1])
            let loc = /\r?\nlocation:\s*([^\r\n]+)/i.exec(block)
            if (loc && status >= 300 && status < 400) finalU = HP.resolveUrl(finalU, loc[1].trim())
        }
        let ct = /\r?\ncontent-type:\s*([^\r\n]+)/i.exec('\n' + headers)
        if (ct) ctype = ct[1].trim()
        onLoaded(out, finalU, status, headers, ctype, 'curl')
    }

    function onCurlError(proc, error) {
        // 0 = FailedToStart (curl no encontrado)
        if (proc !== app.curlProc || error !== 0) return
        app.curlProc = null
        try { proc.destroy(100) } catch (e) {}
        onLoadError('No se pudo cargar la página: XMLHttpRequest falló y no se encontró curl (' + getCurlPath() + ').')
    }

    function onLoadError(msg) {
        app.loading = false
        app.statusText = '❌ ' + msg
        log(msg)
    }

    function onLoaded(data, finalU, status, headers, ctype, method) {
        app.loadMs = Date.now() - app.t0
        app.html = data
        app.finalUrl = finalU
        app.httpStatus = status
        app.headersText = headers
        app.contentType = ctype
        app.loadMethod = method
        app.statusText = 'Analizando el HTML (' + formatBytes(data.length) + ') ...'
        tAnalizar.restart()
    }

    Timer {
        id: tAnalizar
        interval: 30
        onTriggered: app.analizar()
    }

    function analizar() {
        let t = Date.now()
        let d = null
        try {
            d = HP.parse(app.html)
        } catch (e) {
            onLoadError('Error al analizar el HTML: ' + e)
            return
        }
        // <base href="...">
        let base = app.finalUrl
        let bases = HP.findAll(d.nodes, ['base'])
        if (bases.length > 0 && HP.attr(bases[0], 'href') !== '') {
            base = HP.resolveUrl(app.finalUrl, HP.attr(bases[0], 'href'))
        }
        app.baseUrl = base
        let titles = HP.findAll(d.nodes, ['title'])
        app.pageTitle = titles.length > 0 ? HP.innerText(titles[0], 200).trim() : ''
        app.selNode = null
        app.doc = d
        app.docVersion++
        // Detección de URLs de video (m3u8, mpd, mp4...)
        let vids = []
        try { vids = VD.detectar(app.html, d.nodes, base) } catch (e) { log('Error detectando videos: ' + e) }
        app.videos = vids
        app.cartelVideos = vids.length > 0
        if (vids.length > 0) log(vids.length + ' URL(s) de video detectadas')
        if (apps.autoMpv) autoReproducir(vids)
        app.loading = false
        let nEl = 0
        for (let i = 0; i < d.nodes.length; i++) if (d.nodes[i].type === 'element') nEl++
        app.statusText = (app.httpStatus > 0 ? 'HTTP ' + app.httpStatus + ' · ' : '')
                + formatBytes(app.html.length) + ' · ' + nEl + ' elementos · '
                + app.loadMs + ' ms de carga + ' + (Date.now() - t) + ' ms de análisis · '
                + app.loadMethod + (app.videos.length > 0 ? ' · 🎬 ' + app.videos.length + ' video(s)' : '') + (app.pageTitle !== '' ? ' · ' + app.pageTitle : '')
        log('Página cargada: ' + app.finalUrl + ' (' + nEl + ' elementos)')
    }

    // Selecciona un nodo desde cualquier vista y lo muestra en el árbol DOM
    function selectNode(node, goToDom) {
        if (!node) return
        app.selNode = node
        app.selVersion++
        if (domPage.flat.indexOf(node) < 0) {
            HP.reveal(node)
            domPage.refreshTree(true)
        } else {
            domPage.posicionar(node)
        }
        if (goToDom) setTab(2)
    }

    function showInCode(node) {
        if (!node) return
        app.selNode = node
        app.selVersion++
        setTab(1)
        codigoPage.goToNode(node)
    }

    function formatBytes(n) {
        if (n < 1024) return n + ' B'
        if (n < 1024 * 1024) return (n / 1024).toFixed(1) + ' KB'
        return (n / 1024 / 1024).toFixed(2) + ' MB'
    }

    // ---------- mpv ----------
    function mpvCmd() {
        if (apps.mpvPath !== '') return apps.mpvPath
        if (Qt.platform.os === 'windows') {
            try {
                let p = u.getPath(1) + '/mpv/mpv.exe'
                if (u.fileExist(p)) return p
            } catch (e) {}
            return 'mpv.exe'
        }
        return 'mpv'
    }

    function crearProceso(handlers) {
        let code = 'import QtQuick 2.14\nimport unik.UnikQProcess 1.0\nUnikQProcess { id: p\n' + handlers + '\n}\n'
        try {
            return Qt.createQmlObject(code, app, 'mpv-proc')
        } catch (e) {
            log('No se pudo crear UnikQProcess: ' + e)
            return null
        }
    }

    // Reproduce automáticamente la mejor fuente detectada (una sola por página)
    function autoReproducir(vids) {
        for (let i = 0; i < vids.length; i++) {
            let v = vids[i]
            if (!VD.reproducible(v) || /iframe/.test(v.tipo)) continue
            if (app.mpvLanzadas[v.url]) return
            app.mpvLanzadas[v.url] = true
            reproducirMpv(v)
            return
        }
    }

    function reproducirMpv(v) {
        if (!v || !VD.reproducible(v)) return
        if (app.mpvEstado === 0) {
            app.statusText = '❌ No se encontró mpv (' + mpvCmd() + '). En GNU/Linux: sudo apt install mpv'
            return
        }
        if (app.mpvEstado === -1) {
            // Primero se comprueba que mpv exista (mpv --version)
            app.mpvPendiente = v
            let pr = crearProceso('onFinished: app.mpvProbado(p, exitCode === 0)\nonErrorOccurred: app.mpvProbado(p, false)')
            if (!pr) { app.statusText = '❌ UnikQProcess no está disponible.'; return }
            pr.run(mpvCmd(), ['--version'], false)
            return
        }
        lanzarMpv(v)
    }

    function mpvProbado(pr, ok) {
        if (app.mpvEstado !== -1) return
        app.mpvEstado = ok ? 1 : 0
        try { pr.destroy(500) } catch (e) {}
        let v = app.mpvPendiente
        app.mpvPendiente = null
        if (v) reproducirMpv(v)
    }

    function lanzarMpv(v) {
        let args = ['--force-window=immediate',
                    '--title=Unikey · ' + v.tipo + ' · ' + v.url,
                    '--user-agent=Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36']
        if (/^https?:/.test(app.finalUrl)) args.push('--referrer=' + app.finalUrl)
        args.push(v.url)
        let pr = crearProceso('')
        if (!pr) { app.statusText = '❌ UnikQProcess no está disponible.'; return }
        pr.run(mpvCmd(), args, true)   // desacoplado: mpv sigue aunque se cierre el inspector
        pr.destroy(2000)
        app.statusText = '▶ Reproduciendo con mpv: ' + v.url
        log('mpv ' + args.join(' '))
    }

    function copy(s) {
        try {
            if (typeof clipboard !== 'undefined' && clipboard) {
                clipboard.setText(s)
                app.statusText = 'Copiado al portapapeles (' + s.length + ' caracteres).'
                return
            }
        } catch (e) {}
        app.statusText = 'El portapapeles no está disponible.'
    }

    function saveHtml() {
        if (app.html === '') return
        try {
            let folder = u.getPath(3) + '/unikey-browser-inspector'
            if (!u.folderExist(folder)) u.mkdir(folder)
            let name = app.finalUrl.replace(/^[a-z]+:\/\//i, '').replace(/[^a-zA-Z0-9._-]+/g, '_').substr(0, 80)
            if (name === '') name = 'pagina'
            let d = new Date()
            let stamp = d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate() + '_' +
                    d.getHours() + '-' + d.getMinutes() + '-' + d.getSeconds()
            let fp = folder + '/' + name + '_' + stamp + '.html'
            u.setFile(fp, app.html)
            app.statusText = 'HTML guardado en ' + fp
            log('HTML guardado en ' + fp)
        } catch (e) {
            app.statusText = 'No se pudo guardar el HTML: ' + e
        }
    }
}
