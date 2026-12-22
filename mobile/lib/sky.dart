import 'dart:math';

import 'package:material_ui/material_ui.dart';

class Night extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, r = Random(43);
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xff091530),
            Color(0xff384962),
            Color(0xffe59862),
            Color(0xff15243e),
          ],
          stops: [0, .51, .79, 1],
        ).createShader(rect),
    );
    for (int i = 0; i < 145; i++) {
      c.drawCircle(
        Offset(r.nextDouble() * w, r.nextDouble() * h * .62),
        r.nextDouble() * .9 + .2,
        Paint()..color = Colors.white.withValues(alpha: r.nextDouble() * .7),
      );
    }
    final moon = Offset(w * .73, h * .39);
    c.drawCircle(
      moon,
      h * .35,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x77ffcfad), Color(0x00ffcfad)],
        ).createShader(Rect.fromCircle(center: moon, radius: h * .35)),
    );
    c.drawCircle(moon, h * .104, Paint()..color = const Color(0xffffe6c9));
    for (int i = 0; i < 4; i++) {
      final path = Path()..moveTo(0, h);
      for (int j = 0; j <= 180; j++) {
        final x = j / 180;
        final y =
            .57 +
            i * .096 +
            .084 * sin(x * 8 + i * 2) +
            .036 * sin(x * 22 + i) +
            .014 * cos(61 * x + i) +
            r.nextDouble() * .012;
        path.lineTo(x * w, y * h);
      }
      path
        ..lineTo(w, h)
        ..close();
      c.drawPath(
        path,
        Paint()
          ..color = const [
            Color(0xff6d6158),
            Color(0xff34486d),
            Color(0xff1c3150),
            Color(0xff102039),
          ][i],
      );
    }
  }

  @override
  bool shouldRepaint(Night oldDelegate) => false;
}

class Sparks extends ChangeNotifier {
  final clock = Stopwatch()..start();
  final dots = <(Offset, int, int)>[];
  void add(Offset p, int id) {
    dots.add((p, clock.elapsedMilliseconds, id));
    if (dots.length > 84) dots.removeAt(0);
    notifyListeners();
  }

  void tick() {
    dots.removeWhere((e) => clock.elapsedMilliseconds - e.$2 > 430);
    notifyListeners();
  }
}

class Glow extends CustomPainter {
  final Sparks sparks;
  final int style;
  Glow(this.sparks, this.style) : super(repaint: sparks);
  @override
  void paint(Canvas c, Size s) {
    final last = <int, Offset>{};
    final p = Paint()..strokeCap = StrokeCap.round;
    for (final (pos, t, id) in sparks.dots) {
      final a = (1 - (sparks.clock.elapsedMilliseconds - t) / 430).clamp(
        0.0,
        1.0,
      );
      final prev = last[id] ?? pos;
      if (style == 1) {
        c.drawLine(
          prev,
          pos,
          p
            ..strokeWidth = a * 13
            ..color = const Color(0xffff913a).withValues(alpha: .17 * a),
        );
        c.drawLine(
          prev,
          pos,
          p
            ..strokeWidth = a * 3
            ..color = const Color(0xfffff5bf).withValues(alpha: a),
        );
      } else {
        final o =
            pos +
            Offset(sin(t.toDouble()) * 16, cos(t.toDouble()) * 16) * (1 - a);
        c.drawCircle(
          o,
          a * 3,
          p..color = const Color(0xffffdf99).withValues(alpha: a),
        );
      }
      last[id] = pos;
    }
  }

  @override
  bool shouldRepaint(Glow oldDelegate) => style != oldDelegate.style;
}
