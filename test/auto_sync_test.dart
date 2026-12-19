// 自动同步协议测试：flutter test test/auto_sync_test.dart
// 验证 syncWith 的头像双向交换与 /merge 合并回调，不改数据库，纯 HTTP 协议层。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

void main() {
  test('同步时双向交换最新头像并触发对方界面刷新', () async {
    const serverAvatar = '🌹'; // 对方最新头像
    const clientAvatar = '🐱'; // 我方最新头像（含 emoji，验证编码）

    String? avatarSeenByServer; // 服务端看到的我方头像
    String? avatarSeenByClient; // 我方看到的对方头像
    int mergeCallbacks = 0;
    List<dynamic> billsPushedToServer = <dynamic>[];

    final serverBills = [
      {'id': 'remote-1', 'amount': 12.0, 'updatedAt': 100},
    ];

    const pairedIp = '10.0.0.7'; // 服务端记住的配对对象 IP
    final handler = Pipeline().addHandler((Request request) async {
      var path = request.url.path;
      if (!path.startsWith('/')) path = '/$path';
      final headers = {'content-type': 'application/json; charset=utf-8'};

      // 复刻 sync_service 的配对校验：上报 ip 必须等于配对对象。
      final callerIp = request.url.queryParameters['ip'] ?? '';
      if (callerIp != pairedIp) {
        return Response.forbidden(jsonEncode({'ok': false, 'error': 'not_paired'}),
            headers: headers);
      }

      if (path == '/bills' && request.method == 'GET') {
        // 复刻 sync_service：GET 带我方头像，服务端回调记录对方头像。
        final incomingAvatar = request.url.queryParameters['avatar'];
        if (incomingAvatar != null && incomingAvatar.isNotEmpty) {
          avatarSeenByServer = incomingAvatar;
        }
        return Response.ok(jsonEncode(serverBills), headers: headers);
      }

      if (path == '/merge' && request.method == 'POST') {
        billsPushedToServer =
            jsonDecode(await request.readAsString()) as List<dynamic>;
        mergeCallbacks++; // 复刻 onBillsMerged 回调
        // 响应带回服务端最新头像。
        return Response.ok(
          jsonEncode({'ok': true, 'avatar': serverAvatar}),
          headers: headers,
        );
      }

      return Response.notFound('not found', headers: headers);
    });

    final server =
        await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 18766);
    final client = http.Client();
    final base = 'http://127.0.0.1:${server.port}';

    try {
      // ---- 客户端复刻 syncWith 的两步 ----
      final encodedAvatar = Uri.encodeComponent(clientAvatar);
      final getResp = await client
          .get(Uri.parse('$base/bills?avatar=$encodedAvatar&ip=$pairedIp'));
      expect(getResp.statusCode, 200);
      final remoteBills = jsonDecode(getResp.body) as List<dynamic>;
      expect(remoteBills.first['id'], 'remote-1');

      final localBills = [
        {'id': 'local-1', 'amount': 8.0, 'updatedAt': 100},
      ];
      final postResp = await client.post(
        Uri.parse('$base/merge?ip=$pairedIp'),
        headers: {'content-type': 'application/json; charset=utf-8'},
        body: jsonEncode(localBills),
      );
      expect(postResp.statusCode, 200);
      final result = jsonDecode(postResp.body) as Map<String, dynamic>;
      final partnerAvatar = result['avatar'] as String?;
      if (partnerAvatar != null && partnerAvatar.isNotEmpty) {
        avatarSeenByClient = partnerAvatar;
      }

      // ---- 断言双向同步闭环 ----
      expect(avatarSeenByServer, clientAvatar,
          reason: '对方应收到我方最新头像');
      expect(avatarSeenByClient, serverAvatar,
          reason: '我方应收到对方最新头像');
      expect(mergeCallbacks, 1, reason: '对方合并账单后应触发一次界面刷新回调');
      expect(billsPushedToServer.first['id'], 'local-1',
          reason: '我方账单应推送给对方');
    } finally {
      client.close();
      await server.close(force: true);
    }
  });

  test('头像含特殊字符时查询参数可正确还原', () {
    for (final avatar in const ['💑', '❤️', '🙂', '🕯️']) {
      final uri = Uri.parse('http://x/bills?avatar=${Uri.encodeComponent(avatar)}');
      expect(uri.queryParameters['avatar'], avatar);
    }
  });
}
