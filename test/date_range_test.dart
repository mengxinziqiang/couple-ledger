// 时间段区间单测：dart run test/date_range_test.dart
import '../lib/utils/date_range.dart';

void main() {
  int passed = 0;
  void check(String name, bool ok) {
    if (ok) {
      passed++;
      print('  PASS $name');
    } else {
      print('  FAIL $name');
      throw StateError('测试失败：$name');
    }
  }

  // 2026-12-11 是周五，本周一是 12-07。
  final now = DateTime(2026, 12, 11, 15, 30);

  final week = rangeFor(PeriodKind.week, now);
  check('本周一起点', week.start == DateTime(2026, 12, 7));
  check('本周末点(下周一,不含)', week.end == DateTime(2026, 12, 14));
  check('本周一在区间内', week.contains(DateTime(2026, 12, 7)));
  check('上周日不在区间内', !week.contains(DateTime(2026, 12, 6)));

  final month = rangeFor(PeriodKind.month, now);
  check('本月1日起点', month.start == DateTime(2026, 12, 1));
  check('次月1日为终点', month.end == DateTime(2027, 1, 1));
  check('跨年到次月正确', month.contains(DateTime(2026, 12, 31)));

  final quarter = rangeFor(PeriodKind.quarter, now);
  check('本季起点(10月)', quarter.start == DateTime(2026, 10, 1));
  check('本季终点(次年1月)', quarter.end == DateTime(2027, 1, 1));

  final year = rangeFor(PeriodKind.year, now);
  check('本年起点', year.start == DateTime(2026, 1, 1));
  check('本年终点', year.end == DateTime(2027, 1, 1));

  // 边界：季度的第一个月/最后一个月。
  final q1 = rangeFor(PeriodKind.quarter, DateTime(2026, 2, 10));
  check('Q1起点', q1.start == DateTime(2026, 1, 1));
  check('Q1终点', q1.end == DateTime(2026, 4, 1));
  final q4 = rangeFor(PeriodKind.quarter, DateTime(2026, 11, 30));
  check('Q4起点', q4.start == DateTime(2026, 10, 1));
  check('Q4终点跨年', q4.end == DateTime(2027, 1, 1));

  // PeriodSelection：全部 / 预设 / 自定义。
  const all = PeriodSelection.all();
  check('全部时间无区间', all.toRange(now) == null);
  check('全部时间文案', all.label() == '全部时间');

  const presetMonth = PeriodSelection.preset(PeriodKind.month);
  final presetRange = presetMonth.toRange(now)!;
  check('预设本月区间', presetRange.start == month.start && presetRange.end == month.end);
  check('预设本月文案', presetMonth.label() == '本月');

  // 自定义：模拟日期选择器选 12/5~12/10，内部 end 加一天变 12/11（不含）。
  final customRange = DateRange(
    start: DateTime(2026, 12, 5),
    end: DateTime(2026, 12, 11),
  );
  final custom = PeriodSelection.custom(customRange);
  check('自定义区间原样返回', identical(custom.toRange(now), customRange));
  check('自定义包含起始日', customRange.contains(DateTime(2026, 12, 5)));
  check('自定义含结束当日', customRange.contains(DateTime(2026, 12, 10, 23, 59)));
  check('自定义不含end日', !customRange.contains(DateTime(2026, 12, 11)));
  check('自定义文案', custom.label() == '12/5 - 12/10');

  // 区间文案格式化：同一年 / 跨年。
  check('同年区间文案', formatDateRange(customRange) == '12/5 - 12/10');
  final crossYear = DateRange(
    start: DateTime(2025, 12, 28),
    end: DateTime(2026, 1, 4),
  );
  check('跨年区间文案', formatDateRange(crossYear) == '2025/12/28 - 2026/1/3');

  print('=== $passed 项全部通过 ===');
}
