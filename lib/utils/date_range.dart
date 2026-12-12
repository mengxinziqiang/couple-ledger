/// 统计时间段的起止区间（纯 Dart，便于单元测试）。
/// [start] 含，[end] 不含。
class DateRange {
  final DateTime start;
  final DateTime end;

  const DateRange({required this.start, required this.end});

  bool contains(DateTime t) =>
      !t.isBefore(start) && t.isBefore(end);

  @override
  String toString() =>
      'DateRange(${_fmt(start)} ~ ${_fmt(end)})';

  static String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// 预设时间段类型。
enum PeriodKind { week, month, quarter, year }

extension PeriodKindLabel on PeriodKind {
  String get label => switch (this) {
        PeriodKind.week => '本周',
        PeriodKind.month => '本月',
        PeriodKind.quarter => '本季',
        PeriodKind.year => '本年',
      };
}

/// 根据"现在"和预设类型算出区间。周以周一为起点。
DateRange rangeFor(PeriodKind kind, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  switch (kind) {
    case PeriodKind.week:
      final monday = today.subtract(Duration(days: now.weekday - 1));
      return DateRange(start: monday, end: monday.add(const Duration(days: 7)));
    case PeriodKind.month:
      return DateRange(
        start: DateTime(now.year, now.month),
        end: DateTime(now.year, now.month + 1),
      );
    case PeriodKind.quarter:
      final qStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
      return DateRange(
        start: DateTime(now.year, qStartMonth),
        end: DateTime(now.year, qStartMonth + 3),
      );
    case PeriodKind.year:
      return DateRange(
        start: DateTime(now.year),
        end: DateTime(now.year + 1),
      );
  }
}

/// 紧凑可读的区间标签（跨设备都不会太长）。
String formatDateRange(DateRange r) {
  String fmt(DateTime d) => '${d.month}/${d.day}';
  // end 不含，显示时减一天更贴合用户直觉。
  final last = r.end.subtract(const Duration(days: 1));
  if (r.start.year != last.year) {
    return '${r.start.year}/${fmt(r.start)} - ${last.year}/${fmt(last)}';
  }
  return '${fmt(r.start)} - ${fmt(last)}';
}

/// 时间段选择的模式：全部、预设（周/月/季/年）、自定义起止。
enum PeriodMode { all, preset, custom }

/// 一次时间段选择。明细页与统计页共用。
/// 转成 [DateRange] 后，null 表示「全部时间」（即不过滤）。
class PeriodSelection {
  const PeriodSelection.all()
      : mode = PeriodMode.all,
        preset = PeriodKind.month,
        customRange = null;

  const PeriodSelection.preset(this.preset)
      : mode = PeriodMode.preset,
        customRange = null;

  const PeriodSelection.custom(this.customRange)
      : mode = PeriodMode.custom,
        preset = PeriodKind.month;

  final PeriodMode mode;
  final PeriodKind preset;
  final DateRange? customRange;

  /// 转成实际区间；[now] 便于测试注入，默认取当前时间。
  DateRange? toRange([DateTime? now]) {
    switch (mode) {
      case PeriodMode.all:
        return null;
      case PeriodMode.preset:
        return rangeFor(preset, now ?? DateTime.now());
      case PeriodMode.custom:
        return customRange;
    }
  }

  /// 按钮上的短文案。
  String label() {
    switch (mode) {
      case PeriodMode.all:
        return '全部时间';
      case PeriodMode.preset:
        return preset.label;
      case PeriodMode.custom:
        return customRange == null ? '自定义' : formatDateRange(customRange!);
    }
  }
}
