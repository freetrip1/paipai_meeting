enum MeetingStage {
  input,
  statements,
  challenges,
  userTurn,
  actions,
  decisionCard,
  error,
}

enum MessageKind {
  statement,
  challenge,
  challengeReply,
  userInput,
  roleReplyToUser,
  finalAction,
}

/// 角色强制信号词规则类型。
enum SignalType {
  /// 必须包含数字（阿拉伯或中文数字）。
  needsNumber,

  /// 必须包含问号（反问）。
  needsQuestion,

  /// 陈述阶段必须以指定开头词之一开头。
  statementOpener,
}

/// 承载角色信号词检测规则的结构体。
class SignalRule {
  final SignalType type;

  /// 当 type == statementOpener 时使用的开头白名单。
  final List<String> openers;

  const SignalRule({required this.type, this.openers = const []});
}

class Role {
  final String id;
  final String name;
  final String shortLabel;
  final String systemPrompt;

  /// 鸡汤禁词列表（仅对设置了的角色生效，子串匹配，默认空）。
  final List<String> bannedWords;

  /// 强制信号词规则（可空）。
  final SignalRule? signalRule;

  /// 首页出席卡立场标签，如「算账的人」。
  final String stanceLabel;

  const Role({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.systemPrompt,
    this.bannedWords = const [],
    this.signalRule,
    this.stanceLabel = '',
  });
}

class Message {
  final String id;
  final String roleId;
  final String content;
  final MessageKind kind;
  final String? targetRoleId;
  final DateTime createdAt;

  /// guard 重写耗尽 / 角色缺席等降级标记。
  final bool degraded;

  Message({
    String? id,
    required this.roleId,
    required this.content,
    required this.kind,
    this.targetRoleId,
    DateTime? createdAt,
    this.degraded = false,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
       createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'roleId': roleId,
    'content': content,
    'kind': kind.name,
    'targetRoleId': targetRoleId,
    'createdAt': createdAt.toIso8601String(),
    'degraded': degraded,
  };

  factory Message.fromJson(Map<String, dynamic> json) {
    MessageKind kind;
    try {
      kind = MessageKind.values.byName(json['kind']?.toString() ?? '');
    } catch (_) {
      kind = MessageKind.statement;
    }
    DateTime createdAt;
    try {
      createdAt =
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now();
    } catch (_) {
      createdAt = DateTime.now();
    }
    return Message(
      id: json['id']?.toString(),
      roleId: json['roleId']?.toString() ?? 'unknown',
      content: json['content']?.toString() ?? '',
      kind: kind,
      targetRoleId: json['targetRoleId']?.toString(),
      createdAt: createdAt,
      degraded: json['degraded'] == true,
    );
  }
}

class PathOption {
  final String label;
  final String condition;

  const PathOption({required this.label, required this.condition});

  Map<String, dynamic> toJson() => {
    'label': label,
    'condition': condition,
  };

  factory PathOption.fromJson(Map<String, dynamic> json) => PathOption(
    label: json['label']?.toString() ?? '',
    condition: json['condition']?.toString() ?? '',
  );
}

class DecisionCard {
  final List<String> questions;
  final List<PathOption> paths;
  final String oneAction;

  /// 行动追踪：用户是否已完成 oneAction。
  final bool actionDone;
  final DateTime? actionDoneAt;

  const DecisionCard({
    required this.questions,
    required this.paths,
    required this.oneAction,
    this.actionDone = false,
    this.actionDoneAt,
  });

  DecisionCard copyWith({bool? actionDone, DateTime? actionDoneAt}) {
    return DecisionCard(
      questions: questions,
      paths: paths,
      oneAction: oneAction,
      actionDone: actionDone ?? this.actionDone,
      actionDoneAt: actionDoneAt ?? this.actionDoneAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'questions': questions,
    'paths': paths.map((p) => p.toJson()).toList(),
    'oneAction': oneAction,
    'actionDone': actionDone,
    'actionDoneAt': actionDoneAt?.toIso8601String(),
  };

  factory DecisionCard.fromJson(Map<String, dynamic> json) {
    final questions =
        (json['questions'] as List?)
            ?.map((e) => e?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList() ??
        <String>[];
    final paths =
        (json['paths'] as List?)
            ?.whereType<Map>()
            .map((p) => PathOption.fromJson(Map<String, dynamic>.from(p)))
            .toList() ??
        <PathOption>[];
    return DecisionCard(
      questions: questions,
      paths: paths,
      oneAction: json['oneAction']?.toString() ?? '',
      actionDone: json['actionDone'] == true,
      actionDoneAt: json['actionDoneAt'] != null
          ? DateTime.tryParse(json['actionDoneAt'].toString())
          : null,
    );
  }

  /// 降级兜底卡：从已有 messages 的 finalAction 拼出一张可用卡片，保证永远有卡。
  factory DecisionCard.fallback({required List<Message> messages}) {
    final finalActions = messages
        .where((m) => m.kind == MessageKind.finalAction)
        .toList();
    final challenges = messages
        .where((m) => m.kind == MessageKind.challenge)
        .toList();

    final questions = <String>[];
    for (final c in challenges) {
      final first = c.content.split(RegExp(r'[。？?！!\n]')).firstWhere(
        (s) => s.trim().isNotEmpty,
        orElse: () => '',
      );
      if (first.trim().isNotEmpty) questions.add(first.trim());
      if (questions.length >= 3) break;
    }
    while (questions.length < 3) {
      const templates = [
        '你真正想要的是什么？',
        '不做这个决定，你在保护什么？',
        '这个决定的不可见代价是什么？',
      ];
      questions.add(templates[questions.length]);
    }

    final paths = const [
      PathOption(label: '立刻做', condition: '当你已经算清代价、且现金流安全时'),
      PathOption(label: '试三个月', condition: '当你想低成本验证、又不想全押时'),
      PathOption(label: '暂不决策', condition: '当这只是为缓解焦虑而设的伪问题时'),
    ];

    String oneAction = '';
    final austrian = finalActions.where((m) => m.roleId == 'austrian');
    if (austrian.isNotEmpty) {
      oneAction = austrian.first.content;
    } else if (finalActions.isNotEmpty) {
      oneAction = finalActions.first.content;
    } else {
      oneAction = '今晚拿出纸笔，把这个决定的最坏结果写下来。';
    }

    return DecisionCard(
      questions: questions.take(3).toList(),
      paths: paths,
      oneAction: oneAction,
    );
  }
}

/// 一场完整会议的持久化聚合根。
class MeetingSession {
  final String id;
  final DateTime createdAt;
  final String question;
  final String userContext;
  final List<Message> messages;
  final DecisionCard? card;
  final MeetingStage finalStage;

  const MeetingSession({
    required this.id,
    required this.createdAt,
    required this.question,
    required this.userContext,
    required this.messages,
    required this.card,
    required this.finalStage,
  });

  MeetingSession copyWith({DecisionCard? card}) {
    return MeetingSession(
      id: id,
      createdAt: createdAt,
      question: question,
      userContext: userContext,
      messages: messages,
      card: card ?? this.card,
      finalStage: finalStage,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'question': question,
    'userContext': userContext,
    'messages': messages.map((m) => m.toJson()).toList(),
    'card': card?.toJson(),
    'finalStage': finalStage.name,
  };

  factory MeetingSession.fromJson(Map<String, dynamic> json) {
    MeetingStage finalStage;
    try {
      finalStage = MeetingStage.values.byName(
        json['finalStage']?.toString() ?? '',
      );
    } catch (_) {
      finalStage = MeetingStage.decisionCard;
    }
    final messages =
        (json['messages'] as List?)
            ?.whereType<Map>()
            .map((m) => Message.fromJson(Map<String, dynamic>.from(m)))
            .toList() ??
        <Message>[];
    return MeetingSession(
      id: json['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      question: json['question']?.toString() ?? '',
      userContext: json['userContext']?.toString() ?? '',
      messages: messages,
      card: json['card'] != null
          ? DecisionCard.fromJson(Map<String, dynamic>.from(json['card']))
          : null,
      finalStage: finalStage,
    );
  }
}
