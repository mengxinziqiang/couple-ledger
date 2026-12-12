import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/bill_provider.dart';

/// 记账页：只记「我」自己的支出，没有付款人选择（从根上避免重复记账）。
class AddBillPage extends StatefulWidget {
  const AddBillPage({super.key});

  @override
  State<AddBillPage> createState() => _AddBillPageState();
}

class _AddBillPageState extends State<AddBillPage> {
  // 存储始终用中文 key（保证同步协议与老数据兼容），展示时按语言翻译。
  static const List<String> _categoryKeys = ['餐饮', '交通', '购物', '娱乐', '居家', '其他'];

  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String _category = _categoryKeys.first;
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.of(context).invalidAmount)),
      );
      return;
    }

    setState(() => _saving = true);
    await context.read<BillProvider>().addBill(
          amount: amount,
          category: _category,
          note: _noteController.text.trim(),
          date: _date,
        );
    if (!mounted) return;
    Navigator.of(context).pop(); // 保存后返回上一页，首页自动刷新
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.addBill)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: InputDecoration(
              labelText: s.amount,
              prefixText: '¥ ',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          Text(s.category,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: _categoryKeys.map((c) {
              return ChoiceChip(
                label: Text(s.categoryLabel(c)),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              );
            }).toList(),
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
              labelText: s.noteOptional,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(s.save),
            ),
          ),
        ],
      ),
    );
  }
}
