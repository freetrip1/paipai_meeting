import 'package:flutter/material.dart';

/// 角色视觉：accent 主色（头像底/名字）+ onAccent（其上文字）。
/// 暗色下用提亮变体保证对比度。
class RoleVisual {
  final Color accent;
  final Color onAccent;
  const RoleVisual(this.accent, this.onAccent);
}

const Map<String, RoleVisual> _light = {
  'austrian': RoleVisual(Color(0xFF3949AB), Colors.white),
  'adler': RoleVisual(Color(0xFFE64A19), Colors.white),
  'zhuangzi': RoleVisual(Color(0xFF00695C), Colors.white),
};

const Map<String, RoleVisual> _dark = {
  'austrian': RoleVisual(Color(0xFF8C9EFF), Colors.black),
  'adler': RoleVisual(Color(0xFFFF8A65), Colors.black),
  'zhuangzi': RoleVisual(Color(0xFF4DB6AC), Colors.black),
};

const RoleVisual _fallbackLight = RoleVisual(Color(0xFF757575), Colors.white);
const RoleVisual _fallbackDark = RoleVisual(Color(0xFFBDBDBD), Colors.black);

RoleVisual roleVisual(BuildContext context, String id) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final map = dark ? _dark : _light;
  return map[id] ?? (dark ? _fallbackDark : _fallbackLight);
}

/// 无 context 时的纯主色（取亮色变体），用于列表等简单场景。
Color colorForRole(String id) => _light[id]?.accent ?? _fallbackLight.accent;
