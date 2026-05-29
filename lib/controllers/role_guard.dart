import '../models/meeting.dart';

/// 一条内容合规违规，instruction 是给模型的重写指令。
class GuardViolation {
  final String instruction;
  const GuardViolation(this.instruction);
}

/// 纯领域规则：根据 Role 携带的 signalRule / bannedWords 校验一段发言。
/// 无 Flutter 依赖，可单元测试。
class RoleGuard {
  const RoleGuard();

  List<GuardViolation> validate({
    required Role role,
    required MessageKind kind,
    required String content,
  }) {
    final violations = <GuardViolation>[];

    // 鸡汤禁词：仅在「作为自己的主张」时才算违规，引用来反驳允许。
    for (final w in role.bannedWords) {
      if (_usesAsOwnClaim(content, w)) {
        violations.add(
          GuardViolation(
            '你把「$w」当成了自己的结论，这是鸡汤。可以引用它来反驳，但不要作为你的主张。重写。',
          ),
        );
        break;
      }
    }

    final rule = role.signalRule;
    if (rule != null) {
      switch (rule.type) {
        case SignalType.needsNumber:
          if (!_hasNumber(content)) {
            violations.add(
              const GuardViolation('没有具体数字。必须包含一个数字（金额/年限/月数/比例/倍数）。'),
            );
          }
          break;
        case SignalType.needsQuestion:
          if (!content.contains('？') && !content.contains('?')) {
            violations.add(
              const GuardViolation('没有反问句。必须至少包含一个问号「？」。'),
            );
          }
          break;
        case SignalType.statementOpener:
          if (kind == MessageKind.statement &&
              !rule.openers.any((o) => content.contains(o))) {
            violations.add(
              GuardViolation(
                '陈述阶段必须以这类拒绝词开头：${rule.openers.take(4).join("、")}。',
              ),
            );
          }
          break;
      }
    }
    return violations;
  }

  static final _numberRe = RegExp(r'[0-9０-９一二三四五六七八九十百千万亿两半]');
  bool _hasNumber(String s) => _numberRe.hasMatch(s);

  /// 词前若紧跟否定/引用标记（别/不/非/所谓/引号），视为引用反驳而非自身主张。
  static const _negators = ['别', '不', '非', '所谓', '“', '”', '"', '「', '」', '『', '』'];
  bool _usesAsOwnClaim(String content, String word) {
    int from = 0;
    while (true) {
      final i = content.indexOf(word, from);
      if (i < 0) return false;
      final start = (i - 3) < 0 ? 0 : i - 3;
      final before = content.substring(start, i);
      if (!_negators.any(before.contains)) return true;
      from = i + word.length;
    }
  }
}
