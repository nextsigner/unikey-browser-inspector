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

Cuando la página contiene URLs de video o audio aparece un cartel con la lista:
listas HLS (`.m3u8`), DASH (`.mpd`), archivos (`.mp4`, `.webm`, `.mov`, `.mkv`, `.flv`…),
audio (`.mp3`, `.m4a`, `.ogg`, `.opus`…), etiquetas `<video>`/`<audio>`/`<source>`,
metadatos `og:video`, reproductores en `<iframe>` y reproductores **Flash**
(`.swf`, `flashvars` con `file=`/`streamer=`, streams `rtmp://`).
También busca dentro de los scripts y del JSON guardado en atributos (`data-options="{&quot;…"`):
decodifica `\/`, `\u0026`, `&quot;`, `&amp;`, etc. y corta la URL donde termina, así se copia limpia.
Reconoce claves de reproductores como `hlsManifestUrl`, `dashManifestUrl`, `videoUrl` y listas de
calidades `{"name":"hd","url":…}` (ok.ru, vk), ordenadas de mejor a peor.

Cada URL tiene **Copiar** (tal cual) y **Copiar con comillas** (entre comillas simples,
lista para pegar en la terminal sin que `&` o `?` rompan el comando). Si se inspecciona
una lista `.m3u8`, se listan sus calidades y pistas. El botón **🎬 Videos** vuelve a abrir el cartel.

Nota: si la página arma la URL del video con JavaScript después de cargar, no aparece
en el HTML y no se puede detectar sin ejecutar la página.

## Reproducción con mpv

Al detectar una fuente, el inspector la lanza con **mpv** usando `UnikQProcess.run()`
(desacoplado, así mpv sigue aunque se cierre el inspector). Se lanza automáticamente
la mejor fuente de cada página (primero m3u8, después mpd, rtmp, archivos y audio; los
iframes y los .swf no). El botón **mpv auto: SÍ/NO** activa o desactiva esto, y cada URL
del cartel tiene su botón **▶ mpv**. A mpv se le pasa la página como `--referrer`.

Requisito: tener mpv instalado (`sudo apt install mpv`). En Windows se usa
`mpv/mpv.exe` junto a unikey o `mpv.exe` del PATH.

## Descargas con yt-dlp

Cada URL del cartel tiene **⬇ Descargar**: lanza yt-dlp con `UnikQProcess` y muestra el
progreso en el panel **⬇ Descargas** (porcentaje, velocidad, ETA, cancelar, reproducir el
archivo con mpv, copiar la ruta o el comando, reintentar).

Comando por defecto en GNU/Linux (editable en el panel):

```
env LD_LIBRARY_PATH=/home/ns/python310/lib:/home/ns/openssl/lib /home/ns/python310/bin/python3 -m yt_dlp
```

Se le agrega `-f "bv*+ba/b" --merge-output-format mp4 --newline --no-playlist --user-agent … --referer <página> -o <carpeta>/%(title)s_%(epoch)s.%(ext)s <url>`.
Se usa `env` porque `UnikQProcess` no permite pasar variables de entorno. En Windows el comando por defecto es `yt-dlp`.
Los videos se guardan en `Documentos/unikey-browser-inspector/descargas`.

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
| Esc | Detener la carga, cerrar el cartel de videos o el panel de descargas, o salir |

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
- `DescargasPanel.qml`: panel de descargas con yt-dlp.
- `Videos.js` y `CartelVideos.qml`: detección de URLs de video y el cartel con los botones para copiar.
- `VistaPage.qml`, `CodigoPage.qml`, `DomPage.qml`, `ElementosPage.qml`, `InfoPage.qml`: pestañas.
- `Boton.qml`, `Campo.qml`: controles de alto contraste (blanco sobre negro, en negrita).
