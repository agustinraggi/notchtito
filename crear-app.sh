#!/bin/zsh
set -e
cd "$(dirname "$0")"
solo_compilar=false
universal=false
for opcion in "$@"; do
	case "$opcion" in
		--solo-compilar) solo_compilar=true ;;
		--universal) universal=true ;;
		*) echo "Opción desconocida: $opcion" >&2; exit 2 ;;
	esac
done

swift build -c release
binarios="$(swift build -c release --show-bin-path)"
rm -rf .build/icono
"$binarios/Notchito" --icono .build/icono/Notchito.iconset
APP="Notchito.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if $universal; then
	case "$(uname -m)" in
		arm64) arquitectura_alterna=x86_64 ;;
		x86_64) arquitectura_alterna=arm64 ;;
	esac
	destino_alterno="$arquitectura_alterna-apple-macosx14.0"
	swift build -c release --triple "$destino_alterno" --scratch-path .build/universal
	binarios_alternos="$(swift build -c release --triple "$destino_alterno" --scratch-path .build/universal --show-bin-path)"
	lipo -create "$binarios/Notchito" "$binarios_alternos/Notchito" -output "$APP/Contents/MacOS/Notchito"
else
	cp "$binarios/Notchito" "$APP/Contents/MacOS/Notchito"
fi
iconutil -c icns .build/icono/Notchito.iconset -o "$APP/Contents/Resources/Notchito.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>Notchito</string>
	<key>CFBundleDisplayName</key><string>Notchito</string>
	<key>CFBundleIdentifier</key><string>com.local.notchito</string>
	<key>CFBundleExecutable</key><string>Notchito</string>
	<key>CFBundleIconFile</key><string>Notchito</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>3.0.2</string>
	<key>CFBundleVersion</key><string>5</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>LSUIElement</key><true/>
	<key>NSAppleEventsUsageDescription</key><string>Notchito controla Spotify y Música desde el notch.</string>
	<key>NSCalendarsFullAccessUsageDescription</key><string>Notchito muestra tus eventos (incluido Google Calendar) en el notch.</string>
	<key>NSCameraUsageDescription</key><string>Notchito usa la cámara para sacar fotos desde el notch.</string>
	<key>NSAudioCaptureUsageDescription</key><string>Notchito mide el sonido de Spotify o Música para mover el pulso del notch.</string>
	<key>NSCalendarsUsageDescription</key><string>Notchito muestra tus eventos (incluido Google Calendar) en el notch.</string>
</dict>
</plist>
PLIST
codesign --force --deep --sign - "$APP"
if $solo_compilar; then
	echo "Listo: $PWD/$APP"
	exit 0
fi
pkill -x Notchito || true
DESTINO=/Applications
[ -w "$DESTINO" ] || DESTINO="$HOME/Applications"
mkdir -p "$DESTINO"
rm -rf "$DESTINO/$APP"
cp -R "$APP" "$DESTINO/"
open "$DESTINO/$APP"
echo "Listo: $DESTINO/$APP"
