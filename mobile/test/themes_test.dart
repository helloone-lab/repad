import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final scene in [0, 3]) {
    testWidgets('landscape theme $scene', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(640, 320);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({'scene': scene});
      await t.pumpWidget(const MaterialApp(home: Pad()));
      await t.pumpAndSettle();
      expect(
        find.image(
          AssetImage(
            scene == 0 ? 'assets/scenes/spring.png' : 'assets/scenes/room.png',
          ),
        ),
        findsOneWidget,
      );
      final panel = t.getRect(find.byKey(const ValueKey('pairPanel')));
      expect(panel.center.dy, lessThan(160));
      expect(panel.top, greaterThanOrEqualTo(56));
      expect(panel.bottom, lessThan(250));
      expect(find.text('扫码连接').hitTestable(), findsOneWidget);
      expect(find.text('CPU'), findsOneWidget);
      expect(find.text('指尖里程'), findsOneWidget);
      await t.tap(find.byIcon(Icons.tune_rounded));
      await t.pumpAndSettle();
      expect(find.text('猫咪小屋'), findsOneWidget);
      expect(find.text('春日窗台'), findsOneWidget);
    });
  }
}
