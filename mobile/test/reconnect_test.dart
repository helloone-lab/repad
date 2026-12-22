import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile/main.dart';
import 'package:mobile/link.dart';

class TestLink extends Link {
  final end = Completer<void>();
  @override
  Future<void> start(String code, void Function(Map<String, dynamic>) onData) {
    onData({'CPU': '5%'});
    return end.future;
  }

  @override
  void close() {
    if (!end.isCompleted) end.complete();
  }
}

void main() {
  testWidgets('foreground loss reconnects and cancellation stops retries', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final sessions = <TestLink>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Pad(
          linkFactory: () {
            final session = TestLink();
            sessions.add(session);
            return session;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final dynamic state = tester.state(find.byType(Pad));
    state.connect('test');
    await tester.pump();
    sessions.first.close();
    await tester.pumpAndSettle();
    expect(find.text('连接中断，正在自动重连…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(sessions.length, 2);
    sessions.last.close();
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消连接'));
    await tester.pump(const Duration(seconds: 5));
    expect(sessions.length, 2);
    expect(find.text('扫码连接'), findsOneWidget);
  });
}
