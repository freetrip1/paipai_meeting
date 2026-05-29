import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/meeting.dart';

/// 会议历史仓储：SharedPreferences 存 JSON 数组。
/// 接口稳定，后续可平滑替换为 sqflite/isar。
class MeetingRepository {
  static const _kSessions = 'meeting_sessions';
  static const _cap = 100;

  Future<List<MeetingSession>> listSessions() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kSessions);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      final sessions = list
          .whereType<Map>()
          .map((m) => MeetingSession.fromJson(Map<String, dynamic>.from(m)))
          .toList();
      sessions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return sessions;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSession(MeetingSession session) async {
    final sessions = await listSessions();
    final idx = sessions.indexWhere((e) => e.id == session.id);
    if (idx >= 0) {
      sessions[idx] = session;
    } else {
      sessions.insert(0, session);
    }
    await _persist(sessions);
  }

  Future<void> deleteSession(String id) async {
    final sessions = await listSessions();
    sessions.removeWhere((e) => e.id == id);
    await _persist(sessions);
  }

  Future<void> clearAll() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kSessions);
  }

  Future<void> _persist(List<MeetingSession> sessions) async {
    sessions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final capped = sessions.take(_cap).toList();
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _kSessions,
      jsonEncode(capped.map((e) => e.toJson()).toList()),
    );
  }
}
