// 配对校验测试：flutter test test/pairing_guard_test.dart
// 验证「对方未配对 / 调用方 IP 不符时拒绝同步，合法配对对象放行」。
// 复刻 sync_service.dart 的 /bills、/merge 校验逻辑，纯 HTTP 协议层。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

void main() {
  test('未配对、IP 不符均拒绝读写账单；配对的对方可正常同步', () async {
    // serverPeerIp 为 null 表示「服务端未配对」；非 null 表示记住的配对对象 IP。
    String? serverPeerIp;
    final headers = {'content-type': 'application/json; charset=utf-8'};

    bool isPairedCaller(Request request) {
      final mine = serverPeerIp;
      if (mine == null || mine.isEmpty) return false;
      final caller = request.url.queryParameters['ip'] ?? '';
      return caller.isNotEmpty && caller == mine;
    }

    final handler = Pipeline().addHandler((Request request) async {
      var path = request.url.path;
      if (!path.startsWith('/')) path = '/$path';

      if (path == '/bills' && request.method == 'GET') {
        if (!isPairedCaller(request)) {
          return Response.forbidden(jsonEncode({'ok': false, 'error': 'not_paired'}),
              headers: headers);
        }
        return Response.ok(jsonEncode(<dynamic>[]), headers: headers);
      }
      if (path == '/merge' && request.method == 'POST') {
        if (!isPairedCaller(request)) {
          return Response.forbidden(jsonEncode({'ok': false, 'error': 'not_paired'}),
              headers: headers);
        }
        await request.readAsString();
        return Response.ok(jsonEncode({'ok': true}), headers: headers);
      }
      return Response.notFound('not found', headers: headers);
    });

    final server =
        await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 0);
    final client = http.Client();
    final base = 'http://127.0.0.1:${server.port}';

    try {
      // 1) 对方未配对：GET /bills 应被拒 403
      var resp = await client.get(Uri.parse('$base/bills?ip=10.0.0.7'));
      expect(resp.statusCode, 403, reason: '对方未配对时必须拒绝读账单');
      expect(jsonDecode(resp.body)['error'], 'not_paired');

      // 2) 对方未配对：POST /merge 也应被拒 403
      resp = await client.post(Uri.parse('$base/merge?ip=10.0.0.7'), body: '[]');
      expect(resp.statusCode, 403, reason: '对方未配对时必须拒绝写账单');

      // 3) 对方已配对，但调用方不是它的配对对象：拒绝
      serverPeerIp = '10.0.0.7';
      resp = await client.get(Uri.parse('$base/bills?ip=10.0.0.99'));
      expect(resp.statusCode, 403, reason: 'IP 不符的陌生人必须被拒绝');

      // 4) 对方已配对，调用方正是配对对象：放行
      resp = await client.get(Uri.parse('$base/bills?ip=10.0.0.7'));
      expect(resp.statusCode, 200, reason: '配对的对方应能正常读账单');
      resp = await client.post(Uri.parse('$base/merge?ip=10.0.0.7'), body: '[]');
      expect(resp.statusCode, 200, reason: '配对的对方应能正常写账单');

      // 5) 对方解除配对后，即使之前的「配对对象」再来，也被拒
      serverPeerIp = null;
      resp = await client.get(Uri.parse('$base/bills?ip=10.0.0.7'));
      expect(resp.statusCode, 403, reason: '对方解除配对后必须立即拒绝');
    } finally {
      client.close();
      await server.close(force: true);
    }
  });
}
