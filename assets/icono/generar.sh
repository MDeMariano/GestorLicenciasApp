#!/bin/sh
# Regenera todos los iconos a partir de assets/icono/icono.svg (sin instalar nada, con Docker):
#   docker run --rm -v "$PWD":/app -w /app alpine sh assets/icono/generar.sh
set -e
command -v rsvg-convert >/dev/null || apk add --no-cache -q rsvg-convert imagemagick
SVG=assets/icono/icono.svg
png() { rsvg-convert -w "$1" -h "$1" "$SVG" -o "$2"; }

# Dentro de la app (pantalla de entrada, menú lateral y ventana de Linux)
png 512 assets/icono/icono.png

# macOS
MAC=macos/Runner/Assets.xcassets/AppIcon.appiconset
for t in 16 32 64 128 256 512 1024; do png "$t" "$MAC/app_icon_$t.png"; done

# Windows (.ico con varios tamaños; también lo usa el instalador)
TMP=$(mktemp -d)
for t in 16 20 24 32 40 48 64 128 256; do png "$t" "$TMP/$t.png"; done
magick "$TMP"/16.png "$TMP"/20.png "$TMP"/24.png "$TMP"/32.png "$TMP"/40.png "$TMP"/48.png \
  "$TMP"/64.png "$TMP"/128.png "$TMP"/256.png windows/runner/resources/app_icon.ico
rm -rf "$TMP"
echo "Iconos generados"
