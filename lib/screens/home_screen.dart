import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/meeting_controller.dart';
import '../prompts/roles.dart';
import '../services/settings_repository.dart';
import '../utils/role_visual.dart';
import 'meeting_screen.dart';
import 'settings_screen.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _qCtl = TextEditingController();
  final _ctxCtl = TextEditingController();

  @override
  void dispose() {
    _qCtl.dispose();
    _ctxCtl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final q = _qCtl.text.trim();
    if (q.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('先说说你纠结的是什么')));
      return;
    }
    final settings = context.read<SettingsRepository>();
    final key = await settings.getApiKey();
    if (!mounted) return;
    if (key == null || key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先在设置里填入智谱 API Key')),
      );
      return;
    }
    final ctrl = context.read<MeetingController>();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MeetingScreen()),
    );
    ctrl.startMeeting(q: q, ctx: _ctxCtl.text);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('拍拍会议'),
        actions: [
          IconButton(
            tooltip: '历史',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ),
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '把你正在纠结的决定丢进来',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              '三个立场互相冲突的人，跟你开一场会，最后给你一张能带走的决策卡片。',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _qCtl,
              minLines: 3,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                labelText: '你的问题',
                hintText: '比如：我该不该辞职去做自媒体',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ctxCtl,
              minLines: 2,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                labelText: '背景（可选）',
                hintText: '年龄、存款、家庭情况、相关信息',
              ),
            ),
            const SizedBox(height: 24),
            Text(
              '本次出席',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            ...kDefaultRoles.map((r) => _RoleRow(roleId: r.id)),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _start,
              child: const Text('开始会议', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleRow extends StatelessWidget {
  final String roleId;
  const _RoleRow({required this.roleId});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final role = roleById(roleId);
    final v = roleVisual(context, roleId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: v.accent,
            child: Text(
              role.shortLabel.characters.first,
              style: TextStyle(
                color: v.onAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (role.stanceLabel.isNotEmpty)
                  Text(
                    role.stanceLabel,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
