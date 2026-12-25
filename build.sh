set -eu
cd "$(dirname "$0")"
mkdir -p RePad.app/Contents/MacOS RePad.app/Contents/Resources
tmp=$(mktemp -d)
mkdir "$tmp/RePad.iconset"
swift -module-cache-path /private/tmp/repad-cache MacIcon.swift mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png "$tmp/RePad.iconset"
iconutil -c icns "$tmp/RePad.iconset" -o RePad.app/Contents/Resources/RePad.icns
cat > RePad.app/Contents/Info.plist <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.repad.host</string>
<key>CFBundleExecutable</key><string>RePad</string>
<key>CFBundleIconFile</key><string>RePad.icns</string>
<key>CFBundleShortVersionString</key><string>1.5.4</string>
<key>CFBundleVersion</key><string>154</string>
<key>CFBundleName</key><string>RePad</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSLocalNetworkUsageDescription</key><string>与局域网中的触控板通信</string>
</dict></plist>
PLIST
swiftc -target "$(uname -m)-apple-macosx13.0" -module-cache-path /private/tmp/repad-cache main.swift CodexMonitor.swift PairingNetwork.swift -o RePad.app/Contents/MacOS/RePad
codesign --force -s - RePad.app
