import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

typedef NativeCall = Future<Object?> Function(
  String method,
  Map<String, Object> args,
);

class Link {
  static int nextId = 0;
  final int id = ++nextId;
  final NativeCall? native;
  Link({this.native});
  Stream<List<int>> nativeMessages() async* {
    while (!closed) {
      final data = await native!('read', {'id': id});
      if (data == null || closed) return;
      yield data as List<int>;
    }
  }

  final cipher = AesGcm.with256bits();
  late SecretKey key;
  WebSocket? socket;
  HttpClient? client;
  int tx = 0, rx = 0;
  bool closed = false;
  Future<void> queue = Future.value();
  Timer? beat;
  void close() {
    if (closed) return;
    closed = true;
    native?.call('close', {'id': id});
    beat?.cancel();
    socket?.close();
    client?.close(force: true);
  }

  void send(String msg) {
    queue = queue
        .then((_) async {
          if (closed) return;
          final box = await cipher.encrypt(
            utf8.encode('C${++tx} $msg'),
            secretKey: key,
          );
          if (closed) return;
          if (native != null) {
            await native!('send', {
              'id': id,
              'bytes': Uint8List.fromList(box.concatenation()),
            });
          } else {
            socket?.add(box.concatenation());
          }
        })
        .catchError((Object e) {
          close();
        });
  }

  Future<void> start(
    String code,
    void Function(Map<String, dynamic>) onData,
  ) async {
    final fields = code.split('|');
    if (fields.length != 3 ||
        fields.first != 'repad1' ||
        InternetAddress.tryParse(fields[1])?.type != InternetAddressType.IPv4) {
      throw FormatException();
    }
    final secret = base64Decode(fields.last);
    if (secret.length != 32) throw FormatException();
    late final Stream<dynamic> ws;
    if (native != null) {
      await native!('open', {
        'id': id,
        'host': fields[1],
      }).timeout(const Duration(seconds: 5));
      if (closed) return;
      ws = nativeMessages();
    } else {
      final http = client = HttpClient()..findProxy = (_) => 'DIRECT';
      final connection = socket = await WebSocket.connect(
        'ws://${fields[1]}:48732',
        customClient: http,
      ).timeout(const Duration(seconds: 5));
      if (closed) {
        connection.close();
        return;
      }
      ws = connection;
    }
    bool first = true;
    await for (final data in ws.timeout(const Duration(seconds: 6))) {
      if (closed) return;
      final bytes = data as List<int>;
      if (first) {
        if (bytes.length != 32) throw FormatException();
        key = SecretKey(
          (await Hmac.sha256().calculateMac(
            bytes,
            secretKey: SecretKey(secret),
          )).bytes,
        );
        first = false;
        send('hello');
        beat = Timer.periodic(const Duration(seconds: 2), (_) => send('ping'));
        continue;
      }
      final msg = utf8.decode(
        await cipher.decrypt(
          SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16),
          secretKey: key,
        ),
      );
      final prefix = 'S${++rx} ';
      if (!msg.startsWith(prefix)) throw FormatException();
      onData(jsonDecode(msg.substring(prefix.length)));
    }
  }
}
