import 'dart:async';

import "package:material_ui/material_ui.dart";
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('one secondary tap cannot affect later tab clicks', (t) async {
    SharedPreferences.setMockInitialValues({});
    final c = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
    await t.pumpAndSettle();
    const p = Offset(260, 140);
    for (final ms in [90, 400]) {
      final a = await t.startGesture(p);
      final b = await t.startGesture(p + const Offset(45, 0));
      await a.up(timeStamp: Duration(milliseconds: ms));
      await b.up(timeStamp: Duration(milliseconds: ms + 5));
      await t.tapAt(p);
      await t.tapAt(p);
    }
    expect(c, ['right', 'click', 'click', 'click', 'click']);
  });

  testWidgets('tab tap tolerates finger jitter after pointing', (t) async {
    SharedPreferences.setMockInitialValues({});
    final commands = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await t.pumpAndSettle();
    const p = Offset(260, 140);
    final point = await t.startGesture(p);
    await point.moveBy(const Offset(22, 0));
    await point.up();
    commands.clear();
    final tap = await t.startGesture(p);
    await tap.moveBy(const Offset(4, 3));
    await tap.up(timeStamp: const Duration(milliseconds: 95));
    expect(commands, ['click']);
  });

  testWidgets('single tap stops inertia and still clicks once', (t) async {
    SharedPreferences.setMockInitialValues({});
    final commands = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await t.pumpAndSettle();
    final dynamic pad = t.state(find.byType(Pad));
    pad.coast = Timer(const Duration(seconds: 1), () => commands.add('coast'));
    await t.tapAt(const Offset(300, 160));
    await t.pump(const Duration(seconds: 1));
    expect(commands, ['click']);
  });

  testWidgets('drag cancel with missing finger lifts restores pointer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = <String>[];
    await tester.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
    await tester.pumpAndSettle();
    final fingers = [
      for (int i = 0; i < 3; i++)
        await tester.startGesture(Offset(230.0 + i * 40, 175)),
    ];
    await tester.pump(const Duration(milliseconds: 130));
    await fingers.first.moveBy(const Offset(36, 0));
    await fingers.first.cancel();
    final fresh = await tester.startGesture(const Offset(325, 165));
    await fresh.moveBy(const Offset(24, 0));
    await fresh.up();
    for (final f in fingers.skip(1)) {
      await f.up();
    }
    expect(c.map((v) => v.split(' ').first), ['down', 'm', 'up', 'm']);
  });
  testWidgets('left button holds selection across finger lifts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = <String>[];
    await tester.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
    await tester.pumpAndSettle();
    final button = tester.getCenter(find.byKey(const Key('leftButton')));
    await tester.tapAt(button);
    final left = await tester.startGesture(button);
    for (int i = 0; i < 2; i++) {
      final finger = await tester.startGesture(const Offset(330, 170));
      await finger.moveBy(const Offset(30, 0));
      await finger.up();
    }
    await left.cancel();
    await tester.tapAt(const Offset(330, 170));
    expect(c.map((v) => v.split(' ').first), [
      'down',
      'up',
      'down',
      'm',
      'm',
      'up',
      'click',
    ]);
  });

  testWidgets('pairing and settings', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 360);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: Pad()));
    await tester.pumpAndSettle();
    expect(find.text('扫码连接'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纯触控'));
    await tester.pumpAndSettle();
    expect(find.text('CPU'), findsNothing);
  });

  testWidgets('tap, secondary click, scroll and drag', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final commands = <String>[];
    await tester.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await tester.pumpAndSettle();
    const p = Offset(50, 100);
    await tester.tapAt(p);
    for (int n in [2, 2, 3]) {
      final fingers = [
        for (int i = 0; i < n; i++)
          await tester.startGesture(p + Offset(30.0 * i, 0), pointer: i + 1),
      ];
      if (commands.length >= 2) await fingers.first.moveBy(const Offset(0, 20));
      if (n == 3) await tester.pump(const Duration(milliseconds: 125));
      for (final f in fingers) {
        await f.up();
      }
    }
    expect(commands.map((c) => c.split(' ').first), [
      'click',
      'right',
      's',
      'down',
      'm',
      'up',
    ]);
  });

  testWidgets('single finger controls', (tester) async {
    SharedPreferences.setMockInitialValues({'shortcuts': true});
    final commands = <String>[];
    await tester.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await tester.pumpAndSettle();
    for (final label in ['滚动', '拖拽']) {
      await tester.tap(find.text(label));
      await tester.pump();
      final f = await tester.startGesture(const Offset(50, 100));
      await f.moveBy(const Offset(0, 12));
      await f.up();
      await tester.pump();
    }
    expect(find.text('右键'), findsNothing);
    await tester.tapAt(const Offset(50, 100));
    expect(commands.map((c) => c.split(' ').first), [
      's',
      'down',
      'm',
      'up',
      'click',
    ]);
  });

  testWidgets('small deltas accumulate and follow speed', (tester) async {
    SharedPreferences.setMockInitialValues({'speed': 2.0, 'shortcuts': true});
    final commands = <String>[];
    await tester.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await tester.pumpAndSettle();
    for (final label in ['滚动', '拖拽']) {
      await tester.tap(find.text(label));
      await tester.pump();
      commands.clear();
      final finger = await tester.startGesture(const Offset(50, 100));
      for (int i = 0; i < 40; i++) {
        await finger.moveBy(const Offset(0, .25));
      }
      await finger.up();
      await tester.pump();
      final total = commands
          .where((s) => s.contains(' '))
          .fold<double>(0, (a, s) => a + double.parse(s.split(' ').last));
      expect(total, 20);
    }
  });

  testWidgets('button-free drag and two finger scroll match pointer speed', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'speed': 2.0});
    final c = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
    await t.pumpAndSettle();
    expect(find.text('拖拽'), findsNothing);
    const p = Offset(50, 100);
    await t.tapAt(p);
    final f = await t.startGesture(p);
    await f.moveBy(const Offset(10, 0));
    await f.up();
    expect(c, ['click', 'down', 'm 20.0 0.0', 'up']);
    c.clear();
    final a = await t.startGesture(p, pointer: 20);
    final b = await t.startGesture(p + const Offset(50, 0), pointer: 21);
    for (final g in [a, b]) {
      await g.moveBy(const Offset(0, 10));
    }
    await a.up();
    await b.up();
    expect(c, ['s 0.0 20.0']);
  });

  for (final old in [false, true]) {
    testWidgets('spring and 2.2x, upgrade=$old', (t) async {
      SharedPreferences.setMockInitialValues(old ? {'speed': 1.4} : {});
      final commands = <String>[];
      await t.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
      await t.pumpAndSettle();
      expect(
        find.image(const AssetImage('assets/scenes/spring.png')),
        findsOneWidget,
      );
      final finger = await t.startGesture(const Offset(50, 100));
      await finger.moveBy(const Offset(10, 0));
      await finger.up();
      expect(commands, ['m 22.0 0.0']);
    });
  }

  testWidgets('two finger jitter, long press, partial lift and system cancel', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: c.add)));
    await t.pumpAndSettle();
    const p = Offset(50, 100);
    final a = await t.startGesture(p, pointer: 10);
    final b = await t.startGesture(p + const Offset(40, 0), pointer: 11);
    await a.moveBy(const Offset(4, 0));
    await b.moveBy(const Offset(4, 0));
    await a.up();
    await b.up();
    final one = await t.startGesture(p, pointer: 12);
    await one.up(timeStamp: const Duration(milliseconds: 600));
    expect(c, ['right', 'click']);
    c.clear();
    final fingers = [
      for (int i = 0; i < 3; i++)
        await t.startGesture(p + Offset(i * 40.0, 0), pointer: 20 + i),
    ];
    await fingers.first.moveBy(const Offset(12, 0));
    await t.pump(const Duration(milliseconds: 125));
    await fingers.first.up();
    await fingers[1].moveBy(const Offset(10, 0));
    await fingers[1].cancel();
    await fingers[2].up();
    expect(c.map((v) => v.split(' ').first), ['down', 'm', 'm', 'up']);
  });

  testWidgets('Safari tab taps never become secondary clicks', (t) async {
    SharedPreferences.setMockInitialValues({});
    final commands = <String>[];
    await t.pumpWidget(MaterialApp(home: Pad(onCommand: commands.add)));
    await t.pumpAndSettle();
    const p = Offset(60, 100);
    for (final ms in [50, 499, 500, 750, 1200]) {
      final f = await t.startGesture(p);
      await f.up(timeStamp: Duration(milliseconds: ms));
    }
    final a = await t.startGesture(p, pointer: 30);
    final b = await t.createGesture(pointer: 31);
    await b.down(
      p + const Offset(40, 0),
      timeStamp: const Duration(milliseconds: 220),
    );
    await b.up(timeStamp: const Duration(milliseconds: 240));
    await a.up(timeStamp: const Duration(milliseconds: 260));
    expect(commands, List.filled(5, 'click'));
  });
}
