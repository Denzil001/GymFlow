import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';

class StatusHistoryScreen extends ConsumerStatefulWidget {
  final String memberId;

  const StatusHistoryScreen({super.key, required this.memberId});

  @override
  ConsumerState<StatusHistoryScreen> createState() => _StatusHistoryScreenState();
}

class _StatusHistoryScreenState extends ConsumerState<StatusHistoryScreen> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final member = state.members.where((m) => m.id == widget.memberId).firstOrNull;
    if (member == null) {
      return const Scaffold(body: Center(child: Text('Member not found')));
    }

    final events = state.statusEvents.where((e) => e.memberId == member.id).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: ObsidianColors.surface,
        title: const Text('Status & WhatsApp History'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${member.fullName} • ${member.phone}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Add Internal Trainer Audit Note',
                      hintText: 'e.g. Member requested 3-day grace window',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ObsidianColors.primary,
                        foregroundColor: ObsidianColors.surface,
                      ),
                      onPressed: () {
                        if (_noteCtrl.text.trim().isNotEmpty) {
                          notifier.addStatusNote(member.id, _noteCtrl.text);
                          _noteCtrl.clear();
                        }
                      },
                      icon: const Icon(Icons.note_add_outlined, size: 16),
                      label: const Text('Append Note'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text('AUDIT TIMELINE & WHATSAPP DELIVERY (${events.length})', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
          const SizedBox(height: 10),
          if (events.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('No status events recorded yet.', style: TextStyle(color: ObsidianColors.textMuted)),
              ),
            )
          else
            for (final e in events)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    e.deliveryStatus != null ? Icons.mark_chat_read_outlined : Icons.history,
                    color: e.deliveryStatus != null ? ObsidianColors.success : ObsidianColors.textSecondary,
                  ),
                  title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(e.subtitle),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (e.deliveryStatus != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: ObsidianColors.success.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            e.deliveryStatus!.name.toUpperCase(),
                            style: monoStyle(size: 9, color: ObsidianColors.success),
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(DateFormat('dd MMM, HH:mm').format(e.timestamp), style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
