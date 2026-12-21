#!/bin/bash
# Genera Intercambio.dmg en esta carpeta.
set -e
cd "$(dirname "$0")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir "$T/dmg"; APP="$T/dmg/Intercambio.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -target arm64-apple-macosx14.0 main.swift -o "$APP/Contents/MacOS/Intercambio"
cp Info.plist "$APP/Contents/"
# Icono de carpeta del propio macOS.
cp /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/PublicFolderIcon.icns "$APP/Contents/Resources/icono.icns"
cp instalar.sh enviar.sh "$APP/Contents/Resources/"
xattr -cr "$APP"
codesign --force --deep -s - "$APP"
codesign --verify --deep --strict "$APP"
ln -s /Applications "$T/dmg/Aplicaciones"
hdiutil create -quiet -ov -volname Intercambio -srcfolder "$T/dmg" -format UDZO Intercambio.dmg
echo "Creado: $PWD/Intercambio.dmg"
