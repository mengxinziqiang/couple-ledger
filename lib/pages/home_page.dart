import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/bill.dart';
import '../providers/bill_provider.dart';
import 'add_bill_page.dart';
import 'avatar_picker_sheet.dart';
import 'bill_list_page.dart';
import 'stats_page.dart';
import 'sync_page.dart';

/// 主壳：底部四个 Tab + 首页右下角「记一笔」悬浮按钮。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BillProvider>();
    final s = S.of(context);

    final message = provider.message;
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
        provider.clearMessage();
      });
    }

    final pages = <Widget>[
      HomeTab(onShowAll: () => setState(() => _index = 1)),
      const BillListPage(),
      const StatsPage(),
      const SyncPage(),
    ];

    return Scaffold(
      body: pages[_index],
      floatingActionButton: _index == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddBillPage()),
              ),
              icon: const Icon(Icons.add),
              label: Text(s.addBill),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined), label: s.tabHome),
          NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined), label: s.tabBills),
          NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined), label: s.tabStats),
          NavigationDestination(
              icon: const Icon(Icons.sync_outlined), label: s.tabSync),
        ],
      ),
    );
  }
}

/// 首页内容：本月总额 + 双人头像卡片 + 最近账单。
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onShowAll});

  final VoidCallback onShowAll;

  Future<void> _changeAvatar(BuildContext context) async {
    final provider = context.read<BillProvider>();
    final picked = await showAvatarPicker(context, current: provider.myAvatar);
    if (picked != null && context.mounted) {
      await provider.setMyAvatar(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BillProvider>();
    final s = S.of(context);
    final bills = provider.bills;
    final recent = bills.take(8).toList();

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Text(s.appName,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _TotalCard(
                total: provider.monthTotal,
                mine: provider.myMonthTotal,
                partner: provider.partnerMonthTotal,
                myAvatar: provider.myAvatar,
                partnerAvatar: provider.partnerAvatar,
                onMyAvatarTap: () => _changeAvatar(context),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(s.recentBills,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  TextButton(onPressed: onShowAll, child: Text(s.viewAll)),
                ],
              ),
            ),
          ),
          if (provider.loading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (bills.isEmpty)
            SliverFillRemaining(
              child: Center(child: Text(s.emptyHome)),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => BillTile(bill: recent[i], provider: provider),
                childCount: recent.length,
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.total,
    required this.mine,
    required this.partner,
    required this.myAvatar,
    required this.partnerAvatar,
    required this.onMyAvatarTap,
  });

  final double total;
  final double mine;
  final double partner;
  final String myAvatar;
  final String partnerAvatar;
  final VoidCallback onMyAvatarTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.monthTotal, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 6),
            Text('¥ ${total.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _PersonAmount(
                    label: s.me,
                    amount: mine,
                    avatar: myAvatar,
                    onTap: onMyAvatarTap,
                  ),
                ),
                Expanded(
                  child: _PersonAmount(
                    label: 'TA',
                    amount: partner,
                    avatar: partnerAvatar,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonAmount extends StatelessWidget {
  const _PersonAmount({
    required this.label,
    required this.amount,
    required this.avatar,
    this.onTap,
  });

  final String label;
  final double amount;
  final String avatar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor:
                  Theme.of(context).colorScheme.surface.withValues(alpha: 0.7),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(avatar, style: const TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(label,
                        style: const TextStyle(fontSize: 13, color: Colors.grey)),
                    if (onTap != null)
                      const Icon(Icons.edit_outlined, size: 12, color: Colors.grey),
                  ],
                ),
                Text('¥ ${amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 一条账单（首页和明细页共用）。
/// 头像按记账人实时取当前头像（换头像后所有账单同步更新，不用历史快照）；
/// 对方的账单带「只读」标记，并显示消费日期。
class BillTile extends StatelessWidget {
  const BillTile({super.key, required this.bill, required this.provider, this.onTap});

  final Bill bill;
  final BillProvider provider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final mine = provider.isMine(bill);
    // 关键：头像以当前设置为准，不读 bill.ownerAvatar 历史快照。
    final avatar = mine ? provider.myAvatar : provider.partnerAvatar;
    final dateLabel = s.billDate(bill.dateTime);
    final categoryLabel = s.categoryLabel(bill.category);
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Text(avatar, style: const TextStyle(fontSize: 20)),
          ),
        ),
      ),
      title: Text(bill.note.isEmpty ? categoryLabel : bill.note),
      subtitle: Text(
        '$dateLabel · $categoryLabel · ${mine ? s.me : s.readOnly}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Text('¥ ${bill.amount.toStringAsFixed(2)}',
          style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: mine ? null : Colors.grey)),
    );
  }
}
