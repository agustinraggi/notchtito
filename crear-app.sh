#!/bin/zsh
set -e
cd "$(dirname "$0")"
swift build -c release
rm -rf .build/icono
.build/release/Notchito --icono .build/icono/Notchito.iconset
APP="Notchito.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Notchito "$APP/Contents/MacOS/Notchito"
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
	<key>CFBundleShortVersionString</key><string>3.0.0</string>
	<key>CFBundleVersion</key><string>3</string>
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
if [[ "${1:-}" == "--solo-compilar" ]]; then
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
