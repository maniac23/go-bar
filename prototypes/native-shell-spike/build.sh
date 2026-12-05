#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

APP="GoScope Native Spike.app"
EXECUTABLE="GoScopeNativeSpike"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macos14.0"
SDK="$(xcrun --sdk macosx --show-sdk-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

xcrun swiftc \
  -swift-version 5 \
  -O \
  -target "$TARGET" \
  -sdk "$SDK" \
  -o "$APP/Contents/MacOS/$EXECUTABLE" \
  main.swift \
  -framework AppKit -framework Security -framework ServiceManagement -framework SwiftData

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>GoScopeNativeSpike</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.maniac23.goscope</string>
  <key>CFBundleName</key>
  <string>GoScope Native Spike</string>
  <key>CFBundleDisplayName</key>
  <string>GoScope Native Spike</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --sign - --entitlements Spike.entitlements --timestamp=none "$APP"
codesign --verify --strict --verbose=2 "$APP"

echo
echo "Built $APP"
echo "Bundle id:  $(defaults read "$PWD/$APP/Contents/Info" CFBundleIdentifier)"
echo "Signature:"
codesign -dvv "$APP" 2>&1 | sed 's/^/  /'
echo "Entitlements:"
codesign -d --entitlements - "$APP" 2>/dev/null | sed 's/^/  /'

if [[ "${1:-}" == "--install" ]]; then
  rm -rf "/Applications/$APP"
  cp -R "$APP" "/Applications/$APP"
  echo "Installed /Applications/$APP"
fi

if [[ "${1:-}" != "--no-open" && "${1:-}" != "--install" ]]; then
  open "$APP"
fi
