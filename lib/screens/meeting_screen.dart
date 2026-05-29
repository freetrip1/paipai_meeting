import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../controllers/meeting_controller.dart';
import '../models/meeting.dart';
import '../prompts/roles.dart';
import '../theme/app_theme.dart';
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
                    if (ctrl.isBusy) _BusyIndicator(stage: ctrl.stage),
                    if (ctrl.decisionCard != null)
                      _DecisionCardView(
                        card: ctrl.decisionCard!,
                        failed: ctrl.decisionCardFailed,
                        busy: ctrl.isBusy,
                        onToggleAction: ctrl.toggleActionDone,
                        onRegenerate: ctrl.regenerateDecisionCard,
                      ),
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
    final cs = Theme.of(context).colorScheme;
    final idx = _order.indexOf(stage);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: cs.surfaceContainerHighest,
      child: Row(
        children: [
          for (var i = 0; i < _order.length; i++) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (idx >= 0 && i <= idx) ? cs.primary : cs.outlineVariant,
              ),
            ),
            if (i < _order.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  color: (idx >= 0 && i < idx) ? cs.primary : cs.outlineVariant,
                ),
              ),
          ],
          const SizedBox(width: 12),
          Text(
            _labels[stage] ?? '',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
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
    final cs = Theme.of(context).colorScheme;
    if (message.kind == MessageKind.userInput) {
      return _UserBubble(content: message.content);
    }
    final role = roleById(message.roleId);
    final v = roleVisual(context, message.roleId);

    String? badge;
    switch (message.kind) {
      case MessageKind.challenge:
        if (message.targetRoleId != null) {
          badge = '反驳 → ${roleById(message.targetRoleId!).shortLabel}';
        }
        break;
      case MessageKind.challengeReply:
        badge = '回应';
        break;
      case MessageKind.finalAction:
        badge = '下一步';
        break;
      case MessageKind.roleReplyToUser:
        badge = '回应你';
        break;
      default:
        badge = null;
    }

    final isAction = message.kind == MessageKind.finalAction;
    final bubbleColor = message.degraded
        ? cs.surfaceContainerHigh
        : (isAction ? cs.secondaryContainer : cs.surfaceContainerHighest);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: v.accent,
            radius: 18,
            child: Text(
              role.shortLabel.characters.first,
              style: TextStyle(color: v.onAccent, fontWeight: FontWeight.w700),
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
                          color: v.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(kRadiusChip),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(fontSize: 10, color: v.accent),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.circular(kRadiusBubble),
                  ),
                  child: Text(
                    message.content,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      fontStyle: message.degraded
                          ? FontStyle.italic
                          : FontStyle.normal,
                      color: message.degraded ? cs.onSurfaceVariant : null,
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

class _UserBubble extends StatelessWidget {
  final String content;
  const _UserBubble({required this.content});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 48),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(kRadiusBubble),
        ),
        child: Text(
          content,
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
            color: cs.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

class _BusyIndicator extends StatelessWidget {
  final MeetingStage stage;
  const _BusyIndicator({required this.stage});

  String get _text {
    switch (stage) {
      case MeetingStage.statements:
        return '三人正在各自思考…';
      case MeetingStage.challenges:
        return '他们开始互相质询…';
      case MeetingStage.actions:
        return '正在给你具体行动…';
      case MeetingStage.decisionCard:
        return '正在生成决策卡片…';
      default:
        return '正在生成…';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(_text, style: TextStyle(color: cs.onSurfaceVariant)),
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
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(top: BorderSide(color: cs.outlineVariant)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                '你可以追问、反驳或补充背景。发完之后他们会各给一个具体动作 + 决策卡片',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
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
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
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
  final bool failed;
  final bool busy;
  final VoidCallback onToggleAction;
  final Future<void> Function() onRegenerate;

  const _DecisionCardView({
    required this.card,
    required this.failed,
    required this.busy,
    required this.onToggleAction,
    required this.onRegenerate,
  });

  String _asText() {
    final b = StringBuffer()
      ..writeln('【决策卡片】')
      ..writeln('\n你该先想清楚的 3 个问题：');
    for (final q in card.questions) {
      b.writeln('· $q');
    }
    b.writeln('\n三条可能路径：');
    for (final p in card.paths) {
      b.writeln('· ${p.label}　${p.condition}');
    }
    b.writeln('\n今晚能做的一件事：\n${card.oneAction}');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(kRadiusCard),
        border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_turned_in, color: cs.primary, size: 20),
              const SizedBox(width: 6),
              Text('决策卡片', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              IconButton(
                tooltip: '复制',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _asText()));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制决策卡片')),
                  );
                },
              ),
            ],
          ),
          if (failed)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '这张卡是从发言里临时拼的，模型没能正常生成。',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.error,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => onRegenerate(),
                    child: const Text('重新生成'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          _section(context, '🎯 你该先想清楚的 3 个问题'),
          const SizedBox(height: 6),
          for (final q in card.questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('· $q', style: const TextStyle(height: 1.5)),
            ),
          const SizedBox(height: 14),
          _section(context, '🛤 三条可能路径'),
          const SizedBox(height: 6),
          for (final p in card.paths)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: RichText(
                text: TextSpan(
                  style: DefaultTextStyle.of(context).style.copyWith(
                        fontSize: 14,
                        height: 1.5,
                      ),
                  children: [
                    TextSpan(
                      text: '· ${p.label}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(
                      text: '　${p.condition}',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          InkWell(
            onTap: onToggleAction,
            borderRadius: BorderRadius.circular(kRadiusBubble),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(kRadiusBubble),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    card.actionDone
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: cs.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '今晚能做的一件事',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onPrimaryContainer.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          card.oneAction,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            height: 1.5,
                            color: cs.onPrimaryContainer,
                            decoration: card.actionDone
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
}

class _ErrorBox extends StatelessWidget {
  final String message;
  const _ErrorBox({required this.message});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(kRadiusBubble),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: cs.onErrorContainer, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
