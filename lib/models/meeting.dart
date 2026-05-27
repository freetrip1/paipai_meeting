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

class Role {
  final String id;
  final String name;
  final String shortLabel;
  final String systemPrompt;

  const Role({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.systemPrompt,
  });
}

class Message {
  final String roleId;
  final String content;
  final MessageKind kind;
  final String? targetRoleId;

  const Message({
    required this.roleId,
    required this.content,
    required this.kind,
    this.targetRoleId,
  });
}

class DecisionCard {
  final List<String> questions;
  final List<PathOption> paths;
  final String oneAction;

  const DecisionCard({
    required this.questions,
    required this.paths,
    required this.oneAction,
  });
}

class PathOption {
  final String label;
  final String condition;

  const PathOption({required this.label, required this.condition});
}
