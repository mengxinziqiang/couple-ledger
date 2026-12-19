import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../utils/date_range.dart';

/// 应用文案层：根据系统语言返回中文或英文。
/// 判断规则：语言代码以 'zh' 开头（含 zh_CN/zh_TW）用中文，其余用英文。
/// MaterialApp 已配置 supportedLocales，所以系统语言变化会触发 rebuild。
class S {
  S(this.zh);

  /// 用于有 BuildContext 的地方（页面 widget）。
  static S of(BuildContext context) =>
      S(Localizations.localeOf(context).languageCode.startsWith('zh'));

  /// 用于无 context 的地方（provider / service 的提示与错误文案）。
  static S get current => S(
        WidgetsBinding.instance.platformDispatcher.locale.languageCode
            .startsWith('zh'),
      );

  final bool zh;

  // ---- 通用 ----
  String get appName => zh ? '情侣账本' : 'Couple Ledger';
  /// 版本行前缀，后接 AppVersion.display（如：版本 v1.1.0 (2)）。
  String get versionLabel => zh ? '版本' : 'Version';
  String get addBill => zh ? '记一笔' : 'Add';
  String get cancel => zh ? '取消' : 'Cancel';
  String get save => zh ? '保存' : 'Save';
  String get delete => zh ? '删除' : 'Delete';
  String get me => zh ? '我' : 'Me';
  String get ta => 'TA';
  String get amount => zh ? '金额' : 'Amount';
  String get category => zh ? '分类' : 'Category';
  String get note => zh ? '备注' : 'Note';
  String get noteOptional => zh ? '备注（可选）' : 'Note (optional)';
  String get all => zh ? '全部' : 'All';
  String get invalidAmount => zh ? '请输入正确的金额' : 'Enter a valid amount';

  /// 六个消费分类，同步时存中文 key，展示时按语言翻译，保证老数据兼容。
  List<String> get categories => zh
      ? const ['餐饮', '交通', '购物', '娱乐', '居家', '其他']
      : const ['Food', 'Transport', 'Shopping', 'Fun', 'Home', 'Other'];

  /// 把存储的中文分类名翻译成当前语言；英文找不到就原样返回。
  String categoryLabel(String stored) {
    if (zh) return stored;
    const en = {
      '餐饮': 'Food',
      '交通': 'Transport',
      '购物': 'Shopping',
      '娱乐': 'Fun',
      '居家': 'Home',
      '其他': 'Other',
    };
    return en[stored] ?? stored;
  }

  // ---- 主壳 / 首页 ----
  String get tabHome => zh ? '首页' : 'Home';
  String get tabBills => zh ? '明细' : 'Bills';
  String get tabStats => zh ? '统计' : 'Stats';
  String get tabSync => zh ? '同步' : 'Sync';
  String get recentBills => zh ? '最近账单' : 'Recent';
  String get viewAll => zh ? '全部 ›' : 'All ›';
  String get emptyHome => zh
      ? '还没有账单，点右下角「记一笔」开始吧'
      : 'No bills yet — tap “Add” to start';
  String get monthTotal => zh ? '本月总支出' : 'This month';

  /// 账单副标题里的只读标记。
  String get readOnly => zh ? 'TA（只读）' : 'TA (read-only)';

  /// 账单日期：当年只显示月日，跨年带年份。英文用 MMM d。
  String billDate(DateTime d) {
    final sameYear = d.year == DateTime.now().year;
    if (zh) {
      return sameYear
          ? '${d.month}月${d.day}日'
          : '${d.year}/${d.month}/${d.day}';
    }
    return sameYear
        ? DateFormat.MMMd().format(d)
        : DateFormat('MMM d, y').format(d);
  }

  /// 完整日期（记账页选择用）。
  String fullDate(DateTime d) => zh
      ? '${d.year}年${d.month}月${d.day}日'
      : DateFormat('MMM d, y').format(d);

  // ---- 记账页 ----
  String get change => zh ? '修改' : 'Change';
  String get billDetail => zh ? '账单明细' : 'Bill details';
  String get noBillsMatched => zh ? '没有符合条件的账单' : 'No matching bills';
  String get billByPartner => zh ? 'TA 记的账单' : 'Partner’s bill';
  String get readOnlyHint => zh
      ? '这是对方记的账单，不能修改或删除。'
      : 'This bill was added by your partner and is read-only.';
  String get gotIt => zh ? '知道了' : 'Got it';
  String get deleteBillTitle => zh ? '删除这笔账单？' : 'Delete this bill?';
  String get deleteBillContent => zh
      ? '删除后会同步给对方，对方那边也会删掉。'
      : 'The deletion will sync to your partner.';
  String get editBill => zh ? '编辑账单' : 'Edit bill';
  String get saveChanges => zh ? '保存修改' : 'Save changes';

  // ---- 统计页 ----
  String get stats => zh ? '统计' : 'Stats';
  String get total => zh ? '合计' : 'Total';
  String get categorySpending => zh ? '分类支出' : 'By category';
  String get compareTitle => zh ? '两人花费对比' : 'You vs TA';
  String get noBillsInRange => zh ? '该时段还没有账单' : 'No bills in this period';
  String categoriesCount(int n) {
    if (zh) return '共 $n 类支出';
    final unit = n == 1 ? 'category' : 'categories';
    return '$n $unit';
  }
  String get customRangeLabel => zh ? '自定义区间' : 'Custom range';

  // ---- 时间段（与 date_range 的 PeriodKind 对应）----
  String get periodAll => zh ? '全部时间' : 'All time';
  String get periodWeek => zh ? '本周' : 'This week';
  String get periodMonth => zh ? '本月' : 'This month';
  String get periodQuarter => zh ? '本季' : 'This quarter';
  String get periodYear => zh ? '本年' : 'This year';
  String get periodCustom => zh ? '自定义' : 'Custom';
  String get selectPeriod => zh ? '选择时间段' : 'Select period';
  String get customRange => zh ? '自定义起止日期' : 'Custom date range';
  String get selectStartEnd => zh ? '选择开始和结束日期' : 'Select start and end dates';

  String periodLabel(String key) => switch (key) {
        'week' => periodWeek,
        'month' => periodMonth,
        'quarter' => periodQuarter,
        'year' => periodYear,
        _ => periodMonth,
      };

  /// 时间段选择的本地化短标签（与 PeriodSelection 对应）。
  String selectionLabel(PeriodSelection sel) {
    switch (sel.mode) {
      case PeriodMode.all:
        return periodAll;
      case PeriodMode.preset:
        return periodLabel(sel.preset.name);
      case PeriodMode.custom:
        return sel.customRange == null
            ? periodCustom
            : formatDateRange(sel.customRange!);
    }
  }

  // ---- 头像选择 ----
  String get pickAvatar => zh ? '选一个头像' : 'Pick an avatar';
  String get pickAvatarHint =>
      zh ? '都是情侣主题预设，挑个喜欢的' : 'Couple-themed presets — pick a favorite';
  String avatarGroup(String key) => switch (key) {
        '情侣款' => zh ? '情侣款' : 'Couples',
        '甜蜜表情' => zh ? '甜蜜表情' : 'Sweet faces',
        '成双成对' => zh ? '成双成对' : 'In pairs',
        '浪漫小物' => zh ? '浪漫小物' : 'Romantic',
        _ => key,
      };

  // ---- 同步页 ----
  String get faceToFace => zh ? '面对面配对' : 'Face-to-face pairing';
  String get syncIntro => zh
      ? '同一 WiFi 或个人热点下，一台出码、一台输码即可。'
      : 'On the same WiFi or hotspot: one creates a code, the other enters it.';
  String get myAvatar => zh ? '我的头像' : 'My avatar';
  String get avatarTapHint => zh ? '点一下更换' : 'Tap to change';
  String get paired => zh ? '已配对' : 'Paired';
  String get syncingNow => zh ? '同步中…' : 'Syncing…';
  String get syncNow => zh ? '立即同步' : 'Sync now';
  String get autoSync => zh ? '自动同步' : 'Auto sync';
  String get autoSyncHint =>
      zh ? '修改后自动同步给对方' : 'Changes sync to your partner automatically';
  String get autoSynced => zh ? '已自动同步' : 'Auto-synced';
  String get unpair => zh ? '解除配对' : 'Unpair';
  String get disconnected =>
      zh ? '与对方的连接已断开' : 'Disconnected from partner';
  String get createPairing => zh ? '创建配对' : 'Create pairing';
  String get joinPairing => zh ? '加入配对' : 'Join pairing';
  String get tellCode => zh ? '把配对码告诉对方' : 'Share this code';
  String get waitingPartner => zh ? '等待对方加入…' : 'Waiting for partner…';
  String get cancelCode => zh ? '取消配对码' : 'Cancel code';
  String get enterCode => zh ? '输入 6 位配对码' : 'Enter the 6-digit code';
  String get sixDigits => zh ? '六位数字' : '6 digits';
  String get searchingPartner => zh ? '正在查找…' : 'Searching…';
  String get connectAndSync => zh ? '连接并同步' : 'Connect & sync';
  String get lastSync => zh ? '上次同步' : 'Last sync';
  String get connectNotes => zh ? '连接须知' : 'Before you start';
  String get noteSameNetwork =>
      zh ? '• 同一 WiFi，或一台开热点' : '• Same WiFi, or one phone’s hotspot';
  String get noteBothOpen => zh ? '• 配对时双方打开 App' : '• Keep the app open on both phones';
  String get noteReadOnly => zh ? '• 各记各的，对方账单只读' : '• Each records own; partner’s is read-only';

  /// 上次同步的相对时间。
  String relativeSyncTime(DateTime t) {
    final now = DateTime.now();
    final diff = now.difference(t);
    String hm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    if (diff.inMinutes < 1) return zh ? '刚刚' : 'Just now';
    if (diff.inMinutes < 60) {
      return zh ? '${diff.inMinutes} 分钟前' : '${diff.inMinutes}m ago';
    }
    if (sameDay(t, now)) return '${zh ? '今天' : 'Today'} ${hm(t)}';
    if (sameDay(t, now.subtract(const Duration(days: 1)))) {
      return '${zh ? '昨天' : 'Yesterday'} ${hm(t)}';
    }
    return '${t.month}/${t.day} ${hm(t)}';
  }

  // ---- provider / service 运行提示 ----
  String partnerJoined(int count) => zh
      ? '对方已加入，配对成功！已合并 $count 条账单'
      : 'Partner joined! Merged $count bills';
  String get pairingBroadcasting => zh
      ? '配对码已生成，正在等待对方加入…'
      : 'Code ready, waiting for your partner…';
  String get codeIncomplete =>
      zh ? '请输入完整的 6 位配对码' : 'Enter all 6 digits';
  String get searchingPeer =>
      zh ? '正在寻找对方…（约 10 秒）' : 'Looking for your partner… (~10s)';
  String get foundPeer =>
      zh ? '找到对方了，正在同步…' : 'Found them, syncing…';
  String pairedCount(int count) => zh
      ? '配对成功！已合并 $count 条对方账单'
      : 'Paired! Merged $count bills';
  String get notPairedYet => zh
      ? '还没有配对，请先创建或加入配对'
      : 'Not paired yet — create or join a pairing first';
  String get syncing => zh ? '正在同步…' : 'Syncing…';
  String syncedCount(int count) => zh
      ? '同步成功，合并了 $count 条对方账单'
      : 'Synced $count bills';
  String get cannotEditPartner =>
      zh ? '对方记的账单不能修改' : 'Partner’s bill can’t be edited';
  String get cannotDeletePartner =>
      zh ? '对方记的账单不能删除' : 'Partner’s bill can’t be deleted';

  // ---- service 错误消息 ----
  String get codeRequired => zh ? '请输入 6 位配对码' : 'Enter the 6-digit code';
  String get noLanAddress => zh
      ? '没读到本机局域网地址，请确认已连接 WiFi 或热点'
      : 'No LAN address found — connect to WiFi or a hotspot';
  String badIp(String ip) => zh ? '本机 IP 格式异常：$ip' : 'Invalid local IP: $ip';
  String peerNotFound(String code) => zh
      ? '没找到配对码 $code 对应的设备。请确认双方在同一 WiFi 或热点、App 在前台且配对码未过期。'
      : 'No device found for code $code. Check both phones share a WiFi/hotspot, the app is open, and the code is still valid.';
  String peerAccessDenied(int code) => zh
      ? '对方设备拒绝访问（$code），请让对方重开 App 再试'
      : 'Partner device refused access ($code). Ask them to restart the app.';
  String pushFailed(int code) =>
      zh ? '推送账单失败（$code）' : 'Failed to push bills ($code)';
  String get cannotConnect => zh
      ? '连不上对方，请确认：同一 WiFi 或热点、对方 App 开着'
      : 'Can’t reach your partner — check the same WiFi/hotspot and that their app is open';
  String networkError(Object e) =>
      zh ? '网络请求失败：$e' : 'Network error: $e';
  String get badPeerData => zh
      ? '对方返回的数据格式不对，请确认双方 App 版本一致'
      : 'Unexpected data from partner — make sure both apps are the same version';
}
