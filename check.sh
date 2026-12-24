set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
swiftc -module-cache-path /private/tmp/repad-cache PairingNetwork.swift PairingNetworkTest.swift -o "$tmp/network-test"
"$tmp/network-test"
swiftc -D TEST -module-cache-path /private/tmp/repad-cache main.swift CodexMonitor.swift PairingNetwork.swift -o "$tmp/host"
"$tmp/host" > "$tmp/code" &
pid=$!
for i in {1..50}; do
  if test -s "$tmp/code"; then break; fi
  sleep .1
done
dart mobile/tool/check.dart "$tmp/code"
wait "$pid"
echo "Swift ↔ Dart OK"
