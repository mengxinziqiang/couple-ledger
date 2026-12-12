import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../utils/date_range.dart';

/// 时间段选择器：全部 / 本周 / 本月 / 本季 / 本年 / 自定义起止日期。
/// 明细页与统计页共用；自定义用系统原生日期区间选择，零新增依赖。
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.selection,
    required this.onChanged,
    this.showAll = true,
  });

  final PeriodSelection selection;
  final ValueChanged<PeriodSelection> onChanged;

  /// 统计页也能选「全部时间」；某些场景可关掉该选项。
  final bool showAll;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return OutlinedButton.icon(
      onPressed: () => _pickPeriod(context),
      icon: const Icon(Icons.date_range, size: 18),
      label: Text(s.selectionLabel(selection)),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        alignment: Alignment.centerLeft,
      ),
    );
  }

  Future<void> _pickPeriod(BuildContext context) async {
    final picked = await showDialog<PeriodSelection>(
      context: context,
      builder: (ctx) {
        final s = S.of(ctx);
        return AlertDialog(
          title: Text(s.selectPeriod),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (showAll)
                    _chip(
                      ctx,
                      s.periodAll,
                      const PeriodSelection.all(),
                      selection.mode == PeriodMode.all,
                    ),
                  ...PeriodKind.values.map(
                    (p) => _chip(
                      ctx,
                      s.periodLabel(p.name),
                      PeriodSelection.preset(p),
                      selection.mode == PeriodMode.preset &&
                          selection.preset == p,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month, size: 18),
                  label: Text(s.customRange),
                  onPressed: () => _pickCustomRange(ctx),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(s.cancel),
            ),
          ],
        );
      },
    );
    if (picked != null && context.mounted) onChanged(picked);
  }

  /// 系统原生日期区间选择：返回的 end 含当天，转成内部「end 不含」语义。
  Future<void> _pickCustomRange(BuildContext ctx) async {
    final now = DateTime.now();
    final initial = selection.mode == PeriodMode.custom &&
            selection.customRange != null
        ? DateTimeRange(
            start: selection.customRange!.start,
            end: selection.customRange!.end.subtract(const Duration(days: 1)),
          )
        : null;

    final picked = await showDateRangePicker(
      context: ctx,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initial,
      helpText: S.of(ctx).selectStartEnd,
    );
    if (!ctx.mounted || picked == null) return;

    final start = DateTime(picked.start.year, picked.start.month, picked.start.day);
    // end 含当天 → 加一天变成不含，方便 DateRange.contains 直接判断。
    final endExclusive =
        DateTime(picked.end.year, picked.end.month, picked.end.day)
            .add(const Duration(days: 1));
    Navigator.of(ctx).pop(
      PeriodSelection.custom(DateRange(start: start, end: endExclusive)),
    );
  }

  Widget _chip(
    BuildContext ctx,
    String label,
    PeriodSelection value,
    bool selected,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => Navigator.of(ctx).pop(value),
    );
  }
}
