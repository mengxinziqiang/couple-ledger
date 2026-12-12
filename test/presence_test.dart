// 配对心跳与双向断开协议测试：flutter test test/presence_test.dart
// 验证 /presence 的互认判定与 /unpair 通知，纯 HTTP 协议层，不碰数据库。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

void main() {
  test('心跳能识别双方互认与对方已解除，unpair 触发对方断开回调', () async {
    // 服务端状态模拟：peerIp 为本机记住的对方 IP；unpaired 回调计数。
    String? serverPeerIp = '10.0.0.2';
    int unpairedCalls = 0;

    final handler = Pipeline().addHandler((Request request) async {
      var path = request.url.path;
      if (!path.startsWith('/')) path = '/$path';
      final headers = {'content-type': 'application/json; charset=utf-8'};

      if (path == '/presence' && request.method == 'GET') {
        final callerIp = request.url.queryParameters['ip'] ?? '';
        final stillPaired = serverPeerIp != null && serverPeerIp!.isNotEmpty &&
            (callerIp.isEmpty || callerIp == serverPeerIp);
        return Response.ok(
            jsonEncode({'ok': true, 'paired': stillPaired, 'avatar': '🙂'}),
            headers: headers);
      }

      if (path == '/unpair' && request.method == 'POST') {
        serverPeerIp = null;
        unpairedCalls++;
        return Response.ok(jsonEncode({'ok': true}), headers: headers);
      }

      return Response.notFound('not found', headers: headers);
    });

    final server =
        await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 18767);
    final client = http.Client();
    final base = 'http://127.0.0.1:${server.port}';

    try {
      // 对方仍配对我方 → paired=true
      var resp = await client.get(Uri.parse('$base/presence?ip=10.0.0.2'));
      expect(jsonDecode(resp.body)['paired'], true);

      // 对方记住的 IP 与调用方不符 → paired=false（对方已和别人配对/已解除）
      resp = await client.get(Uri.parse('$base/presence?ip=10.0.0.99'));
      expect(jsonDecode(resp.body)['paired'], false);

      // 我方主动解除 → 通知对方，对方清除配对并触发回调
      resp = await client.post(Uri.parse('$base/unpair'));
      expect(resp.statusCode, 200);
      expect(unpairedCalls, 1);
      expect(serverPeerIp, isNull);

      // 对方解除后再心跳 → paired=false
      resp = await client.get(Uri.parse('$base/presence?ip=10.0.0.2'));
      expect(jsonDecode(resp.body)['paired'], false);
    } finally {
      client.close();
      await server.close(force: true);
    }
  });
}
