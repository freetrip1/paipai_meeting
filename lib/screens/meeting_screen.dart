import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/meeting_controller.dart';
import '../models/meeting.dart';
import '../prompts/roles.dart';
import '../utils/role_visual.dart';

class MeetingScreen extends StatefulWidget {
  const MeetingScreen({super.key});
  @override
  State<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends State<MeetingScreen> {
  final _scrollCtl = ScrollController();
  final _inputCtl = TextEditingController();

  @override
  void dispose() {
    _scrollCtl.dispose();
    _inputCtl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtl.hasClients) {
        _scrollCtl.animateTo(
          _scrollCtl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _submitUserInput() {
    final input = _inputCtl.text.trim();
    if (input.isEmpty) return;
    _inputCtl.clear();
    context.read<MeetingController>().submitUserInput(input);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MeetingController>(
      builder: (ctx, ctrl, _) {
        _scrollToBottom();
        return Scaffold(
          appBar: AppBar(
            title: Text(
              ctrl.question.isEmpty ? '会议中' : ctrl.question,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: '重开',
                onPressed: () {
                  ctrl.reset();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
          body: Column(
            children: [
              _StageBar(stage: ctrl.stage),
              Expanded(
                child: ListView(
                  controller: _scrollCtl,
                  padding: const EdgeInsets.all(16),
                  children: [
                    ...ctrl.messages.map((m) => _MessageView(message: m)),
                    if (ctrl.isBusy) const _BusyIndicator(),
                    if (ctrl.decisionCard != null)
                      _DecisionCardView(card: ctrl.decisionCard!),
                    if (ctrl.stage == MeetingStage.error)
                      _ErrorBox(message: ctrl.errorMessage ?? '出错了'),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              if (ctrl.stage == MeetingStage.userTurn && !ctrl.isBusy)
                _UserInputBar(
                  controller: _inputCtl,
                  onSubmit: _submitUserInput,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StageBar extends StatelessWidget {
  final MeetingStage stage;
  const _StageBar({required this.stage});

  static const _labels = {
    MeetingStage.input: '准备中',
    MeetingStage.statements: '各自陈述',
    MeetingStage.challenges: '互相质询',
    MeetingStage.userTurn: '你来插话',
    MeetingStage.actions: '给行动',
    MeetingStage.decisionCard: '决策卡片',
    MeetingStage.error: '出错了',
  };

  static const _order = [
    MeetingStage.statements,
    MeetingStage.challenges,
    MeetingStage.userTurn,
    MeetingStage.actions,
    MeetingStage.decisionCard,
  ];

  @override
  Widget build(BuildContext context) {
    final idx = _order.indexOf(stage);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: Colors.grey.shade100,
      child: Row(
        children: [
          for (var i = 0; i < _order.length; i++) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= idx && idx >= 0
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey.shade400,
              ),
            ),
            if (i < _order.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  color: i < idx
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey.shade300,
                ),
              ),
          ],
          const SizedBox(width: 12),
          Text(
            _labels[stage] ?? '',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  final Message message;
  const _MessageView({required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.kind == MessageKind.userInput) {
      return _UserBubble(content: message.content);
    }
    final role = roleById(message.roleId);
    final color = colorForRole(role.id);
    String? badge;
    if (message.kind == MessageKind.challenge && message.targetRoleId != null) {
      badge = '反驳 → ${roleById(message.targetRoleId!).shortLabel}';
    } else if (message.kind == MessageKind.challengeReply) {
      badge = '回应';
    } else if (message.kind == MessageKind.finalAction) {
      badge = '下一步';
    } else if (message.kind == MessageKind.roleReplyToUser) {
      badge = '回应你';
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: color,
            radius: 18,
            child: Text(
              role.shortLabel.characters.first,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      role.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(fontSize: 10, color: color),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: message.kind == MessageKind.finalAction
                        ? color.withOpacity(0.08)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: message.kind == MessageKind.finalAction
                        ? Border.all(color: color.withOpacity(0.3))
                        : null,
                  ),
                  child: Text(
                    message.content,
                    style: const TextStyle(fontSize: 15, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  final String content;
  const _UserBubble({required this.content});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 48),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(content, style: const TextStyle(fontSize: 15, height: 1.5)),
      ),
    );
  }
}

class _BusyIndicator extends StatelessWidget {
  const _BusyIndicator();
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 10),
          Text('正在生成…', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

class _UserInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSubmit;
  const _UserInputBar({required this.controller, required this.onSubmit});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                '你可以追问、反驳、或补充背景。发完之后他们会各给一个具体动作 + 决策卡片',
                style: TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: '说点什么…',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: onSubmit,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DecisionCardView extends StatelessWidget {
  final DecisionCard card;
  const _DecisionCardView({required this.card});
  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primary.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_turned_in, color: primary, size: 20),
              const SizedBox(width: 6),
              const Text(
                '决策卡片',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '🎯 你该先想清楚的 3 个问题',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final q in card.questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('· $q'),
            ),
          const SizedBox(height: 14),
          const Text(
            '🛤 三条可能路径',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final p in card.paths)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(color: Colors.black, fontSize: 14),
                  children: [
                    TextSpan(
                      text: '· ${p.label}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(
                      text: '   ${p.condition}',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('✅ ', style: TextStyle(fontSize: 16)),
                Expanded(
                  child: Text(
                    card.oneAction,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  const _ErrorBox({required this.message});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
