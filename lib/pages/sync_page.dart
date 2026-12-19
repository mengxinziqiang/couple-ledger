import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_version.dart';
import '../l10n/app_strings.dart';
import '../providers/bill_provider.dart';
import 'avatar_picker_sheet.dart';

/// 同步设置页：面对面配对（创建/加入）。
/// 同一 WiFi 或个人热点下，一台出码、一台输码即可连接。
class SyncPage extends StatefulWidget {
  const SyncPage({super.key});

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  final _codeController = TextEditingController();
  bool _showJoin = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _changeAvatar() async {
    final provider = context.read<BillProvider>();
    final picked = await showAvatarPicker(context, current: provider.myAvatar);
    if (picked != null && mounted) {
      await provider.setMyAvatar(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BillProvider>();
    final s = S.of(context);
    final code = provider.pairingCode;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(s.faceToFace,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(s.syncIntro,
              style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 20),

          // 我的头像：点头像从预设里挑一个。
          Card(
            child: ListTile(
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(provider.myAvatar,
                      style: const TextStyle(fontSize: 26)),
                ),
              ),
              title: Text(s.myAvatar,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(s.avatarTapHint),
              trailing: const Icon(Icons.edit_outlined),
              onTap: _changeAvatar,
            ),
          ),
          const SizedBox(height: 16),

          // 已配对：显示双方头像 + 同步/解除按钮。
          if (provider.isPaired)
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _AvatarBubble(avatar: provider.myAvatar, label: s.me),
                        const SizedBox(width: 24),
                        const Icon(Icons.link, size: 20),
                        const SizedBox(width: 24),
                        _AvatarBubble(avatar: provider.partnerAvatar, label: s.ta),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(s.paired,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Tooltip(
                            message: s.autoSyncHint,
                            child: FilledButton.icon(
                              onPressed:
                                  provider.syncing ? null : provider.syncNow,
                              icon: provider.syncing
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.autorenew),
                              label: Text(provider.syncing
                                  ? s.syncingNow
                                  : s.autoSync),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: provider.disconnect,
                          child: Text(s.unpair),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          if (provider.isPaired) const SizedBox(height: 24),

          // 两个主入口：创建配对 / 加入配对。
          if (!provider.isPaired) ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: provider.pairing ? null : provider.createPairing,
                    icon: const Icon(Icons.qr_code_2),
                    label: Text(s.createPairing),
                    style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: code != null
                        ? null
                        : () => setState(() => _showJoin = true),
                    icon: const Icon(Icons.login),
                    label: Text(s.joinPairing),
                    style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 创建方：大字显示配对码。
            if (code != null)
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(s.tellCode, style: const TextStyle(fontSize: 14)),
                      const SizedBox(height: 12),
                      SelectableText(
                        code,
                        style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 4),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: provider.cancelPairing,
                        child: Text(s.cancelCode),
                      ),
                    ],
                  ),
                ),
              ),

            // 加入方：输入 6 位码。
            if (_showJoin && code == null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.enterCode,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _codeController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        autofocus: true,
                        style: const TextStyle(
                            fontSize: 28, letterSpacing: 8),
                        decoration: InputDecoration(
                          hintText: s.sixDigits,
                          counterText: '',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: provider.pairing
                              ? null
                              : () => provider.joinPairing(_codeController.text),
                          icon: provider.pairing
                              ? const SizedBox(
                                  height: 16,
                                  width: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.link),
                          label: Text(provider.pairing
                              ? s.searchingPartner
                              : s.connectAndSync),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],

          const SizedBox(height: 20),

          // 上次同步时间。
          if (provider.lastSyncAt != null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.schedule,
                    size: 14, color: Theme.of(context).colorScheme.outline),
                const SizedBox(width: 6),
                Text(
                  '${s.lastSync}：${s.relativeSyncTime(provider.lastSyncAt!)}',
                  style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.outline),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],

          // 连接须知：三条要点，言简意赅。
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.connectNotes,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(s.noteSameNetwork,
                      style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(s.noteBothOpen,
                      style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(s.noteReadOnly,
                      style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // 版本号：两台手机核对是否同一版本，避免协议不一致导致同步失败。
          Center(
            child: Text(
              '${s.versionLabel} ${AppVersion.display}',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _AvatarBubble extends StatelessWidget {
  const _AvatarBubble({required this.avatar, required this.label});

  final String avatar;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(avatar, style: const TextStyle(fontSize: 30)),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}
