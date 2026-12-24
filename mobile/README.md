# 指尖猫咪 · RePad 构建与测试

[返回项目介绍与配对指南](../README.md)

## 环境

Mac 端需要 Xcode 命令行工具、Swift 和 macOS SDK。手机端使用 Flutter，Dart 版本约束为 ^3.14.0。先执行 `flutter doctor -v`，按目标平台补齐依赖。以下命令从仓库根目录执行。

```sh
bash build.sh
open RePad.app
cd mobile
flutter pub get
flutter devices
```

Mac 脚本生成本地临时签名的 RePad.app，没有公证。重建前先退出旧进程。手机端以下命令在 mobile 目录执行。

## Android

安装 JDK 17、Android SDK 和平台工具，开启 USB 调试，在手机上确认电脑授权。替换 DEVICE_ID 后运行

```sh
flutter run --release -d DEVICE_ID
```

单独生成 APK 可运行 `flutter build apk --release`。输出在 `build/app/outputs/flutter-apk/app-release.apk`。当前构建使用本机调试签名，仅供测试。不同签名无法直接覆盖安装，请先备份应用数据。不要提交签名密钥。

## iPhone

iOS 15 及以上，当前为源码测试版。首次安装需要在 Mac 上用 Xcode 签名。安装后无线配对和日常使用均无需数据线。

先在终端运行以下命令。如果已经完成上方环境准备并进入 mobile 目录，直接执行最后一行。

```sh
git clone https://github.com/helloone-lab/repad.git
cd repad/mobile
flutter pub get
open ios/Runner.xcworkspace
```

1. 在 Xcode 中选择 Runner 项目和 Runner 目标，在 Runner 的 Signing & Capabilities 选择自己的 Team，启用自动签名并设置唯一 Bundle Identifier。
2. 连接并信任 Mac，在手机上按系统提示开启开发者模式。选择真机运行，或使用 `flutter run --release -d DEVICE_ID`。
3. 打开 Mac 端 RePad，让 iPhone 和 Mac 接入同一局域网。横放 iPhone，点击「扫码连接」，允许相机和本地网络权限，扫描 Mac 上的二维码。扫码、多指和网络恢复请在真机上验证。

## 测试

在 mobile 目录执行

```sh
flutter analyze
flutter test
```

以下命令从仓库根目录执行。先退出 Mac 服务端，避免回环测试占用的 TCP 48732 与正式进程冲突。确保 Flutter 自带的 dart 可在 PATH 中找到。

```sh
bash check.sh
swiftc CodexMonitor.swift CodexTest.swift -o /tmp/repad-monitor-test
/tmp/repad-monitor-test
```

真机回归时检查横屏扫码、指针移动、选中文字、拖拽中断后松键、短暂断网自动恢复、手动断开不重连，以及 Mac 重启后重新配对。自动化测试不能代替系统授权和多指真机测试。
