#!/bin/bash
# Builds dist/Retina.app on a Mac. Needs Blood 0.0.19 and the Xcode command line tools.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname)" = Darwin ] || { echo "This builds the Mac app, so it has to run on a Mac." >&2; exit 1; }
command -v blood >/dev/null || { echo "Blood isn't on your PATH. Install it from https://github.com/anomalyco/blood" >&2; exit 1; }

app=dist/Retina.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/fonts"
MACOSX_DEPLOYMENT_TARGET=15.0 blood build retina.main --release -o "$app/Contents/MacOS/Retina"
cp assets/fonts/* "$app/Contents/Resources/fonts/"

icons=$(mktemp -d)/Retina.iconset
mkdir -p "$icons"
for s in 16 32 128 256 512; do
  sips -z $s $s assets/icon.png --out "$icons/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) assets/icon.png --out "$icons/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$app/Contents/Resources/Retina.icns"

cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Retina</string>
  <key>CFBundleIdentifier</key><string>app.retina.editor</string>
  <key>CFBundleExecutable</key><string>Retina</string>
  <key>CFBundleIconFile</key><string>Retina</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.graphics-design</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
# Signed for this Mac only. Sharing the app with others needs a Developer ID and notarization.
codesign --force --sign - "$app"
echo "Built $app"
