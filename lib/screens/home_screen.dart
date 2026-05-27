import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/meeting_controller.dart';
import '../prompts/roles.dart';
import '../services/llm_service.dart';
import '../utils/role_visual.dart';
import 'meeting_screen.dart';
import 'settings_screen.dart';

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
    final llm = context.read<LlmService>();
    final key = await llm.getApiKey();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('拍拍会议'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '把你正在纠结的决定丢进来',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                '三个不同立场的角色会跟你开一场会',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _qCtl,
                minLines: 3,
                maxLines: 6,
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(
                  labelText: '你的问题',
                  hintText: '比如：我该不该辞职去做自媒体',
                  border: OutlineInputBorder(),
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
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              const Text('本次出席：', style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kDefaultRoles
                    .map(
                      (r) => Chip(
                        backgroundColor: colorForRole(r.id).withOpacity(0.1),
                        side: BorderSide(
                          color: colorForRole(r.id).withOpacity(0.4),
                        ),
                        avatar: CircleAvatar(
                          backgroundColor: colorForRole(r.id),
                          child: Text(
                            r.shortLabel.characters.first,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        label: Text(r.name),
                      ),
                    )
                    .toList(),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _start,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('开始会议', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
