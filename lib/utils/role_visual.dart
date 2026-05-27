import 'package:flutter/material.dart';

Color colorForRole(String id) {
  switch (id) {
    case 'austrian':
      return const Color(0xFF3949AB);
    case 'adler':
      return const Color(0xFFE64A19);
    case 'zhuangzi':
      return const Color(0xFF00695C);
    default:
      return Colors.grey;
  }
}
