import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/bill_database.dart';
import '../l10n/app_strings.dart';
import '../models/bill.dart';
import '../services/sync_service.dart';
import '../utils/date_range.dart';

/// 账单状态管理：界面只和它打交道，不直接碰数据库和网络。
class BillProvider with ChangeNotifier {
  /// 预设头像（emoji）。按情侣目标用户群分组，多为成对/情侣款，任君挑选。
  static const Map<String, List<String>> avatarGroups = {
    '情侣款': [
      '💑', '👫', '👭', '👬', '💞', '💕', '💗', '💖',
      '💘', '💝', '❤️', '❣️', '🫶', '🤍', '💙', '💜',
    ],
    '甜蜜表情': [
      '🥰', '😍', '😘', '😊', '☺️', '😇', '😉', '🤗',
      '😻', '🥺', '😌', '😎', '🙂', '😄', '😜', '🤭',
    ],
    '成双成对': [
      '🐱', '🐶', '🦊', '🐼', '🐻', '🐨', '🐰', '🐵',
      '🦄', '🐧', '🦋', '🐝', '🌸', '🌺', '🍀', '🌈',
    ],
    '浪漫小物': [
      '🌹', '🌷', '💐', '🎀', '🎁', '🍫', '🍰', '☕',
      '🌙', '⭐', '✨', '🔥', '🎈', '💍', '🕯️', '📷',
    ],
  };

  /// 扁平化的全部头像（供旧逻辑按 index 取用）。
  static const List<String> presetAvatars = [
    '💑', '👫', '👭', '👬', '💞', '💕', '💗', '💖',
    '💘', '💝', '❤️', '❣️', '🫶', '🤍', '💙', '💜',
    '🥰', '😍', '😘', '😊', '☺️', '😇', '😉', '🤗',
    '😻', '🥺', '😌', '😎', '🙂', '😄', '😜', '🤭',
    '🐱', '🐶', '🦊', '🐼', '🐻', '🐨', '🐰', '🐵',
    '🦄', '🐧', '🦋', '🐝', '🌸', '🌺', '🍀', '🌈',
    '🌹', '🌷', '💐', '🎀', '🎁', '🍫', '🍰', '☕',
    '🌙', '⭐', '✨', '🔥', '🎈', '💍', '🕯️', '📷',
  ];

  /// 心跳间隔与断链阈值：连续 [_missedLimit] 次探测失败才判定对方离线。
  static const Duration _presenceInterval = Duration(seconds: 20);
  static const int _missedLimit = 3;

  final BillDatabase _db = BillDatabase();
  final SyncService syncService = SyncService();

  late SharedPreferences _prefs;
  String _ownerKey = '';
  List<Bill> _bills = [];
  bool _loading = true;
  String? _message;
  bool _syncing = false;
  bool _syncPending = false; // 同步进行中又有修改时，记一笔待同步，避免丢更新
  bool _pairing = false;
  Timer? _presenceTimer; // 配对状态心跳：定时探测对方是否仍在线且仍互认
  int _missedBeats = 0; // 连续探测失败次数，达到阈值才断开，避免偶发抖动误判

  String _myAvatar = '💑';
  String _partnerAvatar = '💕'; // 默认情侣款，配对后会换成对方真实头像
  String? _peerIp; // 配对成功的对方 IP
  DateTime? _lastSyncAt; // 上次同步成功时间（持久化，重开 App 仍在）

  String get ownerKey => _ownerKey;
  List<Bill> get bills => _bills;
  bool get loading => _loading;
  String? get message => _message;
  bool get syncing => _syncing;
  bool get pairing => _pairing;

  String get myAvatar => _myAvatar;
  String get partnerAvatar => _partnerAvatar;
  String? get peerIp => _peerIp;
  DateTime? get lastSyncAt => _lastSyncAt;
  bool get isPaired => _peerIp != null;
  String? get pairingCode => syncService.hasPairing ? _formatCode(_pairingCodeCache) : null;
  String? _pairingCodeCache;

  static String? _formatCode(String? code) {
    if (code == null || code.length != 6) return code;
    return '${code.substring(0, 3)} ${code.substring(3)}';
  }

  /// 启动初始化：记住本机标识、头像、已配对设备，加载账单，常驻同步服务。
  Future<void> init(String ownerKey) async {
    _ownerKey = ownerKey;
    _prefs = await SharedPreferences.getInstance();
    _myAvatar = _prefs.getString('my_avatar') ?? '💑';
    _partnerAvatar = _prefs.getString('partner_avatar') ?? '💕';
    _peerIp = _prefs.getString('peer_ip');
    final lastSyncMs = _prefs.getInt('last_sync_at');
    if (lastSyncMs != null) {
      _lastSyncAt = DateTime.fromMillisecondsSinceEpoch(lastSyncMs);
    }
    syncService.myAvatar = _myAvatar;
    syncService.peerIp = _peerIp; // 让心跳接口知道本机当前配对对象

    // 服务端收到对方头像时落库，下次打开还能显示。
    syncService.onPartnerAvatar = (avatar) async {
      if (avatar.isEmpty || avatar == _partnerAvatar) return;
      _partnerAvatar = avatar;
      await _prefs.setString('partner_avatar', avatar);
      notifyListeners();
    };

    // 对方推账单过来后（被动同步），本机界面立即刷新并更新时间。
    // 之前只 reload 不更新时间，导致「账单变了但上次同步时间没变」。
    syncService.onBillsMerged = () {
      reload();
      _markSynced();
      notifyListeners();
    };

    // 创建方收到对方加入：记下对方 IP、停下来广播、显示「已配对」，并主动同步一次。
    // 这样创建方界面会即时变化，不用自己再点任何按钮。
    syncService.onPartnerJoin = (avatar, peerIp) async {
      if (avatar.isNotEmpty && avatar != _partnerAvatar) {
        _partnerAvatar = avatar;
        await _prefs.setString('partner_avatar', avatar);
      }
      if (peerIp.isNotEmpty && peerIp != _peerIp) {
        _peerIp = peerIp;
        syncService.peerIp = peerIp;
        await _prefs.setString('peer_ip', peerIp);
        // 配对码已完成使命：停止广播，避免其他人继续加入。
        syncService.clearPairing();
        _pairingCodeCache = null;
        // 首次同步统一由加入方发起（其 syncWith 是双向的：拉我方账单 + 推它方账单）。
        // 创建方此刻不主动同步——加入方可能还没处理完握手、peerIp 尚未就绪，
        // 若此时发起会被对方新增的配对校验误判为 403。创建方数据由加入方推过来，
        // 收到后 onBillsMerged 会刷新界面并更新时间。
        _startPresenceCheck(); // 配对完成后开启心跳检测
      }
      notifyListeners();
    };

    // 对方主动解除配对时，本机同步断开，保持两端状态一致。
    syncService.onPartnerUnpaired = () {
      _applyDisconnect(silent: true);
    };

    await reload();
    try {
      await syncService.startServer();
    } catch (e) {
      debugPrint('启动同步服务失败：$e');
    }
    // App 重启后若本地仍记录着配对，恢复心跳检测。
    if (isPaired) _startPresenceCheck();
  }

  bool isMine(Bill bill) => bill.ownerKey == _ownerKey;

  Future<void> reload() async {
    _loading = true;
    notifyListeners();
    _bills = await _db.getBills();
    _loading = false;
    notifyListeners();
  }

  /// 更换我的头像：本地保存 + 立即同步给对方（已配对时）。
  Future<void> setMyAvatar(String avatar) async {
    if (!presetAvatars.contains(avatar) || avatar == _myAvatar) return;
    _myAvatar = avatar;
    syncService.myAvatar = avatar;
    await _prefs.setString('my_avatar', avatar);
    notifyListeners();
    await _requestAutoSync();
  }

  /// 创建配对：生成 6 位码并持续广播，等对方加入。
  void createPairing() {
    _pairingCodeCache = syncService.generatePairingCode();
    _peerIp = null;
    syncService.peerIp = null;
    _presenceTimer?.cancel();
    _message = S.current.pairingBroadcasting;
    notifyListeners();
  }

  void cancelPairing() {
    syncService.clearPairing(); // 同时停止 UDP 广播
    _pairingCodeCache = null;
    notifyListeners();
  }

  /// 解除配对：清掉对方 IP、停心跳，并通知对方也断开（双向）。
  /// [silent] 为由心跳/对方通知触发的自动断开，不弹提示。
  Future<void> disconnect({bool silent = false}) async {
    final ip = _peerIp;
    if (ip != null && ip.isNotEmpty) {
      await syncService.notifyUnpair(ip); // 尽力通知对方，对方在线即可立即断开
    }
    _applyDisconnect(silent: silent);
  }

  /// 真正执行断开：只清本地状态（通知对方的事由调用方 disconnect 负责）。
  void _applyDisconnect({required bool silent}) {
    _presenceTimer?.cancel();
    _presenceTimer = null;
    _missedBeats = 0;
    _pairingCodeCache = null;
    _peerIp = null;
    syncService.peerIp = null;
    syncService.stopDiscovery();
    _prefs.remove('peer_ip'); // fire-and-forget，UI 不等落盘
    if (!silent) {
      _message = S.current.disconnected;
    }
    notifyListeners();
  }

  /// 开启配对心跳：定时探测对方是否仍在线且仍互认配对。
  void _startPresenceCheck() {
    _presenceTimer?.cancel();
    _missedBeats = 0;
    _presenceTimer = Timer.periodic(_presenceInterval, (_) => _checkPresence());
  }

  /// 单次心跳探测。对方 App 没开时探测失败属正常，静默累计，达到阈值自动断开。
  Future<void> _checkPresence() async {
    final ip = _peerIp;
    if (ip == null || ip.isEmpty) return;
    try {
      final stillPaired = await syncService.checkPresence(ip);
      if (stillPaired) {
        _missedBeats = 0; // 在线，清零失败计数
      } else {
        // 对方明确表示已解除配对 → 本机立即断开，状态一致。
        _applyDisconnect(silent: true);
      }
    } catch (_) {
      // 网络不可达（对方没开 App / 暂时离开网络）：静默累计，不弹超时错误。
      _missedBeats++;
      if (_missedBeats >= _missedLimit) {
        _applyDisconnect(silent: true);
      }
    }
  }

  /// 加入配对：输入对方给的 6 位码 → 局域网找人 → 交换头像 → 立即同步一次。
  Future<void> joinPairing(String code) async {
    final input = code.replaceAll(RegExp(r'\D'), '');
    if (input.length != 6) {
      _message = S.current.codeIncomplete;
      notifyListeners();
      return;
    }

    _pairing = true;
    _message = S.current.searchingPeer;
    notifyListeners();

    try {
      final peer = await syncService.findPeerByCode(input);
      _message = S.current.foundPeer;
      notifyListeners();

      final avatar = await syncService.exchangeAvatar(peer.ip, _myAvatar);
      if (avatar.isNotEmpty && avatar != _partnerAvatar) {
        _partnerAvatar = avatar;
        await _prefs.setString('partner_avatar', avatar);
      }
      _peerIp = peer.ip;
      syncService.peerIp = peer.ip;
      await _prefs.setString('peer_ip', peer.ip);

      await _doSync(
        showSpinner: false,
        messageBuilder: (count) => S.current.pairedCount(count),
      );
      _startPresenceCheck(); // 加入配对完成后开启心跳检测
    } catch (e) {
      _message = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _pairing = false;
      notifyListeners();
    }
  }

  /// 立即同步：用已配对的对方 IP；未配对时提示先配对。
  Future<void> syncNow() async {
    if (_peerIp == null || _peerIp!.isEmpty) {
      _message = S.current.notPairedYet;
      notifyListeners();
      return;
    }
    await _doSync();
  }

  /// 配对状态下的自动同步入口：账单/头像任意改动都会调它。
  /// 失败时静默处理——对方没开 App 属正常情况，不该弹超时错误打扰用户。
  Future<void> _requestAutoSync() async {
    if (!isPaired) return;
    await _doSync(
      showSpinner: false,
      messageBuilder: (_) => S.current.autoSynced,
      silent: true,
    );
  }

  /// 共用的同步执行体：合并账单 + 刷新界面 + 更新时间 + 设置结果文案。
  /// [showSpinner] 控制是否显示转圈；[messageBuilder] 定制成功文案；
  /// [silent] 为自动同步：失败时不弹超时错误（对方可能没开 App），只静默累计。
  /// 同一时刻只允许一次同步；期间产生的改动记在 [_syncPending]，结束后补一次。
  Future<void> _doSync({
    bool showSpinner = true,
    String Function(int count)? messageBuilder,
    bool silent = false,
  }) async {
    final ip = _peerIp;
    if (ip == null || ip.isEmpty) return;
    if (_syncing) {
      _syncPending = true;
      return;
    }
    _syncing = true;
    if (showSpinner) {
      _message = S.current.syncing;
      notifyListeners();
    }
    try {
      final count = await syncService.syncWith(ip);
      await reload();
      _markSynced(); // 成功即更新「上次同步时间」并持久化
      _message = messageBuilder?.call(count) ?? S.current.syncedCount(count);
    } on PeerNotPairedException {
      // 对方明确表示未与我方配对 → 本机同步断开，两端状态严格对齐。
      // 用 silent:true 避免弹出「403」这类技术错误，但仍给出人话提示。
      _applyDisconnect(silent: false);
    } catch (e) {
      // 自动同步失败静默：不覆盖界面、不弹错误；手动同步照常提示。
      if (!silent) {
        _message = e.toString().replaceFirst('Exception: ', '');
      }
    } finally {
      _syncing = false;
      notifyListeners();
      if (_syncPending) {
        _syncPending = false;
        _doSync(
          showSpinner: false,
          messageBuilder: (_) => S.current.autoSynced,
          silent: true,
        );
      }
    }
  }

  /// 记录一次成功同步的时间，并持久化（重开 App 仍在）。
  void _markSynced() {
    _lastSyncAt = DateTime.now();
    _prefs.setInt('last_sync_at', _lastSyncAt!.millisecondsSinceEpoch);
  }

  void clearMessage() {
    _message = null;
    notifyListeners();
  }

  Future<void> addBill({
    required double amount,
    required String category,
    required String note,
    required DateTime date,
  }) async {
    final bill = Bill.create(
      amount: amount,
      category: category,
      note: note,
      date: date,
      ownerKey: _ownerKey,
      ownerAvatar: _myAvatar,
    );
    await _db.upsert(bill);
    await reload();
    await _requestAutoSync();
  }

  Future<void> updateBill(Bill bill) async {
    if (!isMine(bill)) {
      _message = S.current.cannotEditPartner;
      notifyListeners();
      return;
    }
    final updated = bill.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.upsert(updated);
    await reload();
    await _requestAutoSync();
  }

  Future<void> deleteBill(Bill bill) async {
    if (!isMine(bill)) {
      _message = S.current.cannotDeletePartner;
      notifyListeners();
      return;
    }
    final deleted = bill.copyWith(
      deleted: 1,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.upsert(deleted);
    await reload();
    await _requestAutoSync();
  }

  double get monthTotal {
    final now = DateTime.now();
    return _bills
        .where((b) =>
            b.dateTime.year == now.year && b.dateTime.month == now.month)
        .fold<double>(0, (sum, b) => sum + b.amount);
  }

  double get myMonthTotal {
    final now = DateTime.now();
    return _bills
        .where((b) =>
            isMine(b) &&
            b.dateTime.year == now.year &&
            b.dateTime.month == now.month)
        .fold<double>(0, (sum, b) => sum + b.amount);
  }

  double get partnerMonthTotal {
    final now = DateTime.now();
    return _bills
        .where((b) =>
            !isMine(b) &&
            b.dateTime.year == now.year &&
            b.dateTime.month == now.month)
        .fold<double>(0, (sum, b) => sum + b.amount);
  }

  Map<String, double> get monthCategoryTotals {
    final now = DateTime.now();
    final map = <String, double>{};
    for (final b in _bills) {
      if (b.dateTime.year == now.year && b.dateTime.month == now.month) {
        map[b.category] = (map[b.category] ?? 0) + b.amount;
      }
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(entries);
  }

  /// 通用区间统计：统计页按 全部/周/月/季/年/自定义 切换时调用。
  /// [range] 为 null 表示统计全部时间。
  /// 返回该区间内的总支出、我的、TA 的，以及分类占比（按金额倒序）。
  Map<String, dynamic> statsInRange(DateRange? range) {
    double total = 0;
    double mine = 0;
    double partner = 0;
    final categoryMap = <String, double>{};
    for (final b in _bills) {
      if (range != null && !range.contains(b.dateTime)) continue;
      total += b.amount;
      if (isMine(b)) {
        mine += b.amount;
      } else {
        partner += b.amount;
      }
      categoryMap[b.category] = (categoryMap[b.category] ?? 0) + b.amount;
    }
    final entries = categoryMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {
      'total': total,
      'mine': mine,
      'partner': partner,
      'categories': Map.fromEntries(entries),
    };
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    _presenceTimer = null;
    super.dispose();
  }
}
