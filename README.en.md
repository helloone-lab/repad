<img src="docs/icon.png" align="right" width="104" alt="RePad">

# RePad · 指尖猫咪

Turn a spare Android phone or iPhone into a wireless Mac trackpad. Swipe to move the pointer, pet the cat, and check system load or local AI agent activity without switching windows.

[中文](README.md) · [Mac 1.5.4](https://github.com/helloone-lab/repad/releases/tag/v2.1.7-beta.1) · [Android 2.1.7](https://github.com/helloone-lab/repad/releases/tag/v2.1.7-beta.1) · [iPhone (source beta)](#iphone) · [Report an issue](https://github.com/helloone-lab/repad/issues)

![RePad in landscape with a responsive cat and a status dock](docs/repad.gif)

*Rendered by the Flutter app with simulated gestures and sample metrics. The app UI is in Chinese.*

## Get started

1. Download the Mac host and either install the Android APK or build the iPhone client below. The Mac host and mobile client use separate version numbers. Verify the files against SHA256SUMS. The Apple Silicon ZIP targets macOS 13 or later. The app is ad hoc signed and not notarized. Android 7+ uses a debug-signed APK. Back up local data before replacing a build with a different signature. iPhone builds are source-only and full pairing is still under test.
2. Unzip the Mac host, move RePad.app to Applications and open it. Allow Accessibility in System Settings → Privacy & Security. Allow local network access and incoming connections when prompted.
3. Connect both devices to a trusted LAN. The host automatically selects a LAN address and refreshes the QR code when the address changes. Check the selected network, tap **扫码连接** on the phone, allow camera access and scan the QR code. Keep the host open or minimized.
4. The QR code grants control of your Mac. Keep it private. Only one phone can connect at a time. Quit the host to invalidate the code. Never expose TCP port 48732 to the internet.

## Gestures

| Action | Gesture |
| --- | --- |
| Move, click, secondary click | Slide one finger, tap one finger, tap two fingers |
| Select text | Hold the left-edge button and slide another finger. Lift and reposition the moving finger as needed |
| Drag | Three-finger slide or double-tap and hold on the second tap |
| Scroll, zoom | Two-finger slide, pinch or spread |
| Browser back or forward | Quick two-finger swipe right or left |
| Switch Spaces | Swipe left or right with four fingers |
| Mission Control, show desktop | Swipe up or spread four fingers |

Some gestures invoke keyboard shortcuts and depend on app and system settings. If Android captures three fingers for screenshots, use the left-edge button instead.

## Troubleshooting and privacy

Check LAN isolation, local network permission and TCP 48732 if scanning fails. After a foreground disconnect, the client retries five times at two-second intervals. Scan again after restarting the host. If the host's movement counter increases but the cursor stays still, check Accessibility permission again.

Control messages and metrics use encrypted WebSocket payloads. The protocol has not undergone an independent security audit. The host reads local Codex and DeepSeek Harness session logs to estimate activity and sends summary status to the paired phone. Hiding a widget does not stop collection. Optional GPU, model, build and agent values come from `~/.repad-status.json`. Do not put secrets in this file or include pairing codes in issue reports.

## Build from source

Install Xcode, Flutter with Dart compatible with ^3.14.0, and the target platform SDK. Android builds use JDK 17. Run these commands from the repository root.

```sh
bash build.sh
open RePad.app
cd mobile
flutter pub get
flutter test
flutter devices
flutter run --release -d DEVICE_ID
```

Replace DEVICE_ID with the device identifier. For iOS, first open ios/Runner.xcworkspace and configure your own signing team and unique bundle ID. For the loopback integration check, quit the Mac host and run `bash check.sh` from the repository root.

## iPhone

The iOS 15+ client has launched on an iPhone 17 Pro. End-to-end pairing still needs verification. No public iOS binary is available yet.

Follow the build instructions above. From the mobile directory, run `open ios/Runner.xcworkspace`, select Runner → Signing & Capabilities, choose your team and set a unique bundle ID. Select your iPhone as the run destination and run the app. Allow camera and local network access, then scan the Mac QR code in landscape.

## License

[MIT](LICENSE) covers project code and documentation text. [Artwork, audio and demo media](ASSETS.md) are excluded.
