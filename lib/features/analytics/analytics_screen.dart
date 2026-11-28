import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/services/excel_service.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  String _period = 'This Month';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final members = state.activeGymMembers;
    final dueList = state.dueMembers;
    final partialMembers = members.where((m) => m.isPartiallyPaid).toList();
    final partialCount = partialMembers.length;
    final dueCount = dueList.length;
    final paidCount = members.where((m) => m.status == MemberPaymentStatus.paid).length;
    final collected = state.totalCollectedAmount;
    final outstanding = state.totalOutstandingAmount;
    final goal = state.totalGoalAmount;
    final pct = goal > 0 ? (collected / goal).clamp(0.0, 1.0) : 0.0;
    final sub = state.subscription;
    final now = DateTime.now();

    final bucket15 = dueList.where((m) => m.daysLeftFrom(now).abs() <= 15).length;
    final bucket30 = dueList.where((m) => m.daysLeftFrom(now).abs() > 15 && m.daysLeftFrom(now).abs() <= 30).length;
    final bucket60 = dueList.where((m) => m.daysLeftFrom(now).abs() > 30 && m.daysLeftFrom(now).abs() <= 60).length;
    final bucket60Plus = dueList.where((m) => m.daysLeftFrom(now).abs() > 60).length;
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.all(width < 380 ? 12 : 16),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Revenue & Dues Analytics', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  Text(state.activeGym?.name ?? 'Active Branch', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final p in ['This Month', 'Last Month', 'Q3 2026', 'YTD'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(p, style: const TextStyle(fontSize: 11)),
                          selected: _period == p,
                          onSelected: (_) => setState(() => _period = p),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text('BILLING PULSE • $_period'.toUpperCase(), style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                      Text('HEALTH: OPTIMAL', style: monoStyle(size: 10, color: ObsidianColors.success)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text('${(pct * 100).toStringAsFixed(1)}%', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
                      const Text('Target: 95.0%', style: TextStyle(color: ObsidianColors.textMuted, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      backgroundColor: ObsidianColors.surfaceBase,
                      color: ObsidianColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _InlineStat(
                        'COLLECTED',
                        '₹${collected.toStringAsFixed(0)}',
                        '$paidCount Full${partialCount > 0 ? ' • $partialCount Partial' : ''}',
                      ),
                      _InlineStat(
                        'OUTSTANDING',
                        '₹${outstanding.toStringAsFixed(0)}',
                        '$dueCount Accounts${partialCount > 0 ? ' ($partialCount partial)' : ''}',
                        accent: ObsidianColors.error,
                      ),
                      _InlineStat('TOTAL GROSS', '₹${goal.toStringAsFixed(0)}', '${members.length} Billable'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 420 ? 2 : 1);
              final boxW = (c.maxWidth - (10 * (cols - 1))) / cols;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _MetricBox(
                    width: boxW,
                    label: 'NET REALIZED',
                    value: '₹${collected.toStringAsFixed(0)}',
                    sub: '$paidCount settled${partialCount > 0 ? ' + $partialCount partial' : ''}',
                  ),
                  _MetricBox(
                    width: boxW,
                    label: 'OVERDUE BALANCE',
                    value: '₹${outstanding.toStringAsFixed(0)}',
                    sub: '$dueCount pending${partialCount > 0 ? ' ($partialCount partial)' : ''}',
                    accent: ObsidianColors.error,
                  ),
                  _MetricBox(
                    width: boxW,
                    label: 'AVG REV / MEMBER',
                    value: members.isNotEmpty ? '₹${(goal / members.length).toStringAsFixed(0)}' : '₹0',
                    sub: 'ARPU Metric',
                  ),
                  _MetricBox(
                    width: boxW,
                    label: 'WHATSAPP API QUOTA',
                    value: '${sub?.whatsappQuotaUsed ?? 0} / ${sub?.whatsappQuotaLimit ?? 1000}',
                    sub: state.activeGym?.whatsappProvider == WhatsAppProvider.twilio ? 'Twilio Ready' : 'Meta Cloud Ready',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text('RECEIVABLES AGING MATRIX', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                      Text('$dueCount Open', style: monoStyle(size: 11, color: ObsidianColors.error)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _AgingRow('1 – 15 Days Past Due', '$bucket15 member(s) • Grace window', ObsidianColors.textSecondary),
                  _AgingRow('16 – 30 Days Past Due', '$bucket30 member(s) • WhatsApp API reminder queued', ObsidianColors.warning),
                  _AgingRow('31 – 60 Days Past Due', '$bucket60 member(s) • Follow-up needed', ObsidianColors.error),
                  _AgingRow('60+ Days (Critical)', '$bucket60Plus member(s) • Critical overdue', ObsidianColors.error),
                ],
              ),
            ),
          ),
          if (partialMembers.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text('PARTIAL PAYMENTS BREAKDOWN', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                        Text('$partialCount Partial', style: monoStyle(size: 11, color: ObsidianColors.warning)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final m in partialMembers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(m.fullName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                Text(
                                  'Paid ₹${m.paidInCurrentCycle.toStringAsFixed(0)} • ₹${m.totalDue.toStringAsFixed(0)} left',
                                  style: monoStyle(size: 11, color: ObsidianColors.warning),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: m.cycleTotal > 0 ? (m.paidInCurrentCycle / m.cycleTotal).clamp(0.0, 1.0) : 0,
                                minHeight: 5,
                                backgroundColor: ObsidianColors.surfaceBase,
                                color: ObsidianColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ObsidianColors.primary,
                  foregroundColor: ObsidianColors.surface,
                ),
                onPressed: () async {
                  final ids = dueList.map((m) => m.id).toSet();
                  final sent = await ref.read(gymFlowProvider.notifier).sendWhatsAppWarnings(ids);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Queued WhatsApp reminders for $sent overdue member(s)')),
                  );
                },
                icon: const Icon(Icons.notifications_active_outlined, size: 17),
                label: Text('Batch Send Payment Reminders ($dueCount)'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final bytes = ExcelMemberService.exportMembersXlsx(members);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Exported .xlsx ledger (${bytes?.length ?? 0} bytes)')),
                  );
                },
                icon: const Icon(Icons.download, size: 17),
                label: const Text('Export .XLSX Ledger'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color? accent;

  const _InlineStat(this.label, this.value, this.sub, {this.accent});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: monoStyle(size: 9, color: ObsidianColors.textMuted)),
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accent ?? ObsidianColors.textPrimary)),
        Text(sub, style: const TextStyle(fontSize: 11, color: ObsidianColors.textMuted)),
      ],
    );
  }
}

class _MetricBox extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final String sub;
  final Color? accent;

  const _MetricBox({required this.width, required this.label, required this.value, required this.sub, this.accent});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
              const SizedBox(height: 6),
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: accent ?? ObsidianColors.textPrimary)),
              const SizedBox(height: 4),
              Text(sub, style: const TextStyle(fontSize: 12, color: ObsidianColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgingRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accent;

  const _AgingRow(this.title, this.subtitle, this.accent);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceBase,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ObsidianColors.surfaceBorder),
      ),
      child: Row(
        children: [
          Container(width: 4, height: 28, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(subtitle, style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
