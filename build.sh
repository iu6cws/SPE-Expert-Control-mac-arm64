#!/bin/bash
# Compila "SPE Expert Control.app". Richiede solo i Command Line Tools di Apple:
#   xcode-select --install
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "swiftc non trovato. Esegui prima:  xcode-select --install"; exit 1
fi

APP="build/SPE Expert Control.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -target arm64-apple-macos13.0 Sources/main.swift \
  -framework Cocoa -framework WebKit \
  -o "$APP/Contents/MacOS/SPEExpertControl"

cp Resources/index.html "$APP/Contents/Resources/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>SPE Expert Control</string>
  <key>CFBundleDisplayName</key><string>SPE Expert Control</string>
  <key>CFBundleIdentifier</key><string>it.iu6cws.spe-expert-control</string>
  <key>CFBundleExecutable</key><string>SPEExpertControl</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.2.0</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP" >/dev/null
echo "Fatto: $APP"
echo "Avvio…"
open "$APP"
