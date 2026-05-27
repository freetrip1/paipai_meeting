import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/llm_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyCtl = TextEditingController();
  final _modelCtl = TextEditingController();
  bool _loading = true;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final llm = context.read<LlmService>();
    _keyCtl.text = await llm.getApiKey() ?? '';
    _modelCtl.text = await llm.getModel();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final llm = context.read<LlmService>();
    await llm.setApiKey(_keyCtl.text);
    await llm.setModel(
      _modelCtl.text.trim().isEmpty ? 'glm-4-plus' : _modelCtl.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已保存')));
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _keyCtl.dispose();
    _modelCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '智谱 GLM',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '在 open.bigmodel.cn 控制台 → API Keys 复制',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _keyCtl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'API Key',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _modelCtl,
                      decoration: const InputDecoration(
                        labelText: '模型',
                        hintText: 'glm-4-plus / glm-4-air / glm-4-flash',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'coding plan 通常可用 glm-4-plus；额度紧张可换 glm-4-air',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(onPressed: _save, child: const Text('保存')),
                  ],
                ),
              ),
            ),
    );
  }
}
