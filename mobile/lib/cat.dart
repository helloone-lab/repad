import 'dart:async';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

class Kitten extends StatefulWidget {
  final bool sound;
  const Kitten({super.key, this.sound = false});
  @override
  KittenState createState() => KittenState();
}

class KittenState extends State<Kitten> with SingleTickerProviderStateMixin {
  final frames = <String, ui.Image>{};
  ui.FragmentShader? shader;
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  Offset target = Offset.zero;
  static const audio = MethodChannel('repad/purr');
  Timer? silence;
  bool playing = false;
  void purr(bool value) {
    if (playing == value) return;
    playing = value;
    unawaited(
      audio
          .invokeMethod<void>(value ? 'play' : 'stop')
          .catchError((Object _) {}),
    );
  }

  @override
  void didUpdateWidget(Kitten oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.sound) purr(false);
  }

  Future<void> prepare() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('shaders/cat.frag');
      if (!mounted) return;
      shader = program.fragmentShader();
      for (final name in ['awake', 'naigai', 'paw', 'sleep']) {
        final data = await rootBundle.load('assets/cat/$name.png');
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          targetWidth: 1000,
        );
        final image = (await codec.getNextFrame()).image;
        codec.dispose();
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() => frames[name] = image);
      }
      clock.repeat();
    } catch (_) {
      /* Retain static poses if the renderer lacks runtime shaders. */
    }
  }

  void look(Offset? point) {
    if (point == null) return;
    final s = context.size;
    if (s == null) return;
    target = Offset(
      ((point.dx - s.width * .38) / 120).clamp(-1, 1).toDouble(),
      ((point.dy - s.height * .5) / 80).clamp(-1, 1).toDouble(),
    );
  }

  Timer? rest, nap;
  String pose = 'awake';
  double stroke = 0;
  @override
  void initState() {
    super.initState();
    prepare();
    scheduleNap();
  }

  void scheduleNap() {
    nap?.cancel();
    nap = Timer(const Duration(seconds: 20), () => showPose('sleep'));
  }

  void showPose(String next) {
    if (pose != next) setState(() => pose = next);
  }

  void touch([Offset? point]) {
    look(point);
    rest?.cancel();
    nap?.cancel();
    stroke = 0;
    showPose('awake');
  }

  void move(double distance, [Offset? point]) {
    look(point);
    stroke += distance;
    if (stroke >= 65 && widget.sound) {
      purr(true);
      silence?.cancel();
      silence = Timer(const Duration(milliseconds: 800), () => purr(false));
    }
    showPose(
      stroke >= 260
          ? 'paw'
          : stroke < 60
          ? 'awake'
          : 'naigai',
    );
  }

  void release() {
    target = Offset.zero;
    if (stroke == 0) showPose('naigai');
    rest?.cancel();
    rest = Timer(const Duration(milliseconds: 1250), () => showPose('awake'));
    scheduleNap();
  }

  @override
  void dispose() {
    rest?.cancel();
    nap?.cancel();
    silence?.cancel();
    purr(false);
    clock.dispose();
    shader?.dispose();
    for (final image in frames.values) {
      image.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          top: 12,
          bottom: 46,
          child: frames.length < 4
              ? Image.asset(
                  'assets/cat/$pose.png',
                  fit: BoxFit.contain,
                  semanticLabel: '奶盖',
                  cacheWidth: 1000,
                )
              : Center(
                  child: AspectRatio(
                    aspectRatio: 1.954,
                    child: RepaintBoundary(
                      child: Semantics(
                        label: '奶盖',
                        child: CustomPaint(painter: CatPainter(this)),
                      ),
                    ),
                  ),
                ),
        ),
        if (pose == 'paw' || pose == 'sleep')
          Align(
            alignment: const Alignment(.42, -.82),
            child: TweenAnimationBuilder<double>(
              key: ValueKey('badge-$pose'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.translate(
                offset: Offset(0, 14 * (1 - v)),
                child: Transform.scale(scale: v, child: child),
              ),
              child: pose == 'paw'
                  ? const Icon(
                      Icons.favorite,
                      color: Color(0xffff8198),
                      size: 30,
                    )
                  : const Text(
                      'z Z',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

class CatPainter extends CustomPainter {
  final KittenState state;
  CatPainter(this.state) : super(repaint: state.clock);
  @override
  bool shouldRepaint(CatPainter old) => true;
  @override
  void paint(Canvas c, Size s) {
    final t = state.clock.value * 12;
    final sleep = state.pose == 'sleep';
    final breath = (1 - math.cos(t * math.pi * 2 / (sleep ? 4 : 3))) / 2;
    final local = (t % 6) - 2;
    final flick = sleep || local < 0 || local > .48
        ? 0.0
        : math.sin(local * 26) * math.sin(local * math.pi / .48);
    final shader = state.shader!;
    final gaze = state.target;
    final values = [
      s.width,
      s.height,
      gaze.dx,
      gaze.dy,
      breath,
      flick,
      state.pose == 'awake' ? 1.0 : 0.0,
    ];
    for (int i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    shader.setImageSampler(0, state.frames[state.pose]!);
    c.drawRect(Offset.zero & s, Paint()..shader = shader);
  }
}
