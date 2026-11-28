import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';
import 'update_payment_sheet.dart';

class PaymentHistoryScreen extends ConsumerStatefulWidget {
  final String memberId;

  const PaymentHistoryScreen({super.key, required this.memberId});

  @override
  ConsumerState<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends ConsumerState<PaymentHistoryScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final member = state.members.where((m) => m.id == widget.memberId).firstOrNull;
    if (member == null) {
      return const Scaffold(body: Center(child: Text('Member not found')));
    }

    final payments = state.payments.where((p) => p.memberId == member.id).toList();
    final totalPaidLifetime = payments.fold(0.0, (s, p) => s + p.amountPaid);
    final daysLeft = member.daysLeftFrom(DateTime.now());
    final isDue = member.status == MemberPaymentStatus.due || daysLeft < 0;
    final daysOverdue = daysLeft < 0 ? daysLeft.abs() : 0;

    final filtered = payments.where((p) {
      if (_filter == 'completed') return p.remainingDue <= 0.01;
      if (_filter == 'pending') return p.remainingDue > 0.01;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: ObsidianColors.surface,
        title: const Text('Payment History'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: ObsidianColors.surfaceContainerHigh,
                        child: Text(member.initials, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(member.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            Text(
                              '${member.planName} (₹${member.monthlyFee.toStringAsFixed(0)}/mo)',
                              style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, c) {
                      final colWidth = c.maxWidth < 360 ? c.maxWidth : (c.maxWidth - 16) / 3;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MiniKpi(
                            width: colWidth,
                            label: 'PAID THIS CYCLE',
                            value: '₹${member.paidInCurrentCycle.toStringAsFixed(0)}',
                            sub: 'of ₹${member.cycleTotal.toStringAsFixed(0)} • Total ₹${totalPaidLifetime.toStringAsFixed(0)}',
                            accent: member.paidInCurrentCycle > 0 ? ObsidianColors.success : null,
                          ),
                          _MiniKpi(
                            width: colWidth,
                            label: 'REMAINING DUE',
                            value: isDue ? '₹${member.totalDue.toStringAsFixed(2)}' : '₹0.00',
                            sub: member.isPartiallyPaid
                                ? 'Partial open'
                                : (isDue ? (daysOverdue == 0 ? 'Due today' : '${daysOverdue}d overdue') : 'All clear'),
                            accent: isDue
                                ? (member.isPartiallyPaid ? ObsidianColors.warning : ObsidianColors.error)
                                : ObsidianColors.success,
                          ),
                          _MiniKpi(
                            width: colWidth,
                            label: 'LATE PENALTY',
                            value: '₹${member.latePenalty.toStringAsFixed(0)}',
                            sub: '${payments.length} tx record(s)',
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (isDue) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ObsidianColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (member.isPartiallyPaid ? ObsidianColors.warning : ObsidianColors.error)
                      .withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        member.isPartiallyPaid ? 'Partially Paid Cycle' : 'Pending Overdue Cycle',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      Text(
                        member.isPartiallyPaid
                            ? 'PARTIAL • ₹${member.paidInCurrentCycle.toStringAsFixed(0)} PAID'
                            : 'UNPAID • ${daysOverdue}D LATE',
                        style: monoStyle(
                          size: 10,
                          color: member.isPartiallyPaid ? ObsidianColors.warning : ObsidianColors.error,
                        ),
                      ),
                    ],
                  ),
                  if (member.isPartiallyPaid && member.cycleTotal > 0) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (member.paidInCurrentCycle / member.cycleTotal).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: ObsidianColors.surfaceBase,
                        color: ObsidianColors.warning,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('SCHEDULED DUE DATE', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                          Text(DateFormat('MMM dd, yyyy').format(member.subscriptionEndAt), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('REMAINING BALANCE', style: monoStyle(size: 9, color: ObsidianColors.textMuted)),
                          Text(
                            '₹${member.totalDue.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: member.isPartiallyPaid ? ObsidianColors.warning : ObsidianColors.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ObsidianColors.primary,
                      foregroundColor: ObsidianColors.surface,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: ObsidianColors.surfaceContainerLow,
                      builder: (_) => UpdatePaymentSheet(member: member),
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(
                      member.isPartiallyPaid ? 'RECORD REMAINING PAYMENT' : 'MARK AS CLEARED',
                      style: monoStyle(size: 12, color: ObsidianColors.surface, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              const Text('Ledger & History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'completed', label: Text('Completed')),
                  ButtonSegment(value: 'pending', label: Text('Partial')),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('No payment records match this filter.', style: TextStyle(color: ObsidianColors.textMuted)),
              ),
            )
          else
            for (final p in filtered)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(DateFormat('MMM dd, yyyy').format(p.paidAt), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          Text('₹${p.amountPaid.toStringAsFixed(2)}', style: monoStyle(size: 15, weight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${p.cycleLabel} • ${p.method}', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (p.remainingDue > 0.01 ? ObsidianColors.warning : ObsidianColors.success)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              p.remainingDue > 0.01
                                  ? 'PARTIAL • ₹${p.remainingDue.toStringAsFixed(0)} LEFT'
                                  : 'SETTLED',
                              style: monoStyle(
                                size: 9,
                                color: p.remainingDue > 0.01 ? ObsidianColors.warning : ObsidianColors.success,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfaceBase,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ObsidianColors.surfaceBorder),
                        ),
                        child: Text(
                          'Plan ₹${p.baseAmount.toStringAsFixed(0)}${p.lateFee > 0 ? ' + Late ₹${p.lateFee.toStringAsFixed(0)}' : ''}${p.waiverAmount > 0 ? ' - Waiver ₹${p.waiverAmount.toStringAsFixed(0)}' : ''} • Paid Now ₹${p.amountPaid.toStringAsFixed(2)} • Remaining ₹${p.remainingDue.toStringAsFixed(2)} • ${p.note}',
                          style: const TextStyle(fontSize: 12, color: ObsidianColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final String sub;
  final Color? accent;

  const _MiniKpi({required this.width, required this.label, required this.value, required this.sub, this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceBase,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent?.withValues(alpha: 0.45) ?? ObsidianColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: monoStyle(size: 9, color: ObsidianColors.textMuted)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: accent ?? ObsidianColors.textPrimary)),
          Text(sub, style: const TextStyle(fontSize: 11, color: ObsidianColors.textMuted)),
        ],
      ),
    );
  }
}
