// 国际化单测：flutter test test/localization_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../lib/l10n/app_strings.dart';
import '../lib/utils/date_range.dart';

void main() {
  final zh = S(true);
  final en = S(false);

  test('通用文案中英切换', () {
    expect(zh.appName, '情侣账本');
    expect(en.appName, 'Couple Ledger');
    expect(zh.addBill, '记一笔');
    expect(en.addBill, 'Add');
    expect(zh.cancel, '取消');
    expect(en.cancel, 'Cancel');
  });

  test('分类翻译与存储 key 兼容', () {
    expect(en.categories.length, 6);
    expect(en.categories.first, 'Food');
    // 老数据存中文 key，英文环境下翻译，未知值原样返回。
    expect(en.categoryLabel('餐饮'), 'Food');
    expect(en.categoryLabel('交通'), 'Transport');
    expect(zh.categoryLabel('餐饮'), '餐饮');
    expect(en.categoryLabel('自定义分类'), '自定义分类');
  });

  test('账单日期本地化：当年只显示月日，跨年带年份', () {
    final d = DateTime(DateTime.now().year, 12, 11);
    expect(zh.billDate(d), '12月11日');
    final enDate = DateFormat.MMMd().format(d);
    expect(en.billDate(d), enDate); // 形如 "Dec 11"

    final old = DateTime(2020, 1, 2);
    expect(zh.billDate(old), '2020/1/2');
    expect(en.billDate(old), DateFormat('MMM d, y').format(old));
  });

  test('时间段标签本地化', () {
    expect(zh.periodAll, '全部时间');
    expect(en.periodAll, 'All time');
    expect(zh.periodLabel('week'), '本周');
    expect(en.periodLabel('week'), 'This week');

    expect(zh.selectionLabel(const PeriodSelection.all()), '全部时间');
    expect(en.selectionLabel(const PeriodSelection.all()), 'All time');
    expect(
      en.selectionLabel(const PeriodSelection.preset(PeriodKind.month)),
      'This month',
    );
  });

  test('自定义区间标签中英一致用数字', () {
    final range = DateRange(
      start: DateTime(2026, 12, 5),
      end: DateTime(2026, 12, 11),
    );
    expect(zh.selectionLabel(PeriodSelection.custom(range)), '12/5 - 12/10');
    expect(en.selectionLabel(PeriodSelection.custom(range)), '12/5 - 12/10');
  });

  test('相对同步时间本地化', () {
    final justNow = S(true).relativeSyncTime(DateTime.now());
    expect(justNow, '刚刚');
    final enNow = S(false).relativeSyncTime(DateTime.now());
    expect(enNow, 'Just now');
  });

  test('同步页文案精简且双语', () {
    expect(en.faceToFace, 'Face-to-face pairing');
    expect(en.avatarTapHint, 'Tap to change');
    expect(en.noteSameNetwork, contains('Same WiFi'));
    expect(zh.noteSameNetwork, contains('同一 WiFi'));
  });

  test('同步按钮改为自动同步且双语', () {
    expect(zh.autoSync, '自动同步');
    expect(en.autoSync, 'Auto sync');
    expect(zh.autoSyncHint, contains('自动同步'));
    expect(zh.autoSynced, '已自动同步');
    expect(en.autoSynced, 'Auto-synced');
  });

  test('断链提示双语', () {
    expect(zh.disconnected, '与对方的连接已断开');
    expect(en.disconnected, 'Disconnected from partner');
  });
}
