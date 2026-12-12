// 临时集成测试：验证 shelf 服务的路由与 HTTP 客户端请求是否匹配。
// 目的是定位「配对成功后 GET /bills 返回 404」的根因。
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main() async {
  final headers = {
    'Access-Control-Allow-Origin': '*',
    'content-type': 'application/json; charset=utf-8',
  };

  final handler = Pipeline().addHandler((Request request) async {
    // 复刻 sync_service.dart 修复后的路径规范化逻辑。
    var path = request.url.path;
    if (!path.startsWith('/')) path = '/$path';
    stdout.writeln('  [server] ${request.method} raw="${request.url.path}" -> "$path"');
    if (path == '/hello' && request.method == 'GET') {
      return Response.ok(
          jsonEncode({'ok': true, 'code': '123456', 'avatar': '💑', 'v': 1}),
          headers: headers);
    }
    if (path == '/pair' && request.method == 'POST') {
      return Response.ok(jsonEncode({'avatar': '💑', 'code': '123456'}),
          headers: headers);
    }
    if (path == '/profile' && request.method == 'GET') {
      return Response.ok(jsonEncode({'avatar': '💑'}), headers: headers);
    }
    if (path == '/presence' && request.method == 'GET') {
      return Response.ok(jsonEncode({'ok': true, 'paired': true, 'avatar': '💑'}),
          headers: headers);
    }
    if (path == '/unpair' && request.method == 'POST') {
      return Response.ok(jsonEncode({'ok': true}), headers: headers);
    }
    if (path == '/bills' && request.method == 'GET') {
      return Response.ok(jsonEncode(<dynamic>[]), headers: headers);
    }
    if (path == '/merge' && request.method == 'POST') {
      return Response.ok(jsonEncode({'ok': true}), headers: headers);
    }
    return Response.notFound('not found', headers: headers);
  });

  final server =
      await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 18765);
  final client = http.Client();
  const base = 'http://127.0.0.1:18765';

  final checks = <String, Future<http.Response>>{
    'GET  /hello': client.get(Uri.parse('$base/hello')),
    'GET  /bills': client.get(Uri.parse('$base/bills')),
    'GET  /profile': client.get(Uri.parse('$base/profile')),
    'GET  /presence': client.get(Uri.parse('$base/presence?ip=1.2.3.4')),
    'POST /pair': client
        .post(Uri.parse('$base/pair'), headers: headers, body: '{}'),
    'POST /unpair': client.post(Uri.parse('$base/unpair'), headers: headers),
    'POST /merge': client
        .post(Uri.parse('$base/merge'), headers: headers, body: '[]'),
    'GET  /nope': client.get(Uri.parse('$base/nope')),
  };

  stdout.writeln('=== 路由测试结果 ===');
  for (final entry in checks.entries) {
    final resp = await entry.value;
    stdout.writeln('${entry.key} -> ${resp.statusCode}');
  }

  await server.close(force: true);
  client.close();
}
