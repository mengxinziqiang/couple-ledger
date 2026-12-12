import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/bill.dart';
import '../providers/bill_provider.dart';
import '../utils/date_range.dart';
import '../widgets/period_selector.dart';
import 'home_page.dart';

/// 明细页：按时间段/归属人筛选，点自己的账单可编辑删除，对方的只读。
class BillListPage extends StatefulWidget {
  const BillListPage({super.key});

  @override
  State<BillListPage> createState() => _BillListPageState();
}

class _BillListPageState extends State<BillListPage> {
  PeriodSelection _selection = const PeriodSelection.all(); // 默认全部时间
  String _ownerFilter = '全部'; // 全部 / 我 / TA

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BillProvider>();
    final s = S.of(context);

    final range = _selection.toRange();
    var list = provider.bills.where((b) {
      final timeOk = range == null || range.contains(b.dateTime);
      final ownerOk = _ownerFilter == '全部' ||
          (_ownerFilter == '我' && provider.isMine(b)) ||
          (_ownerFilter == 'TA' && !provider.isMine(b));
      return timeOk && ownerOk;
    }).toList();

    return SafeArea(
      child: Column(
        children: [
          // 页面大标题：与首页/统计/同步页保持同一字号字重（24px 粗体）。
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: Text(s.billDetail,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 时间段独占一行：全部/周/月/季/年 + 自定义起止日期。
                PeriodSelector(
                  selection: _selection,
                  onChanged: (s) => setState(() => _selection = s),
                ),
                const SizedBox(height: 10),
                // 归属筛选单独一行，三段等宽平分，任何屏宽都对齐。
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: '全部', label: Text(s.all)),
                      ButtonSegment(value: '我', label: Text(s.me)),
                      ButtonSegment(value: 'TA', label: Text(s.ta)),
                    ],
                    selected: {_ownerFilter},
                    onSelectionChanged: (s) =>
                        setState(() => _ownerFilter = s.first),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: provider.loading
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? Center(child: Text(s.noBillsMatched))
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final bill = list[i];
                          return BillTile(
                            bill: bill,
                            provider: provider,
                            onTap: () => _openBill(context, bill),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  /// 点账单：自己的进编辑页，对方的进只读详情弹窗。
  void _openBill(BuildContext context, Bill bill) {
    final provider = context.read<BillProvider>();
    final s = S.of(context);
    if (provider.isMine(bill)) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EditBillPage(bill: bill)),
      );
    } else {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(s.billByPartner),
          content: Text(
              '${s.fullDate(bill.dateTime)} · ${s.categoryLabel(bill.category)}\n'
              '¥ ${bill.amount.toStringAsFixed(2)}\n${bill.note}\n\n${s.readOnlyHint}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.gotIt),
            ),
          ],
        ),
      );
    }
  }
}

/// 编辑/删除自己的账单。
class EditBillPage extends StatefulWidget {
  const EditBillPage({super.key, required this.bill});

  final Bill bill;

  @override
  State<EditBillPage> createState() => _EditBillPageState();
}

class _EditBillPageState extends State<EditBillPage> {
  static const List<String> _categoryKeys = ['餐饮', '交通', '购物', '娱乐', '居家', '其他'];

  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date; // 可编辑消费日期（与记账页一致）

  @override
  void initState() {
    super.initState();
    _amountController =
        TextEditingController(text: widget.bill.amount.toStringAsFixed(2));
    _noteController = TextEditingController(text: widget.bill.note);
    _category = widget.bill.category;
    _date = widget.bill.dateTime;
  }

  /// 选择消费日期，逻辑与记账页一致（允许过去日期，最多到明天）。
  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.of(context).invalidAmount)),
      );
      return;
    }
    final provider = context.read<BillProvider>();
    await provider.updateBill(
      widget.bill.copyWith(
        amount: amount,
        category: _category,
        note: _noteController.text.trim(),
        date: _date,
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s.deleteBillTitle),
        content: Text(s.deleteBillContent),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.cancel)),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.delete)),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    await context.read<BillProvider>().deleteBill(widget.bill);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.editBill),
        actions: [
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: s.amount,
                prefixText: '¥ ',
                border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          Text(s.category,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: _categoryKeys
                .map((c) => ChoiceChip(
                      label: Text(s.categoryLabel(c)),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ))
                .toList(),
          ),
          const SizedBox(height: 24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today),
            title: Text(s.fullDate(_date)),
            trailing: Text(s.change),
            onTap: _pickDate,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteController,
            decoration: InputDecoration(
                labelText: s.note, border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(s.saveChanges),
            ),
          ),
        ],
      ),
    );
  }
}
