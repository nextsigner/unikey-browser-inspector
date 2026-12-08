.pragma library
// Videos.js
// Detecta URLs de video en el HTML de una página: listas HLS (.m3u8), DASH (.mpd),
// archivos de video (.mp4, .webm, etc.), etiquetas <video>/<source>, metadatos
// og:video, audio (.mp3, .m4a...), reproductores Flash (.swf, flashvars, rtmp://)
// y reproductores embebidos (iframes). También lee listas .m3u8 cargadas
// directamente en el inspector.

.import "HtmlParser.js" as HP

var EXT = 'm3u8|mpd|mp4|m4v|webm|mov|mkv|flv|f4v|ogv|avi|3gp|f4m|ism|mp3|m4a|aac|ogg|oga|opus|wav|flac|wma|pls'
var AUDIO = { 'mp3':1, 'm4a':1, 'aac':1, 'ogg':1, 'oga':1, 'opus':1, 'wav':1, 'flac':1, 'wma':1, 'pls':1 }

function tipoDe(url) {
    if (/^rtmp[est]{0,2}:\/\//i.test(url)) return 'RTMP (stream Flash)'
    var m = /\.([a-z0-9]{2,4})(?:[?#]|$)/i.exec(url.replace(/^[a-z]+:\/\/[^\/]+/i, ''))
    var e = m ? m[1].toLowerCase() : ''
    if (e === 'm3u8') return 'M3U8 (HLS)'
    if (e === 'mpd') return 'MPD (DASH)'
    if (e === 'f4m') return 'F4M (HDS)'
    if (e === 'ism') return 'Smooth Streaming'
    if (e === 'swf') return 'Flash (swf)'
    if (AUDIO[e]) return 'Audio ' + e.toUpperCase()
    if (e !== '' && EXT.indexOf(e) >= 0) return e.toUpperCase()
    return ''
}

// mpv puede reproducir todo menos los .swf (necesitan Flash)
function reproducible(v) {
    return v && !/^Flash/.test(v.tipo)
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

    // Busca URLs de video dentro de flashvars: file=...&streamer=rtmp://...
    function flashvars(fv, origen) {
        var partes = limpiar(fv).split('&')
        var streamer = '', file = ''
        for (var k = 0; k < partes.length; k++) {
            var kv = partes[k].split('=')
            var key = kv[0].toLowerCase()
            var val = kv.slice(1).join('=')
            try { val = decodeURIComponent(val.replace(/\+/g, ' ')) } catch (e) {}
            if (key === 'streamer' || key === 'netstreambasepath') streamer = val
            if (key === 'file' || key === 'src' || key === 'source' || key === 'video' || key === 'url' ||
                key === 'flv' || key === 'stream' || key === 'mp4' || key === 'hls' || key === 'm3u8') file = file || val
            if (/^(https?|rtmp[est]{0,2}):\/\//i.test(val) || (tipoDe(val) !== '' && val.indexOf(':') < 0)) {
                if (!/\.(jpg|jpeg|png|gif|swf|xml|css|js)(\?|$)/i.test(val)) agregar(val, '', origen)
            }
        }
        if (streamer && /^rtmp/i.test(streamer) && file && !/^[a-z]+:\/\//i.test(file)) {
            agregar(streamer.replace(/\/$/, '') + '/' + file.replace(/^\//, ''), 'RTMP (stream Flash)', origen)
        }
    }

    var txt = limpiar(html)

    // Lista M3U8 cargada directamente
    if (/^\s*#EXTM3U/.test(txt)) {
        agregar(baseUrl, 'M3U8 (esta lista)', 'página cargada')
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
        if (t === 'video' || t === 'audio') {
            agregar(HP.attr(nd, 'src') || HP.attr(nd, 'data-src'), '', '<' + t + '>')
        } else if (t === 'source' && nd.parent && (nd.parent.tag === 'video' || nd.parent.tag === 'audio')) {
            var st = HP.attr(nd, 'type')
            agregar(HP.attr(nd, 'src') || HP.attr(nd, 'data-src'),
                    /mpegurl/i.test(st) ? 'M3U8 (HLS)' : (/dash/i.test(st) ? 'MPD (DASH)' : ''), '<source>')
        } else if (t === 'meta') {
            var p = (HP.attr(nd, 'property') || HP.attr(nd, 'name')).toLowerCase()
            if (/^(og:video(:url|:secure_url)?|twitter:player:stream|og:video:iframe)$/.test(p)) {
                agregar(HP.attr(nd, 'content'), '', 'meta ' + p)
            }
        } else if (t === 'embed' || t === 'object') {
            // Reproductores Flash
            var swf = HP.attr(nd, 'src') || HP.attr(nd, 'data')
            var fv = HP.attr(nd, 'flashvars')
            for (var c = 0; c < nd.children.length; c++) {
                var pr = nd.children[c]
                if (pr.type !== 'element' || pr.tag !== 'param') continue
                var pn = HP.attr(pr, 'name').toLowerCase()
                if ((pn === 'movie' || pn === 'src') && !swf) swf = HP.attr(pr, 'value')
                if (pn === 'flashvars') fv = HP.attr(pr, 'value')
            }
            if (fv) flashvars(fv, 'flashvars <' + t + '>')
            if (swf && /\.swf/i.test(swf)) {
                var q = swf.indexOf('?')
                if (q >= 0) flashvars(swf.substring(q + 1), 'parámetros del swf')
                agregar(swf, 'Flash (swf)', '<' + t + '>')
            } else if (swf && tipoDe(swf) !== '') {
                agregar(swf, '', '<' + t + '>')
            }
        } else if (t === 'iframe') {
            var src = HP.attr(nd, 'src') || HP.attr(nd, 'data-src')
            if (/youtube\.com\/embed|youtube-nocookie|player\.vimeo|dailymotion\.com\/embed|player|video|stream|embed/i.test(src)) {
                agregar(src, 'Reproductor (iframe)', '<iframe>')
            }
        }
    }

    // Flash: flashvars en scripts (swfobject) y streams rtmp
    var reFv = /flashvars\s*[=:]\s*["']([^"']+)["']/gi
    var m0
    while ((m0 = reFv.exec(txt)) !== null) flashvars(m0[1], 'flashvars (script)')
    var reRtmp = /rtmp[est]{0,2}:\/\/[^\s"'<>\\&]+/gi
    while ((m0 = reRtmp.exec(txt)) !== null) agregar(m0[0], 'RTMP (stream Flash)', 'código')
    var reSwf = /["']([^"'\s<>]+?\.swf(?:\?[^"'\s<>]*)?)["']/gi
    while ((m0 = reSwf.exec(txt)) !== null) {
        var sq = m0[1].indexOf('?')
        if (sq >= 0) flashvars(m0[1].substring(sq + 1), 'parámetros del swf')
        agregar(m0[1], 'Flash (swf)', 'código')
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
        if (/^[\w.-]+=/.test(u) || /%3A/i.test(u) || /^[a-z0-9]+:/i.test(u)) continue // flashvars o esquemas raros
        if (/^[\w-]+\.(?:mp4|webm|mov)$/i.test(u) && u.indexOf('/') < 0 && u.length < 6) continue
        agregar(u, '', 'código (relativa)')
    }

    // Primero las m3u8/mpd, después el resto
    var orden = function (x) {
        if (/^M3U8/.test(x.tipo)) return 0
        if (/^MPD/.test(x.tipo)) return 1
        if (/^RTMP/.test(x.tipo)) return 2
        if (/^Audio/.test(x.tipo)) return 4
        if (/iframe/.test(x.tipo)) return 5
        if (/^Flash/.test(x.tipo)) return 6
        return 3
    }
    lista.sort(function (a, b) { return orden(a) - orden(b) })
    return lista
}
