import 'dart:convert';
import 'package:flutter/foundation.dart';

import '../models/meeting.dart';
import '../prompts/roles.dart';
import '../services/llm_service.dart';
import 'orchestrator_prompts.dart';

class MeetingController extends ChangeNotifier {
  final LlmService llm;
  MeetingController(this.llm);

  MeetingStage stage = MeetingStage.input;
  String question = '';
  String userContext = '';
  String? errorMessage;
  bool isBusy = false;

  final List<Message> messages = [];
  DecisionCard? decisionCard;
  final List<Role> roles = kDefaultRoles;

  void reset() {
    stage = MeetingStage.input;
    question = '';
    userContext = '';
    errorMessage = null;
    isBusy = false;
    messages.clear();
    decisionCard = null;
    notifyListeners();
  }

  void _setStage(MeetingStage s) {
    stage = s;
    notifyListeners();
  }

  void _setBusy(bool b) {
    isBusy = b;
    notifyListeners();
  }

  Future<void> startMeeting({required String q, String ctx = ''}) async {
    if (q.trim().isEmpty) return;
    question = q.trim();
    userContext = ctx.trim();
    messages.clear();
    decisionCard = null;
    errorMessage = null;
    _setStage(MeetingStage.statements);

    try {
      await _runStatements();
      await _runChallenges();
      _setStage(MeetingStage.userTurn);
      _setBusy(false);
    } catch (e) {
      errorMessage = e.toString();
      isBusy = false;
      _setStage(MeetingStage.error);
    }
  }

  String _wrapUserQuestion() {
    final ctxLine = userContext.isNotEmpty ? '\n\n我的背景：$userContext' : '';
    return '我现在面临一个决定，想听听你的看法。\n\n问题：$question$ctxLine\n\n请基于你的视角直接说，遵守你的语言风格和字数限制。直接说话，不要任何元描述（不要写"作为一个 X，我..."这类）。';
  }

  Future<void> _runStatements() async {
    _setBusy(true);
    final tasks = roles.map((r) async {
      final reply = await llm.chat(
        systemPrompt: r.systemPrompt,
        userMessages: [
          {'role': 'user', 'content': _wrapUserQuestion()},
        ],
      );
      return Message(
        roleId: r.id,
        content: reply,
        kind: MessageKind.statement,
      );
    }).toList();

    final results = await Future.wait(tasks);
    messages.addAll(results);
    notifyListeners();
  }

  Future<void> _runChallenges() async {
    _setStage(MeetingStage.challenges);
    final pairs = [
      [0, 1],
      [1, 2],
      [2, 0],
    ];

    for (final pair in pairs) {
      final challenger = roles[pair[0]];
      final target = roles[pair[1]];

      final targetStatement = messages
          .firstWhere(
            (m) =>
                m.roleId == target.id && m.kind == MessageKind.statement,
          )
          .content;

      final challenge = await llm.chat(
        systemPrompt: challenger.systemPrompt,
        userMessages: [
          {
            'role': 'user',
            'content':
                '原问题：$question\n\n${target.name}刚才说了这段话：\n「$targetStatement」\n\n你最不同意的是哪一点？挑出来反驳一句，不超过 50 字。直接说话。',
          },
        ],
      );
      messages.add(
        Message(
          roleId: challenger.id,
          content: challenge,
          kind: MessageKind.challenge,
          targetRoleId: target.id,
        ),
      );
      notifyListeners();

      final reply = await llm.chat(
        systemPrompt: target.systemPrompt,
        userMessages: [
          {
            'role': 'user',
            'content':
                '原问题：$question\n\n${challenger.name}刚才反驳你说：\n「$challenge」\n\n回他一句，不超过 50 字。不要让步，也不要重复你之前说过的话。',
          },
        ],
      );
      messages.add(
        Message(
          roleId: target.id,
          content: reply,
          kind: MessageKind.challengeReply,
          targetRoleId: challenger.id,
        ),
      );
      notifyListeners();
    }
  }

  Future<void> submitUserInput(String input) async {
    if (input.trim().isEmpty || isBusy) return;
    messages.add(
      Message(
        roleId: 'user',
        content: input.trim(),
        kind: MessageKind.userInput,
      ),
    );
    notifyListeners();
    _setBusy(true);

    try {
      final transcript = _renderTranscript();
      final tasks = roles.map((r) async {
        final reply = await llm.chat(
          systemPrompt: r.systemPrompt,
          userMessages: [
            {
              'role': 'user',
              'content':
                  '原问题：$question\n\n之前的会议记录：\n$transcript\n\n用户刚才补充说：「${input.trim()}」\n\n如果这跟你的关注点有关，回一句（不超过 50 字）；如果跟你的视角无关，只回复一个字符串：（不发言）',
            },
          ],
        );
        return Message(
          roleId: r.id,
          content: reply,
          kind: MessageKind.roleReplyToUser,
        );
      }).toList();

      final replies = await Future.wait(tasks);
      messages.addAll(
        replies.where(
          (m) =>
              !m.content.contains('（不发言）') &&
              !m.content.contains('(不发言)'),
        ),
      );
      notifyListeners();

      await _runActions();
      await _runDecisionCard();
      _setBusy(false);
    } catch (e) {
      errorMessage = e.toString();
      isBusy = false;
      _setStage(MeetingStage.error);
    }
  }

  Future<void> _runActions() async {
    _setStage(MeetingStage.actions);
    final transcript = _renderTranscript();
    final tasks = roles.map((r) async {
      final action = await llm.chat(
        systemPrompt: r.systemPrompt,
        userMessages: [
          {
            'role': 'user',
            'content':
                '原问题：$question\n\n会议记录：\n$transcript\n\n基于你的视角，给一个具体可执行的下一步动作。要求：动词开头，今晚或本周可做，可被外人验证。不超过 60 字。直接说动作，不要解释。',
          },
        ],
      );
      return Message(
        roleId: r.id,
        content: action,
        kind: MessageKind.finalAction,
      );
    }).toList();
    final actions = await Future.wait(tasks);
    messages.addAll(actions);
    notifyListeners();
  }

  Future<void> _runDecisionCard() async {
    _setStage(MeetingStage.decisionCard);
    final transcript = _renderTranscript();
    final raw = await llm.chat(
      systemPrompt: kOrchestratorPrompt,
      userMessages: [
        {
          'role': 'user',
          'content':
              '原问题：$question\n\n会议记录：\n$transcript\n\n请基于以上记录，生成决策卡片，严格按要求的 JSON 格式输出。',
        },
      ],
      temperature: 0.3,
    );
    decisionCard = _parseDecisionCard(raw);
    notifyListeners();
  }

  String _renderTranscript() {
    final sb = StringBuffer();
    for (final m in messages) {
      final speaker = m.roleId == 'user'
          ? '用户'
          : kDefaultRoles.firstWhere((r) => r.id == m.roleId).name;
      sb.writeln('【$speaker】${m.content}');
    }
    return sb.toString();
  }

  DecisionCard? _parseDecisionCard(String raw) {
    final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw);
    if (match == null) return null;
    try {
      final data = jsonDecode(match.group(0)!);
      final questions = (data['questions'] as List).cast<String>();
      final paths = (data['paths'] as List)
          .map(
            (p) => PathOption(
              label: p['label'] as String,
              condition: p['condition'] as String,
            ),
          )
          .toList();
      return DecisionCard(
        questions: questions,
        paths: paths,
        oneAction: data['oneAction'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}
