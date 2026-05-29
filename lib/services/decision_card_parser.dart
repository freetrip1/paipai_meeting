import 'dart:convert';
import '../models/meeting.dart';

/// 防御式解析决策卡片：从模型原始输出里抽 JSON。
/// 真正无可用内容时返回 null，由调用方走重试或 DecisionCard.fallback 兜底。
class DecisionCardParser {
  const DecisionCardParser._();

  static DecisionCard? tryParse(String raw) {
    final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw);
    if (match == null) return null;
    try {
      final decoded = jsonDecode(match.group(0)!);
      if (decoded is! Map) return null;
      final data = Map<String, dynamic>.from(decoded);
      final card = DecisionCard.fromJson(data);
      // 至少要有一条可带走的东西，否则视为无效。
      if (card.questions.isEmpty && card.paths.isEmpty && card.oneAction.isEmpty) {
        return null;
      }
      return card;
    } catch (_) {
      return null;
    }
  }
}
