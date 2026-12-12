import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../providers/bill_provider.dart';

/// 弹出预设头像选择面板（按情侣主题分组），返回选中的 emoji；取消返回 null。
Future<String?> showAvatarPicker(BuildContext context,
    {required String current}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome,
                    size: 18, color: Theme.of(ctx).colorScheme.primary),
                const SizedBox(width: 8),
                Text(S.of(ctx).pickAvatar,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 6),
            Text(S.of(ctx).pickAvatarHint,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: BillProvider.avatarGroups.entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 分组标签：柔和胶囊，弱化视觉重量。
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(ctx)
                                  .colorScheme
                                  .primaryContainer
                                  .withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(S.of(ctx).avatarGroup(entry.key),
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(ctx)
                                        .colorScheme
                                        .onPrimaryContainer)),
                          ),
                          const SizedBox(height: 12),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 6,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                            ),
                            itemCount: entry.value.length,
                            itemBuilder: (_, i) {
                              final avatar = entry.value[i];
                              final selected = avatar == current;
                              return InkWell(
                                onTap: () => Navigator.of(ctx).pop(avatar),
                                borderRadius: BorderRadius.circular(16),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? Theme.of(ctx)
                                              .colorScheme
                                              .primaryContainer
                                          : Theme.of(ctx)
                                              .colorScheme
                                              .surfaceContainerLowest,
                                      borderRadius: BorderRadius.circular(16),
                                      // 边框大幅淡化：仅选中时一圈很淡的主题色。
                                      border: selected
                                          ? Border.all(
                                              color: Theme.of(ctx)
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.5),
                                              width: 1.5)
                                          : null,
                                    ),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        // FittedBox 保证 emoji 在小屏也不溢出格子边界。
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Padding(
                                            padding: const EdgeInsets.all(8),
                                            child: Text(avatar,
                                                style:
                                                    const TextStyle(fontSize: 28)),
                                          ),
                                        ),
                                        if (selected)
                                          Positioned(
                                            top: 2,
                                            right: 2,
                                            child: Icon(
                                              Icons.check_circle,
                                              size: 15,
                                              color: Theme.of(ctx)
                                                  .colorScheme
                                                  .primary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
