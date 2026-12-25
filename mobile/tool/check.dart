import 'dart:io';

import 'package:mobile/link.dart';

Future<void> main(List<String> args) async {
  final link = Link();
  bool received = false;
  await link.start(File(args.single).readAsStringSync().trim(), (v) {
    if (v['内存'] == null) throw StateError('No memory value');
    if (received) return;
    received = true;
    for (final cmd in [
      'zoomIn',
      'zoomOut',
      'back',
      'forward',
      'leftSpace',
      'rightSpace',
      'mission',
      'desktop',
    ]) {
      link.send(cmd);
    }
    link.send('m 10 5');
    link.send('s 0 8');
    link.send('click');
    link.send('right');
    link.send('click');
    link.send('finishTest');
  });
  link.close();
  if (!received) throw StateError('Handshake failed');
}
