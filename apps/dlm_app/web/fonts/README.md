# Fallback fonts of the web app

Flutter's web engine draws text itself and, for a character the bundled Roboto
lacks, would fetch a fallback font from Google's font CDN. The app talks only to
the daemon that serves it, so `web/flutter_bootstrap.js` points
`fontFallbackBaseUrl` here instead, and the page's Content-Security-Policy would
refuse the CDN anyway.

| File | What | Licence |
|---|---|---|
| `notosanssymbols/v43/…woff2` | Noto Sans Symbols, for the arrows `↑ ↓ →` of the status bar and event list | SIL Open Font License 1.1, see `OFL.txt` (copyright The Noto Project Authors) |

Only fonts that the interface itself needs are here. Text in a script Roboto and
this font do not cover (CJK file names, emoji) shows as empty boxes in the web
app; the desktop app uses the system's fonts and is not affected.

To add a font: take the URL the engine logs (`fonts.gstatic.com/s/<family>/<version>/<file>`),
and save the file under `<family>/<version>/<file>`.
