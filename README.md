# unikey-browser-inspector

Inspector de páginas web para **Unikey** (Qt 5.14.2). Desarrollado por nextsigner.

Carga una página web y permite inspeccionar su contenido sin necesidad de QtWebEngine
(que no existe en la compilación MinGW de Unikey).

## Cómo usarlo

En Unikey, cargar el repositorio:

```
https://github.com/nextsigner/unikey-browser-inspector
```

Para abrir directamente una página, pasar la dirección con `-url=`:

```
unikey -git=https://github.com/nextsigner/unikey-browser-inspector -url=https://example.com
```

(Requiere la versión de Unikey que reenvía a la app los argumentos que no son suyos.)

## Pestañas

- **Vista**: versión simplificada de la página (títulos, texto, listas y enlaces que se pueden tocar), o solo texto. El botón *WebView* intenta usar QtWebView si el sistema lo tiene.
- **Código**: código fuente original o formateado (indentado), con números de línea y buscador. Doble clic en una línea selecciona su elemento en el DOM.
- **DOM**: árbol de nodos expandible. Muestra atributos, texto, ruta y HTML del nodo seleccionado. Buscador con selectores simples (`div`, `.clase`, `#id`, `div.clase`, `a[href]`, `[name=valor]`) o texto libre.
- **Elementos**: enlaces, imágenes (con miniatura), scripts, estilos, meta, títulos (h1–h6), formularios y medios. Cada elemento se puede inspeccionar, ver en el DOM o en el código.
- **Info**: estado HTTP, encabezados, tipo de contenido, tiempos, metadatos y estadísticas de etiquetas.

## Detección de videos

Cuando la página contiene URLs de video aparece un cartel con la lista:
listas HLS (`.m3u8`), DASH (`.mpd`), archivos (`.mp4`, `.webm`, `.mov`, `.mkv`…),
etiquetas `<video>`/`<source>`, metadatos `og:video` y reproductores en `<iframe>`.
También busca dentro de los scripts (URLs escapadas en JSON como `https:\/\/…`).

Cada URL tiene **Copiar** (tal cual) y **Copiar con comillas** (entre comillas simples,
lista para pegar en la terminal sin que `&` o `?` rompan el comando). Si se inspecciona
una lista `.m3u8`, se listan sus calidades y pistas. El botón **🎬 Videos** vuelve a abrir el cartel.

Nota: si la página arma la URL del video con JavaScript después de cargar, no aparece
en el HTML y no se puede detectar sin ejecutar la página.

## Atajos

| Tecla | Acción |
|---|---|
| Ctrl+L | Ir a la barra de dirección |
| Enter | Cargar la dirección |
| F5 | Recargar |
| Alt+← / Alt+→ | Atrás / Adelante |
| Ctrl+1 … Ctrl+5 | Cambiar de pestaña |
| Ctrl+F | Buscar en la pestaña actual |
| Ctrl+ / Ctrl- | Agrandar / achicar la letra (se guarda) |
| Ctrl+S | Guardar el HTML en Documentos/unikey-browser-inspector |
| Esc | Detener la carga, cerrar el cartel de videos o salir |

En el árbol DOM: ↑ ↓ para moverse, → expandir, ← contraer o ir al padre, Enter para ver en el código.

## Cómo descarga las páginas

1. Primero con `XMLHttpRequest` de Qt.
2. Si falla (por ejemplo por SSL o tiempo agotado), con el `curl` que trae Unikey
   (`curl-8.14.1_2-win64-mingw/bin/curl.exe` en Windows, `curl` en GNU/Linux) usando `UnikQProcess`.
3. Las rutas locales (`C:/...`, `/home/...`, `file:///...`) se leen con `u.getFile()`.

Si se escribe algo sin punto o con espacios, se busca en DuckDuckGo.

## Archivos

- `main.qml`: ventana, barra de dirección, descarga y estado.
- `HtmlParser.js`: parser HTML tolerante a errores en JavaScript puro.
- `Videos.js` y `CartelVideos.qml`: detección de URLs de video y el cartel con los botones para copiar.
- `VistaPage.qml`, `CodigoPage.qml`, `DomPage.qml`, `ElementosPage.qml`, `InfoPage.qml`: pestañas.
- `Boton.qml`, `Campo.qml`: controles de alto contraste (blanco sobre negro, en negrita).
