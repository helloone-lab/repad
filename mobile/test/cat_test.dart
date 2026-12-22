import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/cat.dart';

void main() {
  testWidgets('奶盖抚摸、举爪、入睡和唤醒', (t) async {
    final key = GlobalKey<KittenState>();
    await t.pumpWidget(MaterialApp(home: Kitten(key: key)));
    final cat = key.currentState!;
    cat.touch();
    cat.move(10, const Offset(600, 150));
    expect(cat.pose, "awake");
    expect(cat.target.dx, greaterThan(0));
    cat.move(60);
    expect(cat.pose, 'naigai');
    cat.move(260);
    expect(cat.pose, 'paw');
    cat.release();
    await t.pump(const Duration(seconds: 2));
    expect(cat.pose, 'awake');
    await t.pump(const Duration(seconds: 19));
    expect(cat.pose, 'sleep');
    cat.touch();
    expect(cat.pose, 'awake');
    await t.pumpWidget(const SizedBox());
  });
}
