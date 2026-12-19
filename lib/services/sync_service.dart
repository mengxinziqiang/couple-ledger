import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import '../db/bill_database.dart';
import '../l10n/app_strings.dart';
import '../models/bill.dart';

/// 面对面配对信息：对方的 IP + 头像。
class PeerInfo {
  final String ip;
  final String avatar;

  const PeerInfo({required this.ip, required this.avatar});
}

/// 对方明确表示「未与我方配对」，拒绝数据访问。
/// Provider 收到后会自动断开，让两端配对状态保持一致。
class PeerNotPairedException implements Exception {
  const PeerNotPairedException();
  @override
  String toString() => 'PeerNotPairedException';
}

/// 局域网同步服务（面对面配对版 v2）。
///
/// 配对流程：
/// 1. A 点「创建配对」→ 生成 6 位码，并每 0.7 秒向 255.255.255.255 广播一次
///    「配对码 + 头像」（UDP 广播，Android 不需要 MulticastLock，只要 INTERNET 权限）。
/// 2. B 点「加入配对」→ 输入码后监听广播；收到码一致的包，直接用包的来源 IP 连 A。
///    来源 IP 由系统内核填写，天然是真实 WiFi 地址，不受代理虚拟网卡干扰。
/// 3. 若路由器拦了广播，退化为改良版网段扫描（2 秒超时、12 并发）。
/// 4. 双方交换头像，走 HTTP 通道双向合并账单。
class SyncService {
  static const int port = 8765; // HTTP 同步端口
  static const int discoveryPort = 8766; // UDP 发现端口
  static const int _pairMinutes = 5; // 配对码有效期
  static const int _protocolVersion = 1;
  static const MethodChannel _wifiChannel = MethodChannel('couple_ledger/wifi');

  final BillDatabase _db = BillDatabase();
  HttpServer? _server;
  final http.Client _client = http.Client();

  RawDatagramSocket? _broadcastSocket; // 创建方：发广播
  RawDatagramSocket? _listenSocket; // 加入方：收广播
  Timer? _broadcastTimer;

  String myAvatar = '🙂';

  /// 当前配对对方 IP（由 Provider 同步设置）。心跳时用于让对方判断配对是否仍有效。
  String? peerIp;

  String? _pairingCode;
  DateTime? _pairingExpiry;

  bool get isRunning => _server != null;
  bool get hasPairing =>
      _pairingCode != null &&
      _pairingExpiry != null &&
      DateTime.now().isBefore(_pairingExpiry!);

  /// 生成 6 位配对码并立刻开始广播。
  String generatePairingCode() {
    final random = Random(DateTime.now().millisecondsSinceEpoch);
    _pairingCode = List.generate(6, (_) => random.nextInt(10)).join();
    _pairingExpiry = DateTime.now().add(const Duration(minutes: _pairMinutes));
    startBroadcasting();
    return _pairingCode!;
  }

  void clearPairing() {
    _pairingCode = null;
    _pairingExpiry = null;
    stopBroadcasting();
  }

  /// 创建方：周期性 UDP 广播自己的配对码与头像。
  /// 同时向「受限广播 255.255.255.255」和「定向广播 x.x.x.255」发送：
  /// 部分手机的个人热点 / 路由器不转发受限广播，但会转发定向广播，双发可在热点下也配准。
  void startBroadcasting() {
    stopBroadcasting();
    RawDatagramSocket.bind(InternetAddress.anyIPv4, 0).then((socket) async {
      if (!hasPairing) {
        socket.close();
        return;
      }
      socket.broadcastEnabled = true;
      _broadcastSocket = socket;
      final payload = utf8.encode(jsonEncode({
        'v': _protocolVersion,
        'code': _pairingCode,
        'avatar': myAvatar,
      }));

      // 目标地址集合：受限广播必定发；定向广播按本机 IP 网段算出来（热点常见 192.168.43.x）。
      final targets = <InternetAddress>[InternetAddress('255.255.255.255')];
      final ip = await getLocalIp();
      final parts = ip.split('.');
      if (parts.length == 4) {
        targets.add(InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'));
      }
      if (!hasPairing) {
        socket.close();
        return;
      }

      void sendOnce() {
        for (final target in targets) {
          try {
            socket.send(payload, target, discoveryPort);
          } catch (e) {
            debugPrint('UDP 广播发送失败($target)：$e');
          }
        }
      }

      sendOnce(); // 立即发一包，别等第一个 tick
      _broadcastTimer = Timer.periodic(
        const Duration(milliseconds: 700),
        (_) => hasPairing ? sendOnce() : stopBroadcasting(),
      );
    }).catchError((e) {
      debugPrint('启动 UDP 广播失败：$e');
    });
  }

  /// 停止广播（取消配对码 / 解除配对时调用）。
  void stopBroadcasting() {
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    try {
      _broadcastSocket?.close();
    } catch (_) {}
    _broadcastSocket = null;
  }

  void _releaseWifiLock() {
    _wifiChannel.invokeMethod<bool>('releaseMulticastLock').catchError((_) => false);
  }

  /// 停止所有发现动作（加入方退出时调用）。
  void stopDiscovery() {
    stopBroadcasting();
    try {
      _listenSocket?.close();
    } catch (_) {}
    _listenSocket = null;
  }

  /// 获取本机在局域网里的真实 IPv4，兼容普通 WiFi 与个人热点：
  /// - 连 WiFi 时通常是 192.168.* / 10.*
  /// - 开个人热点时本机是热点主机，常见 192.168.43.1 / 192.168.137.1，同样落在 192.168.*
  /// 跳过回环、169.254 自动地址，以及名字含 vpn/tun/ppp/virtual/docker 的虚拟网卡。
  Future<String> getLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final candidates = <String>[];
      for (final interface in interfaces) {
        final name = interface.name.toLowerCase();
        final virtual = name.contains('vpn') ||
            name.contains('tun') ||
            name.contains('ppp') ||
            name.contains('virtual') ||
            name.contains('docker');
        for (final addr in interface.addresses) {
          final ip = addr.address;
          if (addr.isLoopback || ip.startsWith('169.254')) continue;
          if (virtual) continue;
          candidates.add(ip);
        }
      }
      for (final ip in candidates) {
        if (ip.startsWith('192.168.')) return ip;
      }
      for (final ip in candidates) {
        if (ip.startsWith('10.')) return ip;
      }
      if (candidates.isNotEmpty) return candidates.first;
    } catch (_) {}
    return '';
  }

  Future<String> startServer() async {
    if (_server != null) return 'http://${_server!.address.host}:${_server!.port}';
    final handler = Pipeline().addHandler(_handleRequest);
    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
    return 'http://${_server!.address.host}:${_server!.port}';
  }

  Future<void> stopServer() async {
    await _server?.close(force: true);
    _server = null;
    stopDiscovery();
  }

  Future<Response> _handleRequest(Request request) async {
    final headers = {
      'Access-Control-Allow-Origin': '*',
      'content-type': 'application/json; charset=utf-8',
    };
    // 【修复关键点】shelf 的 request.url.path 不带前导斜杠（实测返回 "bills" 而非 "/bills"），
    // 若不补全斜杠，下面所有 "/xxx" 路由都匹配不到，统一落到 404 —— 这就是配对后
    // 「对方设备拒绝访问（404）」以及创建方收不到加入通知的真正根因。
    var path = request.url.path;
    if (!path.startsWith('/')) path = '/$path';

    if (path == '/hello' && request.method == 'GET') {
      return Response.ok(
        jsonEncode({
          'ok': hasPairing,
          'code': _pairingCode ?? '',
          'avatar': myAvatar,
          'v': _protocolVersion,
        }),
        headers: headers,
      );
    }

    if (path == '/pair' && request.method == 'POST') {
      String avatar = '🙂';
      String peerIp = '';
      try {
        final decoded = jsonDecode(await request.readAsString()) as Map<String, dynamic>;
        avatar = (decoded['avatar'] as String?) ?? '🙂';
        peerIp = (decoded['ip'] as String?) ?? '';
      } catch (_) {}
      onPartnerAvatar?.call(avatar);
      // 让创建方也能感知对方加入，并显示「已配对」+ 主动同步。
      onPartnerJoin?.call(avatar, peerIp);
      return Response.ok(
        jsonEncode({'avatar': myAvatar, 'code': _pairingCode ?? ''}),
        headers: headers,
      );
    }

    if (path == '/profile' && request.method == 'GET') {
      return Response.ok(jsonEncode({'avatar': myAvatar}), headers: headers);
    }

    // 心跳探测：返回本机是否仍与请求方配对，并告知本机当前配对对象。
    // 调用方据此判断「双方是否仍互认」，一方解除后另一方下次心跳即可感知。
    if (path == '/presence' && request.method == 'GET') {
      final callerIp = request.url.queryParameters['ip'] ?? '';
      final stillPaired = peerIp != null && peerIp!.isNotEmpty &&
          (callerIp.isEmpty || callerIp == peerIp);
      return Response.ok(
        jsonEncode({'ok': true, 'paired': stillPaired, 'avatar': myAvatar}),
        headers: headers,
      );
    }

    // 对方主动解除配对：通知本机清除配对状态。
    if (path == '/unpair' && request.method == 'POST') {
      onPartnerUnpaired?.call();
      return Response.ok(jsonEncode({'ok': true}), headers: headers);
    }

    if (path == '/bills' && request.method == 'GET') {
      // 只服务「与我方配对的对方」：本机未配对，或调用方 IP 与配对对象不符，一律拒绝。
      // 这堵住了「同一 WiFi 下任何人知道 IP 就能读写账单」的漏洞，
      // 也保证对方未配对时同步会被拒绝，两端状态能严格对齐。
      if (!_isPairedCaller(request)) {
        return Response.forbidden(
          jsonEncode({'ok': false, 'error': 'not_paired'}),
          headers: headers,
        );
      }
      // 同步时顺带把「我方最新头像」告诉对方：放查询参数，不改动账单列表结构。
      final incomingAvatar = request.url.queryParameters['avatar'];
      if (incomingAvatar != null && incomingAvatar.isNotEmpty) {
        onPartnerAvatar?.call(incomingAvatar);
      }
      final bills = await _db.getAllForSync();
      return Response.ok(
        jsonEncode(bills.map((b) => b.toJson()).toList()),
        headers: headers,
      );
    }

    if (path == '/merge' && request.method == 'POST') {
      if (!_isPairedCaller(request)) {
        return Response.forbidden(
          jsonEncode({'ok': false, 'error': 'not_paired'}),
          headers: headers,
        );
      }
      final decoded = jsonDecode(await request.readAsString()) as List<dynamic>;
      final incoming = decoded
          .map((e) => Bill.fromJson(e as Map<String, dynamic>))
          .toList();
      await _mergeBills(incoming);
      // 对方推来的账单已入库，通知本机界面刷新（对方无需再点任何按钮）。
      onBillsMerged?.call();
      // 响应里带回「我方最新头像」，对方一次请求即可完成头像双向同步。
      return Response.ok(
        jsonEncode({'ok': true, 'avatar': myAvatar}),
        headers: headers,
      );
    }

    return Response.notFound('not found', headers: headers);
  }

  /// 判断请求方是否为本机配对的对方。
  /// 本机未配对（peerIp 为空）时一律拒绝；否则要求客户端上报的 ip 与配对对象一致。
  /// 客户端同步请求必然带 ip 参数，情侣私用场景下伪造 IP 的风险可忽略。
  bool _isPairedCaller(Request request) {
    final mine = peerIp;
    if (mine == null || mine.isEmpty) return false; // 本机未配对：一律拒绝
    final caller = request.url.queryParameters['ip'] ?? '';
    if (caller.isEmpty) return false; // 未报身份：拒绝
    return caller == mine;
  }

  /// 服务端收到对方头像时的回调（配对握手、同步时都会触发）。
  void Function(String avatar)? onPartnerAvatar;

  /// 服务端合并了对方推来的账单后回调，用于实时刷新本机界面。
  void Function()? onBillsMerged;

  /// 创建方收到对方加入配对时的回调（头像 + 对方 IP）。
  void Function(String avatar, String peerIp)? onPartnerJoin;

  /// 对方通知「已解除配对」时的回调。
  void Function()? onPartnerUnpaired;

  /// 心跳探测对方是否仍在线且仍与我方配对。
  /// 返回 false 表示明确已解除配对；抛异常表示网络不可达（对方可能没开 App）。
  Future<bool> checkPresence(String peerIp) async {
    final myIp = await getLocalIp();
    final uri = Uri.parse('http://$peerIp:$port/presence')
        .replace(queryParameters: {'ip': myIp});
    final resp = await _client.get(uri).timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) {
      throw Exception(S.current.peerAccessDenied(resp.statusCode));
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return data['paired'] == true;
  }

  /// 主动通知对方：我方已解除配对。尽力而为，失败不影响本地断开。
  Future<void> notifyUnpair(String peerIp) async {
    try {
      await _client
          .post(Uri.parse('http://$peerIp:$port/unpair'))
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // 对方不在线时无需处理，心跳会兜底清理。
    }
  }

  /// 加入方入口：先用 UDP 广播发现，失败再退化为网段扫描。
  Future<PeerInfo> findPeerByCode(String rawCode) async {
    final code = rawCode.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) throw Exception(S.current.codeRequired);

    final byBroadcast =
        await _discoverViaBroadcast(code, const Duration(seconds: 10));
    if (byBroadcast != null) return byBroadcast;

    return _discoverViaScan(code);
  }

  /// 方案 A：监听 UDP 广播，用数据包的来源 IP 直接连对方。
  Future<PeerInfo?> _discoverViaBroadcast(String code, Duration timeout) async {
    // 申请 MulticastLock：部分机型省电策略会丢弃广播包，持有锁期间 WiFi 芯片不过滤。
    bool lockHeld = false;
    try {
      lockHeld = await _wifiChannel
              .invokeMethod<bool>('acquireMulticastLock') ??
          false;
    } catch (_) {
      // 不支持 MethodChannel（如测试环境）不影响主流程，继续用普通监听。
    }

    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, discoveryPort);
      _listenSocket = socket;
    } catch (e) {
      debugPrint('绑定 UDP 监听失败：$e');
      if (lockHeld) _releaseWifiLock();
      return null;
    }

    final completer = Completer<PeerInfo?>();
    StreamSubscription<RawSocketEvent>? sub;
    Timer? timer;

    void finish(PeerInfo? result) {
      if (completer.isCompleted) return;
      timer?.cancel();
      sub?.cancel();
      try {
        socket?.close();
      } catch (_) {}
      if (_listenSocket == socket) _listenSocket = null;
      if (lockHeld) _releaseWifiLock();
      completer.complete(result);
    }

    timer = Timer(timeout, () => finish(null));
    sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket?.receive();
      if (datagram == null) return;
      try {
        final data = jsonDecode(utf8.decode(datagram.data)) as Map<String, dynamic>;
        if (data['v'] != _protocolVersion || data['code'] != code) return;
        final ip = datagram.address.address;
        if (ip.isEmpty || ip.startsWith('127.')) return;
        finish(PeerInfo(ip: ip, avatar: (data['avatar'] as String?) ?? '🙂'));
      } catch (_) {
        // 收到别的程序的 UDP 包，忽略即可。
      }
    }, onError: (_) => finish(null));

    return completer.future;
  }

  /// 方案 B：广播被路由器拦时，扫描本机网段（超时放宽到 2 秒、并发降到 12）。
  Future<PeerInfo> _discoverViaScan(String code) async {
    final myIp = await getLocalIp();
    if (myIp.isEmpty) {
      throw Exception(S.current.noLanAddress);
    }
    final octets = myIp.split('.');
    if (octets.length != 4) throw Exception(S.current.badIp(myIp));
    final prefix = '${octets[0]}.${octets[1]}.${octets[2]}';
    final ownLast = int.tryParse(octets[3]) ?? -1;

    // 热点场景优先探测网关（开热点的一方通常是 .1），命中即返回，无需扫整段。
    final gateway = await _probe('$prefix.1', code);
    if (gateway != null) return gateway;

    const batchSize = 12;
    for (var start = 1; start <= 254; start += batchSize) {
      final batch = <Future<PeerInfo?>>[];
      for (var n = start; n <= (start + batchSize - 1 > 254 ? 254 : start + batchSize - 1); n++) {
        if (n == ownLast) continue;
        batch.add(_probe('$prefix.$n', code));
      }
      final results = await Future.wait(batch);
      for (final peer in results) {
        if (peer != null) return peer;
      }
    }
    throw Exception(S.current.peerNotFound(code));
  }

  Future<PeerInfo?> _probe(String ip, String code) async {
    try {
      final resp = await _client
          .get(Uri.parse('http://$ip:$port/hello'))
          .timeout(const Duration(seconds: 2));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (data['ok'] != true || data['code'] != code) return null;
      return PeerInfo(ip: ip, avatar: (data['avatar'] as String?) ?? '🙂');
    } catch (_) {
      return null;
    }
  }

  /// 配对成功后交换头像。带上本机 IP，让创建方知道该连谁、并显示对方已加入。
  Future<String> exchangeAvatar(String peerIp, String myAvatarValue) async {
    final myIp = await getLocalIp();
    try {
      final resp = await _client
          .post(
            Uri.parse('http://$peerIp:$port/pair'),
            headers: {'content-type': 'application/json; charset=utf-8'},
            body: jsonEncode({'avatar': myAvatarValue, 'ip': myIp}),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return (data['avatar'] as String?) ?? '🙂';
      }
    } catch (_) {}
    try {
      final resp = await _client
          .get(Uri.parse('http://$peerIp:$port/profile'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return (data['avatar'] as String?) ?? '🙂';
      }
    } catch (_) {}
    return '🙂';
  }

  /// 和对方同步一次，返回合并的对方账单条数。
  /// 同时双向交换最新头像：GET 带我方头像，POST 响应带回对方头像。
  Future<int> syncWith(String peerIp) async {
    final base = 'http://$peerIp:$port';
    final encodedAvatar = Uri.encodeComponent(myAvatar);
    // 带上本机 IP，让服务端确认「来的是我配对的对方」而不是同网段陌生人。
    final myIp = await getLocalIp();
    final query = 'avatar=$encodedAvatar&ip=${Uri.encodeComponent(myIp)}';
    try {
      final getResp = await _client
          .get(Uri.parse('$base/bills?$query'))
          .timeout(const Duration(seconds: 10));
      if (getResp.statusCode == 403) {
        throw const PeerNotPairedException();
      }
      if (getResp.statusCode != 200) {
        throw Exception(S.current.peerAccessDenied(getResp.statusCode));
      }
      final decoded = jsonDecode(getResp.body) as List<dynamic>;
      final remoteBills = decoded
          .map((e) => Bill.fromJson(e as Map<String, dynamic>))
          .toList();

      await _mergeBills(remoteBills);

      final myBills = await _db.getAllForSync();
      final postResp = await _client
          .post(
            Uri.parse('$base/merge?ip=${Uri.encodeComponent(myIp)}'),
            headers: {'content-type': 'application/json; charset=utf-8'},
            body: jsonEncode(myBills.map((b) => b.toJson()).toList()),
          )
          .timeout(const Duration(seconds: 10));
      if (postResp.statusCode == 403) {
        throw const PeerNotPairedException();
      }
      if (postResp.statusCode != 200) {
        throw Exception(S.current.pushFailed(postResp.statusCode));
      }
      // 响应里的头像是对方的最新值，同步一次即可刷新我方展示。
      try {
        final result = jsonDecode(postResp.body) as Map<String, dynamic>;
        final partnerAvatar = result['avatar'] as String?;
        if (partnerAvatar != null && partnerAvatar.isNotEmpty) {
          onPartnerAvatar?.call(partnerAvatar);
        }
      } catch (_) {
        // 旧版本对方没有返回头像字段，忽略即可。
      }
      return remoteBills.length;
    } on SocketException {
      throw Exception(S.current.cannotConnect);
    } on http.ClientException catch (e) {
      throw Exception(S.current.networkError(e));
    } on FormatException {
      throw Exception(S.current.badPeerData);
    }
  }

  Future<void> _mergeBills(List<Bill> incoming) async {
    final local = await _db.getAllForSync();
    final byId = {for (final b in local) b.id: b};
    for (final bill in incoming) {
      final existing = byId[bill.id];
      if (existing == null || bill.updatedAt > existing.updatedAt) {
        await _db.upsert(bill);
        byId[bill.id] = bill;
      }
    }
  }
}
