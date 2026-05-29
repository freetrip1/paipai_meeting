import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meeting.dart';
import '../prompts/roles.dart';
import '../services/meeting_repository.dart';
import '../utils/role_visual.dart';

String _fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<MeetingSession>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = context.read<MeetingRepository>().listSessions();
  }

  Future<void> _delete(MeetingSession s) async {
    await context.read<MeetingRepository>().deleteSession(s.id);
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('历史会议')),
      body: FutureBuilder<List<MeetingSession>>(
        future: _future,
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final sessions = snap.data ?? [];
          if (sessions.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history, size: 48, color: cs.outline),
                  const SizedBox(height: 12),
                  Text('还没有会议记录', style: TextStyle(color: cs.outline)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: sessions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final s = sessions[i];
              final done = s.card?.actionDone ?? false;
              return Dismissible(
                key: ValueKey(s.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.delete, color: cs.onErrorContainer),
                ),
                onDismissed: (_) => _delete(s),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    title: Text(
                      s.question,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(_fmtDate(s.createdAt)),
                    ),
                    trailing: done
                        ? Icon(Icons.check_circle, color: cs.primary, size: 20)
                        : const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SessionDetailScreen(session: s),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class SessionDetailScreen extends StatelessWidget {
  final MeetingSession session;
  const SessionDetailScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visible = session.messages.where((m) => !m.degraded).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('会议回顾'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            session.question,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (session.userContext.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                session.userContext,
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: Text(
              _fmtDate(session.createdAt),
              style: TextStyle(color: cs.outline, fontSize: 12),
            ),
          ),
          const Divider(),
          ...visible.map((m) => _SessionMessage(message: m)),
          if (session.card != null) ...[
            const SizedBox(height: 8),
            _ReadonlyCard(card: session.card!),
          ],
        ],
      ),
    );
  }
}

class _SessionMessage extends StatelessWidget {
  final Message message;
  const _SessionMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (message.roleId == 'user') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 40),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(message.content),
        ),
      );
    }
    final role = roleById(message.roleId);
    final color = colorForRole(message.roleId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            role.name,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(message.content, style: const TextStyle(height: 1.5)),
        ],
      ),
    );
  }
}

class _ReadonlyCard extends StatelessWidget {
  final DecisionCard card;
  const _ReadonlyCard({required this.card});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('决策卡片', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          for (final q in card.questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('· $q'),
            ),
          const SizedBox(height: 8),
          for (final p in card.paths)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('· ${p.label} — ${p.condition}'),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                card.actionDone
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                size: 18,
                color: card.actionDone ? cs.primary : cs.outline,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  card.oneAction,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
