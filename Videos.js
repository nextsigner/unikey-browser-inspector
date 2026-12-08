.pragma library
// Videos.js
// Detecta URLs de video en el HTML de una página: listas HLS (.m3u8), DASH (.mpd),
// archivos de video (.mp4, .webm, etc.), etiquetas <video>/<source>, metadatos
// og:video y reproductores embebidos (iframes). También lee listas .m3u8 cargadas
// directamente en el inspector.

.import "HtmlParser.js" as HP

var EXT = 'm3u8|mpd|mp4|m4v|webm|mov|mkv|flv|ogv|avi|3gp|f4m|ism'

function tipoDe(url) {
    var m = /\.([a-z0-9]{2,4})(?:[?#]|$)/i.exec(url.replace(/^[a-z]+:\/\/[^\/]+/i, ''))
    var e = m ? m[1].toLowerCase() : ''
    if (e === 'm3u8') return 'M3U8 (HLS)'
    if (e === 'mpd') return 'MPD (DASH)'
    if (e === 'f4m') return 'F4M (HDS)'
    if (e === 'ism') return 'Smooth Streaming'
    if (e !== '' && EXT.indexOf(e) >= 0) return e.toUpperCase()
    return ''
}

// Quita escapes típicos de JSON/JS para encontrar URLs dentro de scripts
function limpiar(s) {
    return s.replace(/\\u002[fF]/g, '/').replace(/\\u0026/g, '&').replace(/\\u003[dD]/g, '=')
            .replace(/\\\//g, '/').replace(/&amp;/g, '&').replace(/&#x2F;/gi, '/').replace(/&#47;/g, '/')
}

function detectar(html, nodes, baseUrl) {
    var lista = []
    var vistos = {}

    function agregar(url, tipo, origen) {
        if (!url) return
        url = url.trim().replace(/[\\,;)\]}]+$/, '')
        if (url === '' || url.indexOf('javascript:') === 0 || url.indexOf('blob:') === 0) return
        if (url.indexOf('data:') === 0) return
        var abs = HP.resolveUrl(baseUrl, url)
        var clave = abs.toLowerCase()
        if (vistos[clave]) return
        vistos[clave] = true
        lista.push({ url: abs, tipo: tipo || tipoDe(abs) || 'Video', origen: origen })
    }

    var txt = limpiar(html)

    // Lista M3U8 cargada directamente
    if (/^\s*#EXTM3U/.test(txt)) {
        var lineas = txt.split(/\r?\n/)
        for (var l = 0; l < lineas.length; l++) {
            var ln = lineas[l].trim()
            if (ln === '') continue
            if (ln.charAt(0) === '#') {
                var uri = /URI="([^"]+)"/.exec(ln)
                if (uri && /\.m3u8/i.test(uri[1])) agregar(uri[1], 'M3U8 (pista)', 'lista m3u8')
                continue
            }
            if (/\.m3u8(\?|$)/i.test(ln)) agregar(ln, 'M3U8 (calidad)', 'lista m3u8')
        }
        return lista
    }

    // 1) Etiquetas <video>, <source>, <audio> no, <meta og:video>, <link>, <iframe>
    for (var i = 0; i < nodes.length; i++) {
        var nd = nodes[i]
        if (nd.type !== 'element') continue
        var t = nd.tag
        if (t === 'video') {
            agregar(HP.attr(nd, 'src') || HP.attr(nd, 'data-src'), '', '<video>')
        } else if (t === 'source' && nd.parent && (nd.parent.tag === 'video')) {
            var st = HP.attr(nd, 'type')
            agregar(HP.attr(nd, 'src') || HP.attr(nd, 'data-src'),
                    /mpegurl/i.test(st) ? 'M3U8 (HLS)' : (/dash/i.test(st) ? 'MPD (DASH)' : ''), '<source>')
        } else if (t === 'meta') {
            var p = (HP.attr(nd, 'property') || HP.attr(nd, 'name')).toLowerCase()
            if (/^(og:video(:url|:secure_url)?|twitter:player:stream|og:video:iframe)$/.test(p)) {
                agregar(HP.attr(nd, 'content'), '', 'meta ' + p)
            }
        } else if (t === 'iframe') {
            var src = HP.attr(nd, 'src') || HP.attr(nd, 'data-src')
            if (/youtube\.com\/embed|youtube-nocookie|player\.vimeo|dailymotion\.com\/embed|player|video|stream|embed/i.test(src)) {
                agregar(src, 'Reproductor (iframe)', '<iframe>')
            }
        }
    }

    // 2) URLs absolutas con extensión de video en cualquier parte del código
    var reAbs = new RegExp('(?:https?:)?\\/\\/[^\\s"\'<>()\\\\]+?\\.(?:' + EXT + ')(?:\\?[^\\s"\'<>\\\\]*)?(?=["\'\\s<>\\\\)]|$)', 'gi')
    var m
    while ((m = reAbs.exec(txt)) !== null) agregar(m[0], '', 'código')

    // 3) URLs relativas entre comillas
    var reRel = new RegExp('["\']([^"\'\\s<>]+?\\.(?:' + EXT + ')(?:\\?[^"\'\\s<>]*)?)["\']', 'gi')
    while ((m = reRel.exec(txt)) !== null) {
        var u = m[1]
        if (/^[a-z]+:\/\//i.test(u) || u.indexOf('//') === 0) continue // ya cubiertas
        if (/^[\w-]+\.(?:mp4|webm|mov)$/i.test(u) && u.indexOf('/') < 0 && u.length < 6) continue
        agregar(u, '', 'código (relativa)')
    }

    // Primero las m3u8/mpd, después el resto
    var orden = function (x) {
        if (/^M3U8/.test(x.tipo)) return 0
        if (/^MPD/.test(x.tipo)) return 1
        if (/iframe/.test(x.tipo)) return 3
        return 2
    }
    lista.sort(function (a, b) { return orden(a) - orden(b) })
    return lista
}
