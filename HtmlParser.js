.pragma library
// HtmlParser.js
// Parser HTML tolerante a errores, escrito en JavaScript puro para Qt 5.14.2.
// Genera un árbol de nodos que usa el inspector de unikey-browser-inspector.
//
// Nodo:
// {
//   id, type: 'element'|'text'|'comment'|'doctype', tag, attrs: [{name, value}],
//   children: [], parent, depth, line, start, end, text, expanded
// }

var VOID_TAGS = {
    'area':1, 'base':1, 'br':1, 'col':1, 'embed':1, 'hr':1, 'img':1, 'input':1,
    'link':1, 'meta':1, 'param':1, 'source':1, 'track':1, 'wbr':1, 'keygen':1
}

var RAW_TAGS = { 'script':1, 'style':1, 'textarea':1, 'title':1, 'noscript':0 }

// Etiquetas que se cierran solas cuando aparece otra etiqueta
var AUTO_CLOSE = {
    'li': { 'li':1 },
    'dt': { 'dt':1, 'dd':1 },
    'dd': { 'dt':1, 'dd':1 },
    'tr': { 'tr':1 },
    'td': { 'td':1, 'th':1, 'tr':1 },
    'th': { 'td':1, 'th':1, 'tr':1 },
    'option': { 'option':1, 'optgroup':1 },
    'p': { 'p':1, 'div':1, 'ul':1, 'ol':1, 'table':1, 'h1':1, 'h2':1, 'h3':1,
           'h4':1, 'h5':1, 'h6':1, 'pre':1, 'section':1, 'article':1, 'header':1,
           'footer':1, 'form':1, 'blockquote':1, 'nav':1, 'aside':1, 'hr':1 }
}

function decodeEntities(s) {
    if (!s || s.indexOf('&') < 0) return s
    return s.replace(/&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/g, function (m, e) {
        if (e.charAt(0) === '#') {
            var code = e.charAt(1) === 'x' || e.charAt(1) === 'X'
                    ? parseInt(e.substr(2), 16) : parseInt(e.substr(1), 10)
            if (isNaN(code)) return m
            if (code <= 0xFFFF) return String.fromCharCode(code)
            code -= 0x10000
            if (code > 0xFFFFF) return m
            return String.fromCharCode(0xD800 + (code >> 10), 0xDC00 + (code & 0x3FF))
        }
        var map = { amp:'&', lt:'<', gt:'>', quot:'"', apos:"'", nbsp:' ',
                    copy:'©', reg:'®', aacute:'á', eacute:'é', iacute:'í',
                    oacute:'ó', uacute:'ú', ntilde:'ñ', Ntilde:'Ñ', uuml:'ü',
                    laquo:'«', raquo:'»', hellip:'…', mdash:'—', ndash:'–' }
        return map.hasOwnProperty(e) ? map[e] : m
    })
}

function escapeHtml(s) {
    return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
}

function lineStarts(src) {
    var ls = [0]
    for (var i = 0; i < src.length; i++) {
        if (src.charCodeAt(i) === 10) ls.push(i + 1)
    }
    return ls
}

function lineOf(ls, pos) {
    var lo = 0, hi = ls.length - 1
    while (lo < hi) {
        var mid = (lo + hi + 1) >> 1
        if (ls[mid] <= pos) lo = mid
        else hi = mid - 1
    }
    return lo
}

function parseAttrs(s) {
    var attrs = []
    var re = /([^\s=\/>"']+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+)))?/g
    var m
    while ((m = re.exec(s)) !== null) {
        var v = m[2] !== undefined ? m[2] : (m[3] !== undefined ? m[3] : (m[4] !== undefined ? m[4] : ''))
        attrs.push({ name: m[1].toLowerCase(), value: decodeEntities(v) })
    }
    return attrs
}

function parse(src) {
    var ls = lineStarts(src)
    var nextId = 0
    var root = { id: nextId++, type: 'element', tag: '#document', attrs: [], children: [],
                 parent: null, depth: -1, line: 0, start: 0, end: src.length, expanded: true }
    var stack = [root]
    var all = []
    var pos = 0
    var n = src.length

    function cur() { return stack[stack.length - 1] }

    function add(node) {
        var p = cur()
        node.id = nextId++
        node.parent = p
        node.depth = p.depth + 1
        node.line = lineOf(ls, node.start)
        if (node.expanded === undefined) node.expanded = node.depth < 2
        p.children.push(node)
        all.push(node)
        return node
    }

    function addText(start, end) {
        if (end <= start) return
        var raw = src.substring(start, end)
        if (!/\S/.test(raw)) return
        add({ type: 'text', text: decodeEntities(raw.replace(/\s+/g, ' ').trim()),
              start: start, end: end, children: [] })
    }

    function closeTo(tag, endPos) {
        for (var i = stack.length - 1; i > 0; i--) {
            if (stack[i].tag === tag) {
                for (var j = stack.length - 1; j >= i; j--) stack[j].end = endPos
                stack.length = i
                return true
            }
        }
        return false
    }

    while (pos < n) {
        var lt = src.indexOf('<', pos)
        if (lt < 0) { addText(pos, n); break }
        if (lt > pos) addText(pos, lt)

        // Comentario
        if (src.substr(lt, 4) === '<!--') {
            var ce = src.indexOf('-->', lt + 4)
            if (ce < 0) ce = n - 3
            add({ type: 'comment', text: src.substring(lt + 4, ce).trim(),
                  start: lt, end: ce + 3, children: [] })
            pos = ce + 3
            continue
        }
        // Doctype / CDATA / declaraciones
        if (src.charAt(lt + 1) === '!' || src.charAt(lt + 1) === '?') {
            var de = src.indexOf('>', lt)
            if (de < 0) de = n - 1
            add({ type: 'doctype', text: src.substring(lt + 2, de).trim(),
                  start: lt, end: de + 1, children: [] })
            pos = de + 1
            continue
        }
        // Etiqueta de cierre
        if (src.charAt(lt + 1) === '/') {
            var cm = /^<\/\s*([a-zA-Z][\w:-]*)[^>]*>/.exec(src.substr(lt, 300))
            if (cm) {
                closeTo(cm[1].toLowerCase(), lt + cm[0].length)
                pos = lt + cm[0].length
            } else {
                addText(lt, lt + 1)
                pos = lt + 1
            }
            continue
        }
        // Etiqueta de apertura
        var om = /^<([a-zA-Z][\w:-]*)/.exec(src.substr(lt, 200))
        if (!om) {
            addText(lt, lt + 1)
            pos = lt + 1
            continue
        }
        // Buscar el '>' final respetando comillas
        var i = lt + om[0].length
        var q = ''
        while (i < n) {
            var c = src.charAt(i)
            if (q) { if (c === q) q = '' }
            else if (c === '"' || c === "'") q = c
            else if (c === '>') break
            i++
        }
        var tagEnd = Math.min(i + 1, n)
        var tag = om[1].toLowerCase()
        var attrStr = src.substring(lt + om[0].length, i)
        var selfClosing = /\/\s*$/.test(attrStr)
        if (selfClosing) attrStr = attrStr.replace(/\/\s*$/, '')

        // Cierres implícitos
        var top = cur()
        while (stack.length > 1 && AUTO_CLOSE[top.tag] && AUTO_CLOSE[top.tag][tag]) {
            top.end = lt
            stack.pop()
            top = cur()
        }

        var el = add({ type: 'element', tag: tag, attrs: parseAttrs(attrStr),
                       children: [], start: lt, end: tagEnd })

        if (VOID_TAGS[tag] || selfClosing) {
            pos = tagEnd
            continue
        }

        if (RAW_TAGS[tag]) {
            var closeRe = new RegExp('</' + tag + '\\s*>', 'i')
            var rest = src.substring(tagEnd)
            var rm = closeRe.exec(rest)
            var contentEnd = rm ? tagEnd + rm.index : n
            var content = src.substring(tagEnd, contentEnd)
            if (/\S/.test(content)) {
                stack.push(el)
                add({ type: 'text', raw: true,
                      text: tag === 'title' || tag === 'textarea' ? decodeEntities(content.trim()) : content.trim(),
                      start: tagEnd, end: contentEnd, children: [] })
                stack.pop()
            }
            el.end = rm ? contentEnd + rm[0].length : n
            pos = el.end
            continue
        }

        stack.push(el)
        pos = tagEnd
    }
    for (var k = stack.length - 1; k > 0; k--) stack[k].end = n

    return { root: root, nodes: all, lineStarts: ls }
}

// Devuelve el valor de un atributo
function attr(node, name) {
    if (!node || !node.attrs) return ''
    for (var i = 0; i < node.attrs.length; i++) {
        if (node.attrs[i].name === name) return node.attrs[i].value
    }
    return ''
}

function hasAttr(node, name) {
    if (!node || !node.attrs) return false
    for (var i = 0; i < node.attrs.length; i++) {
        if (node.attrs[i].name === name) return true
    }
    return false
}

// Texto visible de un nodo (sin scripts ni estilos)
function innerText(node, max) {
    var out = []
    var len = 0
    max = max || 100000
    function walk(nd) {
        if (len > max) return
        if (nd.type === 'text') {
            if (nd.parent && (nd.parent.tag === 'script' || nd.parent.tag === 'style')) return
            out.push(nd.text)
            len += nd.text.length
            return
        }
        if (nd.type !== 'element') return
        for (var i = 0; i < nd.children.length; i++) walk(nd.children[i])
    }
    walk(node)
    var s = out.join(' ')
    return s.length > max ? s.substr(0, max) + '…' : s
}

// Busca todos los elementos con alguna de las etiquetas indicadas
function findAll(nodes, tags) {
    var r = []
    for (var i = 0; i < nodes.length; i++) {
        var nd = nodes[i]
        if (nd.type === 'element' && tags.indexOf(nd.tag) >= 0) r.push(nd)
    }
    return r
}

// Lista plana de nodos visibles según el estado expandido
function flatten(root) {
    var r = []
    function walk(nd) {
        for (var i = 0; i < nd.children.length; i++) {
            var c = nd.children[i]
            r.push(c)
            if (c.type === 'element' && c.expanded && c.children.length > 0) walk(c)
        }
    }
    walk(root)
    return r
}

// Expande todos los padres de un nodo para que sea visible en el árbol
function reveal(node) {
    var p = node.parent
    while (p) { p.expanded = true; p = p.parent }
}

function setExpandedAll(nodes, value) {
    for (var i = 0; i < nodes.length; i++) {
        if (nodes[i].type === 'element') nodes[i].expanded = value
    }
}

// Selector simple: "tag", ".clase", "#id", "tag.clase", "tag#id", "[attr]", "[attr=valor]"
function querySelectorAll(nodes, sel) {
    sel = (sel || '').trim()
    if (sel === '') return []
    var m = /^([a-zA-Z][\w-]*)?(?:#([\w-]+))?((?:\.[\w-]+)*)(?:\[([\w-:]+)(?:=["']?([^"'\]]*)["']?)?\])?$/.exec(sel)
    var r = []
    function textSearch() {
        // Búsqueda libre en textos y valores de atributos
        var low = sel.toLowerCase()
        var res = []
        for (var i = 0; i < nodes.length; i++) {
            var nd = nodes[i]
            if (nd.type === 'text' || nd.type === 'comment') {
                if (nd.text.toLowerCase().indexOf(low) >= 0) res.push(nd)
            } else if (nd.type === 'element') {
                for (var a = 0; a < nd.attrs.length; a++) {
                    if (nd.attrs[a].value.toLowerCase().indexOf(low) >= 0) { res.push(nd); break }
                }
            }
        }
        return res
    }
    if (!m) return textSearch()
    var tag = m[1] ? m[1].toLowerCase() : ''
    var id = m[2] || ''
    var classes = m[3] ? m[3].split('.').filter(function (c) { return c !== '' }) : []
    var an = m[4] ? m[4].toLowerCase() : ''
    var av = m[5]
    for (var j = 0; j < nodes.length; j++) {
        var e = nodes[j]
        if (e.type !== 'element') continue
        if (tag && e.tag !== tag) continue
        if (id && attr(e, 'id') !== id) continue
        if (classes.length) {
            var cl = ' ' + attr(e, 'class').replace(/\s+/g, ' ') + ' '
            var ok = true
            for (var k = 0; k < classes.length; k++) {
                if (cl.indexOf(' ' + classes[k] + ' ') < 0) { ok = false; break }
            }
            if (!ok) continue
        }
        if (an) {
            if (!hasAttr(e, an)) continue
            if (av !== undefined && attr(e, an) !== av) continue
        }
        r.push(e)
    }
    if (r.length === 0 && m[1] && !m[2] && !m[3] && !m[4]) return textSearch()
    return r
}

// Texto corto que describe un nodo en el árbol
function label(node) {
    if (node.type === 'text') {
        var t = node.text
        return '"' + (t.length > 120 ? t.substr(0, 120) + '…' : t) + '"'
    }
    if (node.type === 'comment') {
        var c = node.text
        return '<!-- ' + (c.length > 80 ? c.substr(0, 80) + '…' : c) + ' -->'
    }
    if (node.type === 'doctype') return '<!' + node.text + '>'
    var s = '<' + node.tag
    var id = attr(node, 'id')
    var cl = attr(node, 'class')
    if (id) s += ' #' + id
    if (cl) {
        var cs = cl.trim().split(/\s+/).slice(0, 3)
        s += ' .' + cs.join('.')
    }
    s += '>'
    return s
}

// Ruta tipo CSS desde la raíz hasta el nodo
function path(node) {
    var parts = []
    var nd = node
    while (nd && nd.tag !== '#document') {
        if (nd.type === 'element') {
            var p = nd.tag
            var id = attr(nd, 'id')
            if (id) p += '#' + id
            parts.unshift(p)
        }
        nd = nd.parent
    }
    return parts.join(' > ')
}

// Resuelve una URL relativa contra una base
function resolveUrl(base, rel) {
    if (!rel) return base
    rel = rel.trim()
    if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(rel)) return rel
    var m = /^([a-zA-Z][a-zA-Z0-9+.-]*:)\/\/([^\/?#]*)([^?#]*)(\?[^#]*)?(#.*)?$/.exec(base)
    if (!m) return rel
    var proto = m[1], host = m[2], bpath = m[3] || '/', bquery = m[4] || ''
    if (rel.substr(0, 2) === '//') return proto + rel
    if (rel.charAt(0) === '#') return proto + '//' + host + bpath + bquery + rel
    if (rel.charAt(0) === '?') return proto + '//' + host + bpath + rel
    var p
    if (rel.charAt(0) === '/') {
        p = rel
    } else {
        var dir = bpath.substring(0, bpath.lastIndexOf('/') + 1)
        p = dir + rel
    }
    // Normalizar ./ y ../
    var qi = p.search(/[?#]/)
    var tail = qi >= 0 ? p.substr(qi) : ''
    var pp = qi >= 0 ? p.substr(0, qi) : p
    var segs = pp.split('/')
    var out = []
    for (var i = 0; i < segs.length; i++) {
        var s = segs[i]
        if (s === '.') continue
        if (s === '..') { if (out.length > 1) out.pop(); continue }
        out.push(s)
    }
    var np = out.join('/')
    if (np.charAt(0) !== '/') np = '/' + np
    if ((segs[segs.length - 1] === '.' || segs[segs.length - 1] === '..') && np.charAt(np.length - 1) !== '/') np += '/'
    return proto + '//' + host + np + tail
}

// HTML reducido para mostrar en un Text con RichText (vista simplificada)
function simplifiedHtml(root, baseUrl, maxChars) {
    maxChars = maxChars || 150000
    var out = []
    var len = 0
    var SKIP = { 'script':1, 'style':1, 'noscript':1, 'svg':1, 'iframe':1, 'head':1,
                 'template':1, 'canvas':1, 'video':1, 'audio':1, 'object':1, 'button':0 }
    var KEEP = { 'p':1, 'br':1, 'h1':1, 'h2':1, 'h3':1, 'h4':1, 'h5':1, 'h6':1,
                 'ul':1, 'ol':1, 'li':1, 'b':1, 'strong':1, 'i':1, 'em':1, 'u':1,
                 'pre':1, 'code':1, 'blockquote':1, 'table':1, 'tr':1, 'td':1, 'th':1,
                 'hr':1, 'div':1, 'small':1, 'big':1, 'sub':1, 'sup':1, 'dl':1, 'dt':1, 'dd':1 }
    function push(s) { out.push(s); len += s.length }
    function walk(nd) {
        if (len > maxChars) return
        if (nd.type === 'text') { push(escapeHtml(nd.text) + ' '); return }
        if (nd.type !== 'element') return
        if (SKIP[nd.tag]) return
        var open = '', close = ''
        if (nd.tag === 'a') {
            var href = attr(nd, 'href')
            open = '<a href="' + escapeHtml(resolveUrl(baseUrl, href)) + '">'
            close = '</a>'
        } else if (nd.tag === 'img') {
            var alt = attr(nd, 'alt')
            push('[imagen' + (alt ? ': ' + escapeHtml(alt) : '') + '] ')
            return
        } else if (nd.tag === 'input' || nd.tag === 'select' || nd.tag === 'textarea') {
            push('[' + nd.tag + (attr(nd, 'name') ? ' ' + escapeHtml(attr(nd, 'name')) : '') + '] ')
            if (nd.tag !== 'select') return
        } else if (KEEP[nd.tag]) {
            if (nd.tag === 'br' || nd.tag === 'hr') { push('<' + nd.tag + '>'); return }
            open = '<' + nd.tag + '>'
            close = '</' + nd.tag + '>'
        } else if (nd.tag === 'section' || nd.tag === 'article' || nd.tag === 'header' ||
                   nd.tag === 'footer' || nd.tag === 'nav' || nd.tag === 'main' || nd.tag === 'aside') {
            open = '<div>'
            close = '</div>'
        }
        push(open)
        for (var i = 0; i < nd.children.length; i++) walk(nd.children[i])
        push(close)
    }
    walk(root)
    var s = out.join('')
    if (len > maxChars) s += '<p><b>[Contenido recortado: la página es muy larga]</b></p>'
    return s
}

// HTML externo (outerHTML) de un nodo tomado del código original
function outerHtml(src, node, max) {
    max = max || 20000
    var s = src.substring(node.start, node.end)
    return s.length > max ? s.substr(0, max) + '\n…[recortado]' : s
}
