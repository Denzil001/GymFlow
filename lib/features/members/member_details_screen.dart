import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';
import '../payments/update_payment_sheet.dart';

class MemberDetailsScreen extends ConsumerWidget {
  final String memberId;

  const MemberDetailsScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);

    final member = state.members.where((m) => m.id == memberId).firstOrNull;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Member Not Found')),
        body: Center(
          child: FilledButton(onPressed: () => context.go('/members'), child: const Text('Back to Members')),
        ),
      );
    }

    final payments = state.payments.where((p) => p.memberId == member.id).toList();
    final lifetimePaid = payments.fold(0.0, (s, p) => s + p.amountPaid);
    final daysLeft = member.daysLeftFrom(DateTime.now());
    final isDue = member.status == MemberPaymentStatus.due || daysLeft < 0;
    final resolvedPlan = GymPlan.resolveForMember(state.activeGym, member);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ObsidianColors.surfaceContainer,
                        border: Border.all(color: ObsidianColors.surfaceBorder),
                      ),
                      alignment: Alignment.center,
                      child: Text(member.initials, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: isDue ? ObsidianColors.error : ObsidianColors.success,
                        child: Icon(
                          isDue ? Icons.priority_high : Icons.check,
                          size: 13,
                          color: ObsidianColors.surface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(member.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (member.isPartiallyPaid
                            ? ObsidianColors.warning
                            : (isDue ? ObsidianColors.error : ObsidianColors.success))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: (member.isPartiallyPaid
                              ? ObsidianColors.warning
                              : (isDue ? ObsidianColors.error : ObsidianColors.success))
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    member.isPartiallyPaid
                        ? 'PARTIAL PAYMENT • ₹${member.totalDue.toStringAsFixed(0)} DUE'
                        : (isDue
                            ? 'PENDING PAYMENT (${daysLeft == 0 ? 'DUE TODAY' : '${daysLeft.abs()}D OVERDUE'})'
                            : 'ACTIVE (${daysLeft}D LEFT)'),
                    style: monoStyle(
                      size: 10,
                      color: member.isPartiallyPaid
                          ? ObsidianColors.warning
                          : (isDue ? ObsidianColors.error : ObsidianColors.success),
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ObsidianColors.primary,
                        foregroundColor: ObsidianColors.surface,
                      ),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: ObsidianColors.surfaceContainerLow,
                        builder: (_) => UpdatePaymentSheet(member: member),
                      ),
                      icon: const Icon(Icons.check_circle, size: 17),
                      label: Text(isDue ? 'Mark as Paid' : 'Record Payment', style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ObsidianColors.error,
                        side: const BorderSide(color: ObsidianColors.surfaceBorder),
                      ),
                      onPressed: () => _confirmDelete(context, notifier, member),
                      icon: const Icon(Icons.person_remove_outlined, size: 17),
                      label: const Text('Remove'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceBase,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: Column(
                    children: [
                      Text('₹${member.monthlyFee.toStringAsFixed(0)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      Text('MONTHLY PLAN', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfaceContainer,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ObsidianColors.surfaceBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            key: const Key('member-details-plan-dropdown'),
                            value: resolvedPlan.selected.id,
                            isExpanded: true,
                            isDense: true,
                            dropdownColor: ObsidianColors.surfaceContainer,
                            style: const TextStyle(fontSize: 13, color: ObsidianColors.textPrimary),
                            items: [
                              for (final p in resolvedPlan.options)
                                DropdownMenuItem(
                                  value: p.id,
                                  child: Text(
                                    '${p.name} • ₹${p.monthlyFee.toStringAsFixed(0)}/mo',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (selectedId) {
                              if (selectedId == null) return;
                              final picked = resolvedPlan.options
                                  .where((p) => p.id == selectedId)
                                  .firstOrNull;
                              if (picked == null) return;
                              notifier.changeMemberPlan(
                                memberId: member.id,
                                planName: picked.name,
                                monthlyFee: picked.monthlyFee,
                              );
                            },
                          ),
                        ),
                      ),
                      if (isDue || member.paidInCurrentCycle > 0) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  Text('PAID (CYCLE)', style: monoStyle(size: 9, color: ObsidianColors.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '₹${member.paidInCurrentCycle.toStringAsFixed(0)}',
                                    style: monoStyle(size: 13, color: ObsidianColors.success, weight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            Container(width: 1, height: 26, color: ObsidianColors.surfaceBorder),
                            Expanded(
                              child: Column(
                                children: [
                                  Text('REMAINING DUE', style: monoStyle(size: 9, color: ObsidianColors.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '₹${member.totalDue.toStringAsFixed(0)}',
                                    style: monoStyle(
                                      size: 13,
                                      color: member.totalDue > 0
                                          ? (member.isPartiallyPaid ? ObsidianColors.warning : ObsidianColors.error)
                                          : ObsidianColors.success,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (member.isPartiallyPaid && member.cycleTotal > 0) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (member.paidInCurrentCycle / member.cycleTotal).clamp(0.0, 1.0),
                              minHeight: 5,
                              backgroundColor: ObsidianColors.surfaceContainer,
                              color: ObsidianColors.warning,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.chat_bubble_outline, size: 18, color: ObsidianColors.textSecondary),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('WhatsApp Reminder', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                              Text(member.phone, style: monoStyle(size: 11, color: ObsidianColors.textMuted), overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: ObsidianColors.surfaceBorder),
                      ),
                      child: Text(
                        member.whatsappOptIn ? 'TEMPLATE READY' : 'OPTED OUT',
                        style: monoStyle(size: 9, color: ObsidianColors.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceBase,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: Text(
                    '"Hi ${member.fullName}, your GymFlow membership balance (${isDue ? '₹${member.totalDue.toStringAsFixed(0)} remaining' : '₹${member.monthlyFee.toStringAsFixed(0)}'}) is ${isDue ? 'pending' : 'active'}. Please pay at desk or via UPI to continue uninterrupted access."',
                    style: const TextStyle(color: ObsidianColors.textSecondary, fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF14532D),
                    foregroundColor: ObsidianColors.success,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    final sent = await notifier.sendWhatsAppWarnings({member.id});
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          sent > 0
                              ? 'WhatsApp warning queued via API for ${member.fullName}'
                              : 'Member opted out or maintenance plan inactive',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text('Send WhatsApp Reminder', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Membership Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                _ProfileRow(Icons.phone_outlined, 'Phone Number', member.phone),
                _ProfileRow(Icons.calendar_today_outlined, 'Date of Joining', DateFormat('MMMM dd, yyyy').format(member.joinedAt)),
                _ProfileRow(
                  Icons.event_available_outlined,
                  'Last Paid',
                  member.lastPaidAt != null ? DateFormat('MMMM dd, yyyy').format(member.lastPaidAt!) : '—',
                ),
                _ProfileRow(
                  Icons.event_note_outlined,
                  'Next Payment',
                  DateFormat('MMMM dd, yyyy').format(member.subscriptionEndAt),
                  valueColor: isDue ? ObsidianColors.error : ObsidianColors.textPrimary,
                ),
                _ProfileRow(
                  Icons.payments_outlined,
                  'Paid This Cycle',
                  '₹${member.paidInCurrentCycle.toStringAsFixed(0)} of ₹${member.cycleTotal.toStringAsFixed(0)} (All-time: ₹${lifetimePaid.toStringAsFixed(0)})',
                  valueColor: member.paidInCurrentCycle > 0 ? ObsidianColors.success : ObsidianColors.textMuted,
                ),
                _ProfileRow(
                  Icons.pending_actions_outlined,
                  'Remaining Due',
                  '₹${member.totalDue.toStringAsFixed(2)}',
                  valueColor: member.totalDue > 0
                      ? (member.isPartiallyPaid ? ObsidianColors.warning : ObsidianColors.error)
                      : ObsidianColors.success,
                ),
                _ProfileRow(
                  Icons.info_outline,
                  'Current Status',
                  member.isPartiallyPaid
                      ? 'Partially paid (₹${member.totalDue.toStringAsFixed(0)} remaining)'
                      : (isDue
                          ? 'Pending (${daysLeft == 0 ? 'Due today' : '${daysLeft.abs()} days overdue'})'
                          : 'Active (${daysLeft}d left)'),
                  valueColor: member.isPartiallyPaid
                      ? ObsidianColors.warning
                      : (isDue ? ObsidianColors.error : ObsidianColors.success),
                ),
                _ProfileRow(Icons.fitness_center, 'Membership Plan', member.planName),
                _ProfileRow(Icons.person_outline, 'Assigned Coach', state.trainer?.fullName ?? 'Alex Mercer'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Recent Transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    Text('${payments.length} RECORDS', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 10),
                if (payments.isEmpty)
                  const Text('No recorded payments yet.', style: TextStyle(color: ObsidianColors.textMuted, fontSize: 13))
                else
                  for (final p in payments.take(3))
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfaceBase,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: ObsidianColors.surfaceBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_box_outlined, size: 18, color: ObsidianColors.textMuted),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(DateFormat('MMM dd, yyyy').format(p.paidAt), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                Text(
                                  '${p.method} • ${p.remainingDue > 0.01 ? '₹${p.remainingDue.toStringAsFixed(0)} left' : 'Settled'} • ${p.note}',
                                  style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('₹${p.amountPaid.toStringAsFixed(2)}', style: monoStyle(size: 13, weight: FontWeight.w600)),
                              Text(
                                p.remainingDue > 0.01 ? 'PARTIAL' : 'PAID',
                                style: monoStyle(
                                  size: 9,
                                  color: p.remainingDue > 0.01 ? ObsidianColors.warning : ObsidianColors.success,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ObsidianColors.primary,
                    side: const BorderSide(color: ObsidianColors.surfaceBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => context.push('/member/${member.id}/payments'),
                  child: Text('VIEW PAYMENT HISTORY  →', style: monoStyle(size: 11)),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ObsidianColors.primary,
                    side: const BorderSide(color: ObsidianColors.surfaceBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => context.push('/member/${member.id}/status'),
                  child: Text('VIEW STATUS AUDIT HISTORY  →', style: monoStyle(size: 11)),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: ObsidianColors.surface,
        title: Text(member.fullName),
        actions: [
          IconButton(
            tooltip: 'Edit Profile',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _showEditDialog(context, ref, member),
          ),
          IconButton(
            tooltip: 'Quick Toggle Paid/Due',
            icon: Icon(isDue ? Icons.check_circle_outline : Icons.event_busy),
            onPressed: () => notifier.batchUpdateStatus(
              {member.id},
              isDue ? MemberPaymentStatus.paid : MemberPaymentStatus.due,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(width < 380 ? 12 : 16),
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: leftColumn),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: rightColumn),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  leftColumn,
                  const SizedBox(height: 14),
                  rightColumn,
                ],
              ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, GymFlowNotifier notifier, GymMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ObsidianColors.surfaceContainer,
        title: const Text('Delete Member?'),
        content: Text('Remove ${member.fullName} (${member.memberCode}) from this gym?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ObsidianColors.error, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      notifier.deleteMember(member.id);
      context.go('/members');
    }
  }

  void _showEditDialog(BuildContext context, WidgetRef ref, GymMember member) {
    showDialog<void>(
      context: context,
      builder: (_) => _EditMemberProfileDialog(
        member: member,
        onSave: (updated) => ref.read(gymFlowProvider.notifier).updateMember(updated),
      ),
    );
  }
}

class _EditMemberProfileDialog extends StatefulWidget {
  final GymMember member;
  final Future<void> Function(GymMember updated) onSave;

  const _EditMemberProfileDialog({
    required this.member,
    required this.onSave,
  });

  @override
  State<_EditMemberProfileDialog> createState() => _EditMemberProfileDialogState();
}

class _EditMemberProfileDialogState extends State<_EditMemberProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _planCtrl;
  late final TextEditingController _feeCtrl;
  late final TextEditingController _dueDateCtrl;
  late MemberPaymentStatus _status;
  late bool _optIn;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.member.fullName);
    _phoneCtrl = TextEditingController(text: widget.member.phone);
    _planCtrl = TextEditingController(text: widget.member.planName);
    _feeCtrl = TextEditingController(text: widget.member.monthlyFee.toStringAsFixed(0));
    _dueDateCtrl = TextEditingController(
      text: widget.member.subscriptionEndAt.toIso8601String().split('T').first,
    );
    _status = widget.member.status;
    _optIn = widget.member.whatsappOptIn;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _planCtrl.dispose();
    _feeCtrl.dispose();
    _dueDateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: ObsidianColors.surfaceContainer,
      title: const Text('Edit Member Profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: const InputDecoration(
                labelText: 'Phone (max 10 digits)',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(controller: _planCtrl, decoration: const InputDecoration(labelText: 'Plan Name')),
            const SizedBox(height: 10),
            TextField(
              controller: _feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Monthly Fee (₹)'),
            ),
            const SizedBox(height: 12),
            Text('PAYMENT STATUS', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 6),
            SegmentedButton<MemberPaymentStatus>(
              segments: const [
                ButtonSegment(value: MemberPaymentStatus.paid, label: Text('Paid')),
                ButtonSegment(value: MemberPaymentStatus.due, label: Text('Due')),
              ],
              selected: {
                _status == MemberPaymentStatus.due
                    ? MemberPaymentStatus.due
                    : MemberPaymentStatus.paid,
              },
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dueDateCtrl,
              decoration: InputDecoration(
                labelText: 'Next Due / Expiry Date (YYYY-MM-DD)',
                suffixIcon: IconButton(
                  tooltip: 'Pick due date',
                  icon: const Icon(Icons.calendar_today_outlined, size: 17),
                  onPressed: () async {
                    final initial = DateTime.tryParse(_dueDateCtrl.text.trim()) ??
                        widget.member.subscriptionEndAt;
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: initial,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                    );
                    if (picked != null && mounted) {
                      _dueDateCtrl.text = picked.toIso8601String().split('T').first;
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _optIn,
              title: const Text('WhatsApp Reminders Opt-In'),
              onChanged: (v) => setState(() => _optIn = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final parsedEnd = DateTime.tryParse(_dueDateCtrl.text.trim()) ??
                widget.member.subscriptionEndAt;
            await widget.onSave(
              widget.member.copyWith(
                fullName: _nameCtrl.text.trim(),
                phone: _phoneCtrl.text.trim(),
                planName: _planCtrl.text.trim(),
                monthlyFee: double.tryParse(_feeCtrl.text) ?? widget.member.monthlyFee,
                status: _status,
                subscriptionEndAt: parsedEnd,
                whatsappOptIn: _optIn,
              ),
            );
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _ProfileRow(this.icon, this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceBase,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ObsidianColors.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: ObsidianColors.textMuted),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 12))),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(color: valueColor ?? ObsidianColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
