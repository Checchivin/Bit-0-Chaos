#!/bin/sh
set -eu
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
APP_DIR="builds/Bit-O-Chaos Dev.app"
mkdir -p "$APP_DIR/Contents/MacOS"
cp "$GODOT_BIN" "$APP_DIR/Contents/MacOS/Bit-O-Chaos"
cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Bit-O-Chaos Dev</string>
<key>CFBundleIdentifier</key><string>com.bitochaos.development</string>
<key>CFBundleExecutable</key><string>Bit-O-Chaos</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.6.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
"$GODOT_BIN" --headless --path . --log-file /private/tmp/bit-pack.log --script tools/pack.gd
mkdir -p "$APP_DIR/Contents/Resources"
cp docs/GODOT-LICENSE.txt docs/GODOT-THIRD-PARTY.json "$APP_DIR/Contents/Resources/"
codesign --force --deep --sign - "$APP_DIR"
