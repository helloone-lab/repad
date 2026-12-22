import 'package:material_ui/material_ui.dart';

const cocoa = Color(0xff512d1c),
    amber = Color(0xffdf741e),
    ivory = Color(0xf5fff6e2);

class Trend extends CustomPainter {
  final List<double> samples;
  Trend(this.samples);
  @override
  void paint(Canvas c, Size s) {
    if (samples.length < 2) return;
    final line = Path();
    for (int i = 0; i < samples.length; i++) {
      final x = s.width * i / (samples.length - 1),
          y = s.height * (1 - samples[i].clamp(0, 100) / 100);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    c.drawPath(
      line,
      Paint()
        ..color = amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    c.drawPath(
      line
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      Paint()..color = const Color(0x20ff9f32),
    );
  }

  @override
  bool shouldRepaint(Trend old) => samples != old.samples;
}

class Stitch extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & s).deflate(4),
          const Radius.circular(16),
        ),
      );
    final p = Paint()
      ..color = const Color(0x99c37b43)
      ..style = PaintingStyle.stroke;
    for (final metric in outline.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 7) {
        c.drawPath(metric.extractPath(d, d + 4), p);
      }
    }
  }

  @override
  bool shouldRepaint(Stitch old) => false;
}
