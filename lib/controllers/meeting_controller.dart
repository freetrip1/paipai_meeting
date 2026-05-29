import 'package:flutter/foundation.dart';

import '../models/meeting.dart';
import '../prompts/roles.dart';
import '../prompts/meeting_prompts.dart';
import '../services/llm_service.dart';
import '../services/decision_card_parser.dart';
import 'orchestrator_prompts.dart';
import 'role_guard.dart';

class MeetingController extends ChangeNotifier {
  final LlmService llm;
  final RoleGuard guard;

  /// 会议结束、卡片就绪后回调（批次3 用来落盘历史）。
  final void Function(MeetingSession session)? onSessionComplete;

  MeetingController(
    this.llm, {
    RoleGuard? guard,
    this.onSessionComplete,
  }) : guard = guard ?? const RoleGuard();

  MeetingStage stage = MeetingStage.input;
  String question = '';
  String userContext = '';
  String? errorMessage;
  bool isBusy = false;
  int rewriteCount = 0;
  bool decisionCardFailed = false;

  final List<Message> messages = [];
  DecisionCard? decisionCard;
  final List<Role> roles = kDefaultRoles;

  Object? _lastError;
  String _sessionId = '';

  void reset() {
    stage = MeetingStage.input;
    question = '';
    userContext = '';
    errorMessage = null;
    isBusy = false;
    rewriteCount = 0;
    decisionCardFailed = false;
    messages.clear();
    decisionCard = null;
    _lastError = null;
    _sessionId = '';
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

  // ---------- LLM 调用（含 guard 重写 + 容错） ----------

  Future<String> _chatRole({
    required Role role,
    required MessageKind kind,
    required String userContent,
    double temperature = 0.85,
  }) async {
    final base = <Map<String, String>>[
      {'role': 'user', 'content': userContent},
    ];

    String result = await llm.chat(
      systemPrompt: role.systemPrompt,
      userMessages: base,
      temperature: temperature,
    );

    for (int retry = 0; retry < 2; retry++) {
      final violations = guard.validate(role: role, kind: kind, content: result);
      if (violations.isEmpty) return result;

      final instruction =
          '${violations.map((v) => v.instruction).join(' ')} 保持你的核心观点，但满足以上约束。重新说一次。';

      rewriteCount++;
      notifyListeners();

      result = await llm.chat(
        systemPrompt: role.systemPrompt,
        userMessages: [
          ...base,
          {'role': 'assistant', 'content': result},
          {'role': 'user', 'content': instruction},
        ],
        temperature: temperature,
      );
    }
    return result;
  }

  /// 单角色调用包一层容错：任一角色失败不拖垮整场，返回降级占位消息。
  Future<Message> _safeRoleMessage({
    required Role role,
    required MessageKind kind,
    required String userContent,
    String? targetRoleId,
  }) async {
    try {
      final content = await _chatRole(
        role: role,
        kind: kind,
        userContent: userContent,
      );
      return Message(
        roleId: role.id,
        content: content,
        kind: kind,
        targetRoleId: targetRoleId,
      );
    } catch (e) {
      _lastError = e;
      return Message(
        roleId: role.id,
        content: '（${role.name}这一轮没能接上话，可稍后重试）',
        kind: kind,
        targetRoleId: targetRoleId,
        degraded: true,
      );
    }
  }

  // ---------- 主流程 ----------

  Future<void> startMeeting({required String q, String ctx = ''}) async {
    if (q.trim().isEmpty) return;
    question = q.trim();
    userContext = ctx.trim();
    messages.clear();
    decisionCard = null;
    errorMessage = null;
    decisionCardFailed = false;
    rewriteCount = 0;
    _lastError = null;
    _sessionId = DateTime.now().microsecondsSinceEpoch.toString();
    _setStage(MeetingStage.statements);

    try {
      await _runStatements();
      await _runChallenges();
      _setStage(MeetingStage.userTurn);
      _setBusy(false);
    } catch (e) {
      errorMessage = _friendlyError(e);
      isBusy = false;
      _setStage(MeetingStage.error);
    }
  }

  Future<void> _runStatements() async {
    _setBusy(true);
    final results = await Future.wait(
      roles.map(
        (r) => _safeRoleMessage(
          role: r,
          kind: MessageKind.statement,
          userContent: MeetingPrompts.statement(
            question: question,
            userContext: userContext,
          ),
        ),
      ),
    );
    // 全员失败 = 真故障（如 key 错/断网），抛出走 error 页。
    if (results.every((m) => m.degraded)) {
      throw _lastError ?? const LlmException('所有角色都没能发言');
    }
    messages.addAll(results);
    notifyListeners();
  }

  Future<void> _runChallenges() async {
    _setStage(MeetingStage.challenges);
    const pairs = [
      [0, 1],
      [1, 2],
      [2, 0],
    ];

    for (final pair in pairs) {
      final challenger = roles[pair[0]];
      final target = roles[pair[1]];

      final targetMsg = messages.firstWhere(
        (m) => m.roleId == target.id && m.kind == MessageKind.statement,
        orElse: () => Message(
          roleId: target.id,
          content: '',
          kind: MessageKind.statement,
        ),
      );
      if (targetMsg.content.isEmpty || targetMsg.degraded) continue;

      final challengeMsg = await _safeRoleMessage(
        role: challenger,
        kind: MessageKind.challenge,
        targetRoleId: target.id,
        userContent: MeetingPrompts.challenge(
          question: question,
          targetName: target.name,
          targetStatement: targetMsg.content,
        ),
      );
      messages.add(challengeMsg);
      notifyListeners();
      if (challengeMsg.degraded) continue;

      final replyMsg = await _safeRoleMessage(
        role: target,
        kind: MessageKind.challengeReply,
        targetRoleId: challenger.id,
        userContent: MeetingPrompts.challengeReply(
          question: question,
          challengerName: challenger.name,
          challengeText: challengeMsg.content,
        ),
      );
      messages.add(replyMsg);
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
      final replies = await Future.wait(
        roles.map(
          (r) => _safeRoleMessage(
            role: r,
            kind: MessageKind.roleReplyToUser,
            userContent: MeetingPrompts.replyToUser(
              question: question,
              transcript: transcript,
              userInput: input.trim(),
            ),
          ),
        ),
      );
      messages.addAll(
        replies.where(
          (m) =>
              !m.degraded &&
              !m.content.contains('（不发言）') &&
              !m.content.contains('(不发言)'),
        ),
      );
      notifyListeners();

      await _runActions();
      await _runDecisionCard();
      _persistSession();
      _setBusy(false);
    } catch (e) {
      errorMessage = _friendlyError(e);
      isBusy = false;
      _setStage(MeetingStage.error);
    }
  }

  Future<void> _runActions() async {
    _setStage(MeetingStage.actions);
    final transcript = _renderTranscript();
    final actions = await Future.wait(
      roles.map(
        (r) => _safeRoleMessage(
          role: r,
          kind: MessageKind.finalAction,
          userContent: MeetingPrompts.finalAction(
            question: question,
            transcript: transcript,
          ),
        ),
      ),
    );
    messages.addAll(actions);
    notifyListeners();
  }

  Future<void> _runDecisionCard() async {
    _setStage(MeetingStage.decisionCard);
    decisionCardFailed = false;
    final transcript = _renderTranscript();

    String raw = await llm.chat(
      systemPrompt: kOrchestratorPrompt,
      userMessages: [
        {
          'role': 'user',
          'content': MeetingPrompts.decisionCard(
            question: question,
            transcript: transcript,
          ),
        },
      ],
      temperature: 0.3,
    );

    DecisionCard? card = DecisionCardParser.tryParse(raw);

    // 一次自我修正重试（temperature 0）。
    if (card == null) {
      raw = await llm.chat(
        systemPrompt: kOrchestratorPrompt,
        userMessages: [
          {
            'role': 'user',
            'content': MeetingPrompts.decisionCardRetry(
              question: question,
              transcript: transcript,
              rawPrevious: raw,
            ),
          },
        ],
        temperature: 0,
      );
      card = DecisionCardParser.tryParse(raw);
    }

    // 仍失败 → 用已有发言拼降级兜底卡，保证永远有卡可带走。
    if (card == null) {
      card = DecisionCard.fallback(messages: messages);
      decisionCardFailed = true;
    }

    decisionCard = card;
    notifyListeners();
  }

  /// 用户在决策卡阶段手动重试生成。
  Future<void> regenerateDecisionCard() async {
    if (isBusy) return;
    _setBusy(true);
    try {
      await _runDecisionCard();
      _persistSession();
    } catch (e) {
      errorMessage = _friendlyError(e);
    } finally {
      _setBusy(false);
    }
  }

  // ---------- 行动追踪 ----------

  void toggleActionDone() {
    final card = decisionCard;
    if (card == null) return;
    decisionCard = card.copyWith(
      actionDone: !card.actionDone,
      actionDoneAt: !card.actionDone ? DateTime.now() : null,
    );
    notifyListeners();
    _persistSession();
  }

  // ---------- 持久化 ----------

  MeetingSession buildSession() => MeetingSession(
        id: _sessionId,
        createdAt: DateTime.now(),
        question: question,
        userContext: userContext,
        messages: List<Message>.unmodifiable(messages),
        card: decisionCard,
        finalStage: stage,
      );

  /// 卡片就绪即落盘；行动勾选/重生成时按相同 id 覆盖更新（仓储 upsert）。
  void _persistSession() {
    if (decisionCard == null || onSessionComplete == null) return;
    if (_sessionId.isEmpty) return;
    onSessionComplete!(buildSession());
  }

  // ---------- 辅助 ----------

  String _renderTranscript() {
    final sb = StringBuffer();
    for (final m in messages) {
      if (m.degraded) continue;
      final speaker = m.roleId == 'user' ? '用户' : roleById(m.roleId).name;
      sb.writeln('【$speaker】${m.content}');
    }
    return sb.toString();
  }

  String _friendlyError(Object e) {
    if (e is LlmException) return e.message;
    return e.toString();
  }
}
