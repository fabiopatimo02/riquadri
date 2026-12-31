#!/bin/bash
# Compila Riquadri e la mette in ~/Applications. Serve: macOS 14+ e Xcode Command Line Tools (xcode-select --install).
set -e
QUI="$(cd "$(dirname "$0")" && pwd)"; DEST="${DEST:-$HOME/Applications}"; APP="$DEST/Riquadri.app"
[ -z "$SOLO_COMPILA" ] && pkill -x Riquadri || true
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
T=$(mktemp -d); clang -O2 -Wno-multichar -Wno-four-char-constants -c "$QUI/smc.c" -o "$T/smc.o"
swiftc -O -wmo -suppress-warnings -parse-as-library -Xlinker -dead_strip "$QUI/main.swift" "$QUI/misure.swift" "$QUI/passi.swift" "$QUI/moto.swift" "$QUI/rete.swift" "$QUI/letture.swift" "$QUI/limite.swift" "$QUI/salute.swift" "$T/smc.o" -import-objc-header "$QUI/smc.h" -framework IOKit -o "$APP/Contents/MacOS/Riquadri"
strip -x "$APP/Contents/MacOS/Riquadri"
cp -R "$QUI/ic" "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.riquadri.app</string>
<key>CFBundleName</key><string>Riquadri</string>
<key>CFBundleExecutable</key><string>Riquadri</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.1.1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP" >/dev/null 2>&1
[ -n "$SOLO_COMPILA" ] && exit 0
open "$APP"; echo "✓ Fatto. I riquadri sono sulla scrivania: tasto destro per scegliere quali."
