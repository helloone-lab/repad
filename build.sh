set -eu
cd "$(dirname "$0")"
mkdir -p RePad.app/Contents/MacOS
cat > RePad.app/Contents/Info.plist <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.repad.host</string>
<key>CFBundleExecutable</key><string>RePad</string>
<key>CFBundleName</key><string>RePad</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSLocalNetworkUsageDescription</key><string>与局域网中的触控板通信</string>
</dict></plist>
PLIST
swiftc -target "$(uname -m)-apple-macosx13.0" -module-cache-path /private/tmp/repad-cache main.swift CodexMonitor.swift PairingNetwork.swift -o RePad.app/Contents/MacOS/RePad
codesign --force -s - RePad.app
