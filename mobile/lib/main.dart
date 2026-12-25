import "cat.dart";
import 'dock.dart';

import 'package:flutter/services.dart' show MethodChannel, PlatformException;

import 'dart:async';

import 'package:flutter/gestures.dart' show VelocityTracker;

import 'link.dart';
import 'sky.dart';

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const apricot = Color(0xffffb16c);
void main() {
  final report = FlutterError.onError;
  var logged = 0;
  FlutterError.onError = (details) {
    if (logged++ < 3) {
      debugPrint(
        'RePad UI: ${details.exception.runtimeType}\n${details.stack}',
      );
    }
    report?.call(details);
  };
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light().copyWith(
        scaffoldBackgroundColor: const Color(0xfffff4df),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffb94c15),
          surface: const Color(0xfffff7ea),
          brightness: Brightness.light,
        ),
      ),
      home: const Pad(),
    ),
  );
}

class Pad extends StatefulWidget {
  final ValueChanged<String>? onCommand;
  final Link Function()? linkFactory;
  const Pad({super.key, this.onCommand, this.linkFactory});
  @override
  State<Pad> createState() => _PadState();
}

class _PadState extends State<Pad> with WidgetsBindingObserver {
  Link? link;
  final kitten = GlobalKey<KittenState>();
  List<double> samples = [];
  int scene = 0;
  bool companion = true, purring = false;
  final sparks = Sparks();
  Timer? fade;
  Timer? storeDistance;
  double meters = 0;
  double dpiX = 160, dpiY = 160;
  Offset? distanceAnchor;
  bool allowThree = true, showVolume = true;
  Timer? grace;
  void startThree() {
    if (!mounted ||
        points.length != 3 ||
        !threeDrag ||
        cancelled ||
        dragging ||
        !allowThree) {
      return;
    }
    final current = points.values.reduce((a, b) => a + b) / 3;
    final delta = current - center;
    if (delta.distance < 2) return;
    center = current;
    moved = true;
    dragging = true;
    send('down');
    transmit(delta * speed, false);
  }

  int effect = 1;
  String agent = 'Codex';
  String get distance => meters < 1000
      ? '${meters.toStringAsFixed(1)} m'
      : '${(meters / 1000).toStringAsFixed(2)} km';
  void trace(PointerEvent e) {
    if (effect == 0 || save) return;
    sparks.add(e.localPosition, e.pointer);
    fade ??= Timer.periodic(const Duration(milliseconds: 16), (t) {
      sparks.tick();
      if (sparks.dots.isEmpty) {
        t.cancel();
        fade = null;
      }
    });
  }

  Future<void> record() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('meters', meters);
  }

  String? paired;
  bool paused = false;
  int tool = 0;
  bool dragging = false;
  int? leftPointer;

  void pressLeft(PointerDownEvent event) {
    if (dragging || points.length > 1 || tool != 0) return;
    coast?.cancel();
    lastTap = null;
    armed = false;
    tracker = null;
    setState(() {
      leftPointer = event.pointer;
      dragging = true;
      moved = true;
    });
    send('down');
  }

  void releaseLeft(PointerEvent event) {
    if (leftPointer != event.pointer) return;
    send('up');
    setState(() {
      leftPointer = null;
      dragging = false;
      moved = true;
    });
    wake();
  }

  Timer? retry;
  Map<String, dynamic> values = {};
  String note = '同一 Wi-Fi 下，扫描 Mac 上的二维码';
  int mode = 1, color = 0;
  double opacity = .55, speed = 2.2;
  String photo = '';
  bool dim = false, save = false;
  Timer? idle;
  static const names = ['CPU', '内存', 'GPU', '模型', 'Agent', '构建', '里程', '时间'];
  List<String> cards = ['CPU', '内存', 'Agent', '里程'];
  final colors = [
    const Color(0xffffe4b8),
    const Color(0xfffff5df),
    const Color(0xffffd2b8),
    const Color(0xffcd895b),
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  static const window = MethodChannel('repad/window');
  bool secure = true, rightCandidate = false;
  Future<void> load() async {
    if (Platform.isAndroid) {
      secure = await window.invokeMethod<bool>('get') ?? true;
      final dpi = await window.invokeListMethod<double>('dpi');
      if (dpi != null &&
          dpi.length == 2 &&
          dpi.every((d) => d >= 90 && d <= 350)) {
        dpiX = dpi.first;
        dpiY = dpi.last;
      }
    }
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      allowThree = p.getBool('allowThree') ?? true;
      showVolume = p.getBool('showVolume') ?? true;
      meters = p.getDouble('meters') ?? 0;
      effect = p.getInt('effect') ?? 1;
      agent = p.getString('agent') ?? 'Codex';
      if (!p.containsKey('agent') &&
          p.getStringList('cards')?.join(',') == 'CPU,内存,Agent,构建') {
        p.setStringList('cards', ['CPU', '内存', 'Agent', '里程']);
      }
      shortcuts = p.getBool('shortcuts') ?? false;
      inertia = p.getBool('inertia') ?? true;
      purring = p.getBool("purring") ?? false;
      scene = p.getInt('scene') ?? 0;
      companion = p.getBool("companion") ?? true;
      mode = p.getInt('mode') ?? 1;
      color = p.getInt('color') ?? 0;
      speed = p.getDouble('speed') ?? 2.2;
      if (!p.containsKey('scene') && speed == 1.4) speed = 2.2;
      opacity = p.getDouble('opacity') ?? .55;
      save = p.getBool('save') ?? false;
      cards = p.getStringList('cards') ?? cards;
      photo = p.getString('photo') ?? '';
    });
    wake();
  }

  Future<void> persist() async {
    final p = await SharedPreferences.getInstance();
    p.setBool('allowThree', allowThree);
    p.setBool('showVolume', showVolume);
    p.setInt('effect', effect);
    p.setString('agent', agent);
    p.setBool('shortcuts', shortcuts);
    p.setBool('inertia', inertia);
    p.setBool("purring", purring);
    p.setInt("scene", scene);
    p.setBool("companion", companion);
    p.setInt('mode', mode);
    p.setInt('color', color);
    p.setDouble('speed', speed);
    p.setDouble('opacity', opacity);
    p.setBool('save', save);
    p.setStringList('cards', cards);
    p.setString('photo', photo);
  }

  void wake() {
    idle?.cancel();
    if (dim) setState(() => dim = false);
    if (save) {
      idle = Timer(const Duration(seconds: 30), () {
        if (mounted && points.isEmpty && leftPointer == null) {
          setState(() => dim = true);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && mounted) {
      setState(resetTouch);
    }
    if (state == AppLifecycleState.paused) {
      record();
      paused = true;
      disconnect(keep: true);
    } else if (state == AppLifecycleState.resumed && paused) {
      paused = false;
      wake();
      if (paired != null) connect(paired!, retries: 3);
    }
  }

  @override
  void dispose() {
    retry?.cancel();
    fade?.cancel();
    hintTimer?.cancel();
    grace?.cancel();
    sparks.dispose();
    storeDistance?.cancel();
    record();
    coast?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    idle?.cancel();
    link?.close();
    super.dispose();
  }

  void resetTouch() {
    if (dragging) send('up');
    rightCandidate = false;
    threeDrag = false;
    cancelled = false;
    moved = false;
    count = 0;
    remainder = Offset.zero;
    origins.clear();
    decision = '';
    coast?.cancel();
    lastTap = null;
    armed = false;
    tracker = null;
    grace?.cancel();
    points.clear();
    leftPointer = null;
    dragging = false;
    tool = 0;
  }

  int touchErrors = 0;
  void touchEvent<T extends PointerEvent>(T e, void Function(T) handle) {
    try {
      handle(e);
    } catch (error, stack) {
      resetTouch();
      if (touchErrors++ < 3) {
        debugPrint('RePad touch: ${error.runtimeType}\n$stack');
      }
      if (mounted) flash('触控已重置，请重新滑动');
    }
  }

  void disconnect({bool keep = false, String? reason}) {
    retry?.cancel();
    if (!keep) paired = null;
    resetTouch();
    link?.close();
    link = null;
    if (mounted) {
      setState(() {
        samples = [];
        values = {};
        note = reason ?? '连接已结束，扫码重新连接';
      });
    }
  }

  Future<void> scan() async {
    bool done = false;
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('扫描 RePad 配对码')),
          body: MobileScanner(
            onDetect: (capture) {
              final s = capture.barcodes.firstOrNull?.rawValue;
              if (!done && s != null && s.startsWith('repad1|')) {
                done = true;
                Navigator.pop(ctx, s);
              }
            },
          ),
        ),
      ),
    );
    if (code == null || !mounted) return;
    await connect(code, retries: 1);
  }

  Future<void> connect(String code, {int retries = 0}) async {
    if (paused || !mounted) return;
    retry?.cancel();
    link?.close();
    final session = link =
        widget.linkFactory?.call() ??
        Link(
          native: Platform.isIOS
              ? (method, args) =>
                    const MethodChannel('repad/network')
                        .invokeMethod<Object>(method, args)
              : null,
        );
    bool received = false;
    String failure = '配对未完成，请检查 Mac 是否已连接其他设备';
    setState(() => note = '正在验证 Mac…');
    try {
      await session.start(code, (v) {
        if (mounted && link == session) {
          received = true;
          paired = code;
          retries = 5;
          setState(() {
            values = v;
            final cpu = double.tryParse(
              (v['CPU'] ?? '').toString().replaceAll('%', ''),
            );
            if (cpu != null && cpu.isFinite) {
              samples = [...samples.skip(samples.length >= 24 ? 1 : 0), cpu];
            }
          });
        }
      });
    } on PlatformException catch (e) {
      failure = e.message ?? 'iOS 连接失败';
    } on SocketException catch (e) {
      final number = e.osError?.errorCode;
      final reason = switch (number) {
        61 || 111 => '连接被拒绝',
        65 || 51 || 113 || 101 => '网络不可达',
        60 || 110 => '连接超时',
        54 || 104 => '连接被重置',
        1 || 13 => '网络访问受限',
        _ => '网络连接失败',
      };
      failure = '$reason · ${code.split('|')[1]} · ${number ?? "未知"}';
    } on TimeoutException {
      failure = '连接超时 · ${code.split('|')[1]}';
    } on WebSocketException {
      failure = 'Mac 服务连接失败，请重新打开 RePad';
    } catch (_) {
      failure = '配对验证失败，请扫描 Mac 当前二维码';
    } finally {
      session.close();
      if (mounted && link == session) {
        if (retries > 0) {
          disconnect(
            keep: true,
            reason: paired != null ? '连接中断，正在自动重连…' : '正在重新尝试配对…',
          );
          retry = Timer(
            const Duration(seconds: 2),
            () => connect(code, retries: retries - 1),
          );
        } else {
          disconnect(reason: received ? null : failure);
        }
      }
    }
  }

  final points = <int, Offset>{};
  int count = 0;
  bool moved = false;
  Duration start = Duration.zero;
  void send(String s) {
    widget.onCommand?.call(s);
    if (values.isNotEmpty) link?.send(s);
  }

  bool shortcuts = false, inertia = true, armed = false, stopping = false;
  Duration? lastTap;
  Offset tapAt = Offset.zero, center = Offset.zero;
  Timer? coast;
  VelocityTracker? tracker;
  Duration lastScroll = Duration.zero;
  void glide(Duration at) {
    final v = tracker;
    tracker = null;
    if (!inertia || v == null || (at - lastScroll).inMilliseconds > 65) return;
    var d = v.getVelocity().pixelsPerSecond * (speed * .016);
    if (d.distance < 6) return;
    if (d.distance > 65) d = d * (65 / d.distance);
    coast = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      d = d * .90;
      if (d.distance < .7 || points.isNotEmpty || !mounted) {
        timer.cancel();
        return;
      }
      transmit(d, true);
    });
  }

  // Track displacement from the instant the last finger joined.
  Map<int, Offset> origins = {};
  String decision = '';
  double lastSpan = 0;
  Duration joined = Duration.zero;
  void beginMulti(Duration now) {
    origins = Map.of(points);
    decision = '';
    joined = now;
    lastSpan = count == 2
        ? (origins.values.first - origins.values.last).distance
        : 0;
  }

  Timer? hintTimer;
  String hint = '';
  void flash(String text) {
    hintTimer?.cancel();
    setState(() => hint = text);
    hintTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => hint = '');
    });
  }

  static const systemActions = {
    'leftSpace': '左侧桌面',
    'rightSpace': '右侧桌面',
    'mission': '调度中心',
    'desktop': '显示桌面',
  };
  void action(String name) {
    if (systemActions.containsKey(name)) flash('已识别 · ${systemActions[name]}');
    moved = true;
    tracker = null;
    send(name);
  }

  bool classify(Duration now, {bool lifting = false}) {
    if (tool != 0 ||
        dragging ||
        cancelled ||
        points.length != count ||
        count < 2) {
      return false;
    }
    if (decision == 'done' || count > 4) return true;
    if (count == 3 || decision == 'scroll') return false;
    final travel = [
      for (final entry in points.entries) entry.value - origins[entry.key]!,
    ];
    final avg = travel.reduce((a, b) => a + b) / count.toDouble();
    final dx = avg.dx.abs(), dy = avg.dy.abs();
    if (count == 4) {
      final base = origins.values.reduce((a, b) => a + b) / 4;
      final increase =
          points.entries
              .map(
                (e) =>
                    (e.value - base - avg).distance -
                    (origins[e.key]! - base).distance,
              )
              .reduce((a, b) => a + b) /
          4;
      String? key;
      if (increase > 17 &&
          increase > avg.distance * .85 &&
          travel.where((d) => d.distance > 8).length >= 3) {
        key = 'desktop';
      } else if (dx >= 32 &&
          dx > dy * 1.3 &&
          travel.where((d) => d.dx * avg.dx.sign > 12).length >= 3) {
        key = avg.dx < 0 ? 'rightSpace' : 'leftSpace';
      } else if (avg.dy <= -30 &&
          dy > dx * 1.3 &&
          travel.where((d) => d.dy < -12).length >= 3) {
        key = 'mission';
      }
      if (key != null) {
        decision = 'done';
        action(key);
      }
      return true;
    }
    final span = (points.values.first - points.values.last).distance;
    final change = span - lastSpan;
    final ms = (now - joined).inMilliseconds;
    final both = travel.every((d) => d.distance >= 2);
    if (decision == 'zoom' ||
        (change.abs() >= 18 &&
            change.abs() > avg.distance * 1.35 &&
            (both || lifting))) {
      decision = 'zoom';
      if (change.abs() >= 18) {
        action(change > 0 ? 'zoomIn' : 'zoomOut');
        lastSpan = span;
      }
      return true;
    }
    if (!both && !lifting && avg.distance < 16) return true;
    if (dx > dy * 1.8 && ms <= 300 && !stopping) {
      if (dx >= 58 &&
          dx * 1000 >= ms * 320 &&
          travel.every((d) => d.dx * avg.dx.sign > 20)) {
        decision = 'done';
        action(avg.dx > 0 ? 'back' : 'forward');
        return true;
      }
      if (!lifting && (ms < 120 || dx * 1000 >= ms * 320)) return true;
    }
    if (avg.distance >= 8) {
      decision = 'scroll';
      if (lifting) {
        moved = true;
        tracker = null;
        transmit(avg * speed, true);
        return true;
      }
    }
    return false;
  }

  bool cancelled = false;
  bool threeDrag = false;
  Offset remainder = Offset.zero;
  void down(PointerDownEvent e) {
    if (leftPointer != null && points.isNotEmpty) return;
    if (points.isNotEmpty && count >= 2) rightCandidate = false;
    if (points.isEmpty) kitten.currentState?.touch(e.localPosition);
    if (points.isEmpty) {
      rightCandidate = false;
      cancelled = false;
      threeDrag = false;
      count = 0;
      moved = false;
      start = e.timeStamp;
    }
    if (points.isEmpty) stopping = coast?.isActive ?? false;
    coast?.cancel();
    armed =
        points.isEmpty &&
        tool == 0 &&
        lastTap != null &&
        (e.timeStamp - lastTap!).inMilliseconds <= 320 &&
        (e.position - tapAt).distance < 34;
    lastTap = null;
    trace(e);
    points[e.pointer] = e.position;
    distanceAnchor = points.length == 1 ? e.position : null;
    if (points.length >= 4) grace?.cancel();
    if (points.length == 4 && !cancelled) {
      flash('已识别四指');
      tool = 0;
    }
    if (points.length >= 4 && tool == 0) {
      if (dragging) {
        send('up');
        dragging = false;
      }
      threeDrag = false;
      armed = false;
      moved = true;
      tracker = null;
    }
    if (threeDrag) {
      center = points.values.reduce((a, b) => a + b) / points.length.toDouble();
      return;
    }
    if (points.length > count) {
      remainder = Offset.zero;
      count = points.length;
      beginMulti(e.timeStamp);
      center = points.values.reduce((a, b) => a + b) / count.toDouble();
      tracker = null;
      if (tool == 1 || (tool == 0 && count == 2)) {
        tracker = VelocityTracker.withKind(e.kind)
          ..addPosition(e.timeStamp, center);
      }
      rightCandidate =
          count == 2 &&
          !dragging &&
          !moved &&
          !stopping &&
          (e.timeStamp - start).inMilliseconds <= 120 &&
          (points.values.first - points.values.last).distance >= 12;
      if (tool == 0 && count == 3 && !cancelled) {
        threeDrag = true;
        grace?.cancel();
        grace = Timer(const Duration(milliseconds: 120), startThree);
        moved = false;
      }
      if (tool == 2 && count == 1) {
        dragging = true;
        send('down');
      }
    }
  }

  void move(PointerMoveEvent e) {
    final p = points[e.pointer];
    if (p != null &&
        rightCandidate &&
        (e.position - (origins[e.pointer] ?? p)).distance > 7) {
      rightCandidate = false;
    }
    if (p == null ||
        cancelled ||
        (!threeDrag && points.length != count) ||
        points.length > 4 ||
        (threeDrag && !dragging && points.length < 3)) {
      return;
    }
    final scrolling =
        !dragging && !threeDrag && (tool == 1 || (tool == 0 && count == 2));
    points[e.pointer] = e.position;
    if (threeDrag && !dragging && (!allowThree || grace?.isActive == true)) {
      return;
    }
    if (classify(e.timeStamp)) return;
    final current =
        points.values.reduce((a, b) => a + b) / points.length.toDouble();
    final delta = current - center;
    final threshold = dragging || tool == 1
        ? 1
        : scrolling
        ? 8
        : threeDrag
        ? 2
        : (e.timeStamp - start).inMilliseconds <= 110
        ? 6
        : 3;
    if (!moved && delta.distance < threshold) return;
    center = current;
    if ((armed || threeDrag) && !dragging) {
      armed = false;
      dragging = true;
      send('down');
    }
    tracker?.addPosition(e.timeStamp, current);
    lastScroll = e.timeStamp;
    trace(e);
    final anchor = distanceAnchor;
    if ((values.isNotEmpty || widget.onCommand != null) &&
        count == 1 &&
        !scrolling &&
        !dragging &&
        anchor != null &&
        (e.position - anchor).distance >= 4) {
      final path = e.position - anchor;
      meters += Offset(path.dx / dpiX, path.dy / dpiY).distance * .0254;
      distanceAnchor = e.position;
      storeDistance ??= Timer(const Duration(seconds: 3), () {
        storeDistance = null;
        record();
      });
    }
    moved = true;
    if (points.keys.first == e.pointer) {
      kitten.currentState?.move(e.delta.distance, e.localPosition);
    }
    transmit(delta * speed, scrolling);
  }

  void transmit(Offset d, bool scrolling) {
    if (scrolling || dragging) {
      // Keep fractional pixels across events, including reversals.
      final total = remainder + d;
      d = Offset(total.dx.roundToDouble(), total.dy.roundToDouble());
      remainder = total - d;
      if (d == Offset.zero) return;
    }
    send('${scrolling ? "s" : "m"} ${d.dx} ${d.dy}');
  }

  void up(PointerEvent e) {
    if (!points.containsKey(e.pointer)) return;
    if (e is PointerCancelEvent) {
      final multi = count >= 3;
      setState(resetTouch);
      kitten.currentState?.release();
      if (multi) flash('系统中断触摸 · 可用单指双击拖拽');
      return;
    }
    if (e is PointerUpEvent && !threeDrag) classify(e.timeStamp, lifting: true);
    grace?.cancel();
    points.remove(e.pointer);
    if (threeDrag && points.isNotEmpty) {
      center = points.values.reduce((a, b) => a + b) / points.length.toDouble();
    }
    if (points.isEmpty && moved) glide(e.timeStamp);
    if (points.isEmpty) kitten.currentState?.release();
    if (dragging && leftPointer == null && points.isEmpty) {
      send('up');
      dragging = false;
    }

    if (points.isEmpty) {
      final elapsed = (e.timeStamp - start).inMilliseconds;
      final secondaryTap = count == 2 && rightCandidate && elapsed <= 300;
      rightCandidate = false;
      if (leftPointer == null && tool == 0 && !moved && !cancelled) {
        if (secondaryTap) {
          send('right');
        } else if (count == 1) {
          send('click');
          if (!armed && elapsed < 320) {
            lastTap = e.timeStamp;
            tapAt = e.position;
          }
        }
      }
      setState(() {
        if (tool == 2) tool = 0;
      });
      wake();
    }
  }

  Future<void> settings() async {
    coast?.cancel();
    lastTap = null;
    idle?.cancel();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          void change(VoidCallback f) {
            setState(f);
            refresh(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '触控板设置',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                  ExpansionTile(
                    leading: const Icon(Icons.touch_app_outlined),
                    title: const Text('手势操作说明'),
                    children: [
                      for (final row in const [
                        ('移动指针', '单指滑动'),
                        ('左键', '单指轻点，或点屏幕左侧的左键'),
                        ('选中文字', '按住左键，另一根手指滑动选字，松开左键结束'),
                        ('右键', '仅双指同时轻点一次，松手后恢复左键'),
                        ('滚动', '双指上下或缓慢横滑，轻触停止惯性'),
                        ('缩放', '双指张开放大，捏合缩小 · ⌘ + / −'),
                        ('前进与后退', '双指快速右滑后退、左滑前进 · 浏览器中使用'),
                        ('切换桌面', '四指左滑到右侧桌面，右滑到左侧桌面'),
                        ('调度中心', '四指向上滑动 · Control ↑'),
                        ('显示桌面', '四指向外张开 · F11，再做一次返回'),
                        ('单指拖拽', '原地轻点两次，第二次按住滑动，抬手放下'),
                        ('三指拖拽', '三指一起滑动。小米开启三指截屏时建议用单指拖拽'),
                      ])
                        ListTile(title: Text(row.$1), subtitle: Text(row.$2)),
                      if (link != null)
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final entry in systemActions.entries)
                              OutlinedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  send(entry.key);
                                  flash('已发送 · ${entry.value}');
                                },
                                child: Text(entry.value),
                              ),
                          ],
                        ),
                      SwitchListTile(
                        title: const Text('三指拖拽'),
                        subtitle: const Text('预留 120 毫秒等待第四指。关闭后可用单指双击拖拽。'),
                        value: allowThree,
                        onChanged: (v) => change(() => allowThree = v),
                      ),
                      SwitchListTile(
                        title: const Text('惯性滚动'),
                        value: inertia,
                        onChanged: (v) => change(() => inertia = v),
                      ),
                      SwitchListTile(
                        title: const Text('显示快捷按钮'),
                        subtitle: const Text('滚动和拖拽'),
                        value: shortcuts,
                        onChanged: (v) => change(() {
                          shortcuts = v;
                          tool = 0;
                        }),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('右侧 Mac 音量滑轨'),
                    subtitle: Text(
                      values['volume'] == null
                          ? '需要 Mac 端 1.5.0 或更新版本'
                          : values['volume'] == 'fixed'
                          ? '当前输出设备不支持音量调整'
                          : '上下滑动调整电脑音量',
                    ),
                    value: showVolume,
                    onChanged: (v) => change(() => showVolume = v),
                  ),
                  if (Platform.isAndroid)
                    SwitchListTile(
                      title: const Text('防止截屏'),
                      subtitle: const Text(
                        '仅保护 RePad 画面，同时限制录屏和投屏。系统仍可能拦截三指手势。',
                      ),
                      value: secure,
                      onChanged: (v) async {
                        final enabled = await window.invokeMethod<bool>(
                          'set',
                          v,
                        );
                        if (ctx.mounted && mounted) {
                          change(() => secure = enabled ?? true);
                        }
                      },
                    ),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('纯触控')),
                      ButtonSegment(value: 1, label: Text('智能')),
                      ButtonSegment(value: 2, label: Text('自定义背景')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => change(() {
                      mode = s.first;
                      save = false;
                    }),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final i in [0, 3, 1, 2])
                        ChoiceChip(
                          avatar: Icon(
                            [
                              Icons.local_florist_outlined,
                              Icons.wb_sunny_outlined,
                              Icons.nights_stay_outlined,
                              Icons.cottage_outlined,
                            ][i],
                            size: 18,
                          ),
                          label: Text(['春日窗台', '金秋窗台', '月夜', '猫咪小屋'][i]),
                          selected: mode != 2 && !save && scene == i,
                          onSelected: (_) => change(() {
                            scene = i;
                            save = false;
                            if (mode == 2) mode = 1;
                          }),
                        ),
                    ],
                  ),
                  if (mode == 2) ...[
                    const Text("选一种纯色，或点图片按钮选择相册照片"),
                    Wrap(
                      children: [
                        for (int i = 0; i < colors.length; i++)
                          IconButton(
                            onPressed: () => change(() {
                              mode = 2;
                              save = false;
                              color = i;
                              photo = '';
                            }),
                            icon: CircleAvatar(
                              backgroundColor: colors[i],
                              child: i == color && photo.isEmpty
                                  ? const Icon(Icons.check)
                                  : null,
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          onPressed: () async {
                            final f = await ImagePicker().pickImage(
                              source: ImageSource.gallery,
                              maxWidth: 2400,
                            );
                            if (f == null) return;
                            final dest =
                                '${(await getApplicationDocumentsDirectory()).path}/pad.jpg';
                            await f.saveTo(dest);
                            await FileImage(File(dest)).evict();
                            if (ctx.mounted) {
                              change(() {
                                photo = dest;
                                mode = 2;
                                save = false;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    if (photo.isNotEmpty)
                      Slider(
                        value: opacity,
                        onChanged: (v) => change(() => opacity = v),
                      ),
                  ],
                  const SizedBox(height: 14),
                  SwitchListTile(
                    title: const Text("猫咪陪伴"),
                    subtitle: const Text("连接后滑动抚摸 · 闲置 20 秒入睡"),
                    value: companion,
                    onChanged: (v) => change(() {
                      companion = v;
                      if (v) {
                        save = false;
                        if (mode == 0) mode = 1;
                      }
                    }),
                  ),
                  if (Platform.isAndroid && companion)
                    SwitchListTile(
                      title: const Text('抚摸呼噜声'),
                      subtitle: const Text('持续滑动时轻声播放，松手后停止'),
                      value: purring,
                      onChanged: (v) => change(() => purring = v),
                    ),
                  const Text('Agent 数据源'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final name in ['Codex', 'DeepSeek', '外部'])
                        ChoiceChip(
                          label: Text(name),
                          selected: agent == name,
                          onSelected: (_) => change(() {
                            agent = name;
                            if (!cards.contains('Agent')) cards.add('Agent');
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('指尖效果'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (int i = 0; i < 3; i++)
                        ChoiceChip(
                          label: Text(['关闭', '极光', '星尘'][i]),
                          selected: effect == i,
                          onSelected: (_) => change(() => effect = i),
                        ),
                    ],
                  ),
                  Text(
                    '单指移动累计约 $distance · 已跑完 ${(meters / 400).floor()} 圈 400 米跑道',
                  ),
                  ListTile(
                    title: const Text('指针速度'),
                    subtitle: const Text('同时调整指针、滚动和拖拽'),
                    trailing: Text('${speed.toStringAsFixed(1)} ×'),
                  ),
                  Slider(
                    value: speed,
                    min: .5,
                    max: 4,
                    onChanged: (v) => change(() => speed = v),
                  ),
                  if (mode != 0) ...[
                    const Text('按点选顺序显示组件'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final k in names)
                          FilterChip(
                            label: Text(k),
                            selected: cards.contains(k),
                            onSelected: (v) => change(() {
                              if (v) {
                                cards.add(k);
                              } else {
                                cards.remove(k);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                  SwitchListTile(
                    title: const Text('纯黑省电 · 空闲 30 秒调暗'),
                    value: save,
                    onChanged: (v) => change(() => save = v),
                  ),
                  if (link != null)
                    TextButton(
                      onPressed: () {
                        disconnect();
                        Navigator.pop(ctx);
                      },
                      child: const Text('断开连接'),
                    ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('完成'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) {
      wake();
      await persist();
    }
  }

  Widget tile(String k) {
    final now = DateTime.now();
    final value = switch (k) {
      '里程' => distance,
      '时间' =>
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      'Agent' =>
        agent == '外部'
            ? values['Agent']
            : values[agent] ?? (agent == 'Codex' ? values['Agent'] : null),
      _ => values[k],
    };
    final icon = switch (k) {
      '里程' => Icons.pets,
      'Agent' => Icons.auto_awesome,
      '时间' => Icons.schedule,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, color: amber, size: 15),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        k == 'Agent'
                            ? agent
                            : k == '里程'
                            ? '指尖里程'
                            : k,
                        style: const TextStyle(
                          fontSize: 13,
                          color: cocoa,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? '—',
                    style: const TextStyle(
                      fontSize: 21,
                      color: cocoa,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (k == 'CPU' && samples.length > 1)
            FractionallySizedBox(
              heightFactor: .58,
              child: CustomPaint(
                size: const Size(48, 28),
                painter: Trend(samples),
              ),
            ),
          if (k == '内存' && onlineMemory != null)
            SizedBox(
              width: 42,
              child: LinearProgressIndicator(
                value: onlineMemory,
                color: amber,
                backgroundColor: const Color(0xffefddbf),
              ),
            ),
        ],
      ),
    );
  }

  double? get onlineMemory {
    final total = double.tryParse('${values["memoryGB"]}');
    final used = double.tryParse('${values["内存"]}'.split(' ').first);
    if (total == null || used == null || total <= 0) return null;
    return (used / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final online = values.isNotEmpty;
    final dockHeight = (MediaQuery.sizeOf(context).height * .17).clamp(
      48.0,
      74.0,
    );
    final room = scene == 3 && !save && mode != 2;
    final time = TimeOfDay.now().format(context);
    return Scaffold(
      backgroundColor: const Color(0xfffff1dc),
      body: SafeArea(
        child: Listener(
          onPointerDown: (_) => wake(),
          child: Stack(
            children: [
              Positioned.fill(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (save || mode == 2)
                      ColoredBox(color: save ? Colors.black : colors[color])
                    else if (scene == 2)
                      RepaintBoundary(child: CustomPaint(painter: Night()))
                    else
                      Image.asset(
                        room
                            ? 'assets/scenes/room.png'
                            : scene == 0
                            ? 'assets/scenes/spring.png'
                            : 'assets/scenes/sun.png',
                        fit: BoxFit.cover,
                      ),
                    if (mode == 2 && !save && photo.isNotEmpty)
                      Image.file(
                        File(photo),
                        fit: BoxFit.cover,
                        opacity: AlwaysStoppedAnimation(opacity),
                        errorBuilder: (_, e, s) => const SizedBox(),
                      ),
                    if (online && companion && mode != 0 && !save)
                      IgnorePointer(
                        child: LayoutBuilder(
                          builder: (context, b) {
                            final w = b.maxWidth, h = b.maxHeight;
                            final rendered = w / 2.16 > h ? w / 2.16 : h;
                            final feet = room
                                ? h * .5 + rendered * .115
                                : h * .705;
                            final height = (room ? rendered * .43 : h * .435)
                                .clamp(0.0, h * .48);
                            return Stack(
                              children: [
                                Positioned(
                                  left: w * .5 - height * .91,
                                  width: height * 1.82,
                                  top: feet - height * .06,
                                  height: height * .1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(100),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x604d240e),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: feet - height - 12,
                                  height: height + 58,
                                  child: Kitten(key: kitten, sound: purring),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    if (effect != 0 && !save)
                      IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: Glow(sparks, effect)),
                        ),
                      ),
                    Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => touchEvent(e, down),
                      onPointerMove: (e) => touchEvent(e, move),
                      onPointerUp: (e) => touchEvent(e, up),
                      onPointerCancel: (e) => touchEvent(e, up),
                    ),
                    if (mode != 0 || !online)
                      Positioned(
                        left: 16,
                        top: 12,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: ivory,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.fiber_manual_record,
                                  size: 9,
                                  color: online ? apricot : cocoa,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  online
                                      ? values['input'] == 'denied'
                                            ? 'Mac 未授权辅助功能'
                                            : values['gestures'] == null
                                            ? '已连接 · 请更新 Mac 端'
                                            : 'RePad   /   Mac 已连接'
                                      : 'RePad',
                                  style: const TextStyle(
                                    color: cocoa,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (!online && widget.onCommand == null)
                      Positioned.fill(
                        top: 56,
                        bottom: mode != 0 && cards.isNotEmpty
                            ? dockHeight + 21
                            : 44,
                        left: 16,
                        right: 16,
                        child: Align(
                          alignment: const Alignment(-.75, -.34),
                          child: SingleChildScrollView(
                            child: Container(
                              key: const ValueKey('pairPanel'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white70),
                                color: const Color(0xedfff8e9),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '连接你的 Mac',
                                    style: TextStyle(
                                      fontSize: 26,
                                      color: cocoa,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 5,
                                      bottom: 18,
                                    ),
                                    child: Text(note),
                                  ),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: apricot,
                                      foregroundColor: Colors.black,
                                    ),
                                    onPressed:
                                        link == null &&
                                            !(retry?.isActive ?? false)
                                        ? scan
                                        : disconnect,
                                    icon: const Icon(Icons.qr_code_scanner),
                                    label: Text(
                                      link == null &&
                                              !(retry?.isActive ?? false)
                                          ? '扫码连接'
                                          : '取消连接',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (online && mode != 0 && !cards.contains('时间'))
                      Positioned(
                        top: 12,
                        right: 68,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ivory,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Text(
                                time,
                                style: const TextStyle(
                                  color: cocoa,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 7,
                      right: 12,
                      child: IconButton.filledTonal(
                        style: IconButton.styleFrom(
                          backgroundColor: ivory,
                          foregroundColor: cocoa,
                        ),
                        onPressed: settings,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ),
                    if (shortcuts && (online || widget.onCommand != null))
                      Positioned(
                        bottom: mode == 0 || cards.isEmpty ? 10 : 84,
                        right: 12,
                        child: Material(
                          color: const Color(0xe060321d),
                          borderRadius: BorderRadius.circular(26),
                          child: Row(
                            children: [
                              for (int i = 1; i <= 2; i++)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    backgroundColor: tool == i ? apricot : null,
                                    foregroundColor: tool == i
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                  onPressed: () {
                                    if (points.isNotEmpty) return;
                                    setState(() => tool = tool == i ? 0 : i);
                                  },
                                  icon: Icon(
                                    [
                                      Icons.swap_vert,
                                      Icons.pan_tool_alt_outlined,
                                    ][i - 1],
                                    size: 17,
                                  ),
                                  label: Text(['滚动', '拖拽'][i - 1]),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (mode != 0 && cards.isNotEmpty)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 9,
                  child: LayoutBuilder(
                    builder: (_, bounds) => IgnorePointer(
                      ignoring: bounds.maxWidth - 14 >= cards.length * 123,
                      child: Container(
                        height: dockHeight,
                        decoration: BoxDecoration(
                          color: ivory,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x305b3614),
                              blurRadius: 12,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: CustomPaint(
                          foregroundPainter: room ? Stitch() : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: LayoutBuilder(
                              builder: (ctx, b) => IgnorePointer(
                                ignoring: b.maxWidth >= cards.length * 123,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: cards.length,
                                  separatorBuilder: (_, i) =>
                                      const VerticalDivider(
                                        width: 1,
                                        indent: 12,
                                        endIndent: 12,
                                        color: Color(0x35a26837),
                                      ),
                                  itemBuilder: (_, i) => SizedBox(
                                    width:
                                        ((b.maxWidth - cards.length + 1) /
                                                cards.length)
                                            .clamp(122.0, b.maxWidth),
                                    child: tile(cards[i]),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (online &&
                  mode != 0 &&
                  showVolume &&
                  int.tryParse(values['volume'] ?? '') != null)
                Positioned(
                  right: 10,
                  top: 64,
                  bottom: shortcuts ? 145 : 90,
                  child: VolumeRail(
                    value: int.parse(values['volume']),
                    send: send,
                  ),
                ),
              if (online || widget.onCommand != null)
                Positioned(
                  left: 8,
                  top: 60,
                  bottom:
                      (mode == 0 ? 12.0 : dockHeight + 12) +
                      (shortcuts ? 55 : 0),
                  child: Center(
                    child: Listener(
                      key: const Key('leftButton'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => touchEvent(e, pressLeft),
                      onPointerUp: (e) => touchEvent(e, releaseLeft),
                      onPointerCancel: (e) => touchEvent(e, releaseLeft),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 90),
                        width: 50,
                        height: 104,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: leftPointer == null
                              ? const Color(0xe6fff7eb)
                              : apricot,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white70),
                        ),
                        child: FittedBox(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.mouse_outlined,
                                color: cocoa,
                                size: 21,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '左键',
                                style: TextStyle(
                                  color: cocoa,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (hint.isNotEmpty)
                Positioned(
                  top: 60,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(child: Chip(label: Text(hint))),
                  ),
                ),
              if (dim)
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xaa000000)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class VolumeRail extends StatefulWidget {
  final int value;
  final ValueChanged<String> send;
  const VolumeRail({super.key, required this.value, required this.send});
  @override
  State<VolumeRail> createState() => _VolumeRailState();
}

class _VolumeRailState extends State<VolumeRail> {
  double? preview;
  Timer? reset;
  @override
  void dispose() {
    reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = preview ?? widget.value.toDouble();
    return LayoutBuilder(
      builder: (ctx, b) {
        if (b.maxHeight < 86) return const SizedBox.shrink();
        return Center(
          child: Container(
            width: 46,
            height: b.maxHeight.clamp(86.0, 182.0),
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: ivory,
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: Colors.white),
            ),
            child: Column(
              children: [
                Icon(
                  v == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  color: cocoa,
                  size: 18,
                ),
                Expanded(
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: SliderTheme(
                      data: SliderTheme.of(ctx).copyWith(
                        trackHeight: 5,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 13,
                        ),
                      ),
                      child: Slider(
                        value: v,
                        max: 100,
                        activeColor: amber,
                        inactiveColor: const Color(0xffe8d4b7),
                        semanticFormatterCallback: (n) =>
                            'Mac 音量 ${n.round()}%',
                        onChanged: (n) {
                          reset?.cancel();
                          if (n.round() != v.round()) {
                            widget.send('volume ${n.round()}');
                          }
                          setState(() => preview = n);
                        },
                        onChangeEnd: (n) {
                          widget.send('volume ${n.round()}');
                          reset = Timer(const Duration(milliseconds: 1100), () {
                            if (mounted) setState(() => preview = null);
                          });
                        },
                      ),
                    ),
                  ),
                ),
                Text(
                  '${v.round()}%',
                  style: const TextStyle(
                    color: cocoa,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
