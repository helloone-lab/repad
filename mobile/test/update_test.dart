import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('delayed fourth finger cannot drag', (t) async {
    SharedPreferences.setMockInitialValues({});
    final c = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
    await t.pumpAndSettle();
    final fs = [
      for (int i = 0; i < 3; i++)
        await t.startGesture(Offset(150.0 + i * 80, 220), pointer: 40 + i),
    ];
    for (final f in fs) {
      await f.moveBy(const Offset(0, -18));
    }
    await t.pump(const Duration(milliseconds: 90));
    fs.add(await t.startGesture(const Offset(395, 220), pointer: 44));
    await t.pump(const Duration(milliseconds: 80));
    for (final f in fs) {
      await f.moveBy(const Offset(0, -45));
    }
    for (final f in fs) {
      await f.up();
    }
    expect(c, ['mission']);
    await t.pump(const Duration(seconds: 4));
    expect((await SharedPreferences.getInstance()).getDouble('meters') ?? 0, 0);
  });
  testWidgets('volume rail sends bounded commands', (t) async {
    final c = <String>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: VolumeRail(value: 56, send: c.add)),
      ),
    );
    await t.drag(find.byType(Slider), const Offset(0, -55));
    await t.pump(const Duration(seconds: 2));
    expect(c, isNotEmpty);
    expect(int.parse(c.last.split(' ').last), inInclusiveRange(57, 100));
  });
}
