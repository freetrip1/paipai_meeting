/// 会议各阶段的 user 文案拼装，从 controller 抽出，集中维护。
class MeetingPrompts {
  const MeetingPrompts._();

  static String statement({
    required String question,
    required String userContext,
  }) {
    final ctxLine = userContext.isNotEmpty ? '\n\n我的背景：$userContext' : '';
    return '我现在面临一个决定，想听听你的看法。\n\n问题：$question$ctxLine\n\n'
        '请基于你的视角直接说，严格遵守你的语言风格、字数限制和强制信号词规则。直接说话，不要任何元描述。';
  }

  static String challenge({
    required String question,
    required String targetName,
    required String targetStatement,
  }) {
    return '原问题：$question\n\n$targetName刚才说了这段话：\n「$targetStatement」\n\n'
        '你最不同意的是哪一点？挑出来反驳一句，不超过 50 字。直接说话。';
  }

  static String challengeReply({
    required String question,
    required String challengerName,
    required String challengeText,
  }) {
    return '原问题：$question\n\n$challengerName刚才反驳你说：\n「$challengeText」\n\n'
        '回他一句，不超过 50 字。不要让步，也不要重复你之前说过的话。';
  }

  static String replyToUser({
    required String question,
    required String transcript,
    required String userInput,
  }) {
    return '原问题：$question\n\n之前的会议记录：\n$transcript\n\n'
        '用户刚才补充说：「$userInput」\n\n'
        '如果这跟你的关注点有关，回一句（不超过 50 字）；如果跟你的视角无关，只回复一个字符串：（不发言）';
  }

  static String finalAction({
    required String question,
    required String transcript,
  }) {
    return '原问题：$question\n\n会议记录：\n$transcript\n\n'
        '基于你的视角，给一个具体可执行的下一步动作。要求：动词开头，今晚或本周可做，可被外人验证。'
        '不超过 60 字。直接说动作，不要解释。';
  }

  static String decisionCard({
    required String question,
    required String transcript,
  }) {
    return '原问题：$question\n\n会议记录：\n$transcript\n\n请基于以上记录，生成决策卡片，严格按要求的 JSON 格式输出。';
  }

  /// 解析失败后的自我修正重试：把上一轮原始输出回灌让模型只吐合法 JSON。
  static String decisionCardRetry({
    required String question,
    required String transcript,
    required String rawPrevious,
  }) {
    return '原问题：$question\n\n会议记录：\n$transcript\n\n'
        '你上一次的输出无法被解析为合法 JSON：\n$rawPrevious\n\n'
        '请只输出一个合法 JSON 对象，不要任何 markdown 围栏、不要解释文字，'
        '严格包含 questions(字符串数组)、paths(含 label 与 condition 的对象数组)、oneAction(字符串)。';
  }
}
