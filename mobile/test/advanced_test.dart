import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final name in [
    'zoomIn',
    'zoomOut',
    'back',
    'forward',
    'leftSpace',
    'rightSpace',
    'mission',
    'desktop',
    'slow',
    'cancel',
  ]) {
    testWidgets(name, (t) async {
      SharedPreferences.setMockInitialValues({'inertia': false});
      final c = <String>[];
      await t.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
      await t.pumpAndSettle();
      final four = [
        'leftSpace',
        'rightSpace',
        'mission',
        'desktop',
      ].contains(name);
      final fingers = [
        for (int i = 0; i < (four ? 4 : 2); i++)
          await t.startGesture(Offset(180 + 80.0 * i, 180), pointer: 20 + i),
      ];
      for (int step = 1; step <= 8; step++) {
        for (int i = 0; i < fingers.length; i++) {
          final sign = i == 0 ? -1.0 : 1.0;
          final d = switch (name) {
            'desktop' => Offset(i < 2 ? -5 : 5, i.isEven ? -4 : 4),
            'zoomIn' => Offset(2 * sign, 0),
            'zoomOut' => Offset(-2 * sign, 0),
            'mission' => const Offset(0, -10),
            'rightSpace' || 'forward' => const Offset(-10, 0),
            'cancel' => const Offset(3, 0),
            _ => const Offset(10, 0),
          };
          await fingers[i].moveBy(
            d,
            timeStamp: Duration(
              milliseconds: step * (name == 'slow' ? 70 : 14),
            ),
          );
        }
      }
      for (final f in fingers) {
        if (name == 'cancel') {
          await f.cancel();
        } else {
          await f.up(timeStamp: const Duration(milliseconds: 600));
        }
      }
      if (name == 'slow') {
        expect(c, isNotEmpty);
        expect(c.every((s) => s.startsWith('s ')), isTrue);
      } else {
        expect(c, name == 'cancel' ? <String>[] : [name]);
      }
    });
  }

  testWidgets('four fingers from dock with one stationary finger', (t) async {
    SharedPreferences.setMockInitialValues({});
    final commands = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await t.pumpAndSettle();
    final fs = [
      for (int i = 0; i < 4; i++)
        await t.startGesture(Offset(150.0 + i * 80, 555), pointer: 40 + i),
    ];
    for (final f in fs.take(3)) {
      await f.moveBy(const Offset(0, -44));
    }
    for (final f in fs) {
      await f.up();
    }
    expect(commands, ['mission']);
    await t.pump(const Duration(seconds: 2));
  });
}
