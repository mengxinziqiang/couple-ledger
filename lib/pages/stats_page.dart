import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/bill_provider.dart';
import '../utils/date_range.dart';
import '../widgets/period_selector.dart';

/// 统计页：可按 全部/周/月/季/年/自定义 切换时间段，展示分类支出与两人对比。
/// V1 用简单条形，不引入图表库。
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  PeriodSelection _selection = const PeriodSelection.preset(PeriodKind.month);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BillProvider>();
    final s = S.of(context);
    final range = _selection.toRange();
    final stats = provider.statsInRange(range);
    final categoryTotals = stats['categories'] as Map<String, double>;
    final mine = stats['mine'] as double;
    final partner = stats['partner'] as double;
    final total = stats['total'] as double;

    final max = categoryTotals.values.isEmpty
        ? 1.0
        : categoryTotals.values.reduce((a, b) => a > b ? a : b);
    final pairMax = (mine > partner ? mine : partner) == 0
        ? 1.0
        : (mine > partner ? mine : partner);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(s.stats,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),

          // 时间段选择：全部/周/月/季/年 + 自定义起止日期。
          PeriodSelector(
            selection: _selection,
            onChanged: (s) => setState(() => _selection = s),
          ),
          const SizedBox(height: 12),
          Text(
            _selection.mode == PeriodMode.custom
                ? '${s.customRangeLabel} · ${s.selectionLabel(_selection)}'
                : (range == null
                    ? '${s.selectionLabel(_selection)} · ${s.categoriesCount(categoryTotals.length)}'
                    : '${s.selectionLabel(_selection)} · ${formatDateRange(range)}'),
            style: const TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Text('${s.total} ¥ ${total.toStringAsFixed(2)}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 24),

          Text(s.categorySpending,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          if (categoryTotals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(s.noBillsInRange)),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: categoryTotals.entries.map((e) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s.categoryLabel(e.key)),
                              Text('¥ ${e.value.toStringAsFixed(2)}'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: e.value / max,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          const SizedBox(height: 24),
          Text(s.compareTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _CompareBar(
                      avatar: provider.myAvatar,
                      label: s.me,
                      amount: mine,
                      max: pairMax),
                  const SizedBox(height: 16),
                  _CompareBar(
                      avatar: provider.partnerAvatar,
                      label: s.ta,
                      amount: partner,
                      max: pairMax),
                ],
              ),
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _CompareBar extends StatelessWidget {
  const _CompareBar({
    required this.avatar,
    required this.label,
    required this.amount,
    required this.max,
  });

  final String avatar;
  final String label;
  final double amount;
  final double max;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 14,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Text(avatar, style: const TextStyle(fontSize: 15)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(label),
            const Spacer(),
            Text('¥ ${amount.toStringAsFixed(2)}'),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: amount / max,
          minHeight: 12,
          borderRadius: BorderRadius.circular(6),
        ),
      ],
    );
  }
}
