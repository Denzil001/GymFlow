import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/services/excel_service.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';
import '../../core/utils/billing_cycle_helper.dart';

class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final now = DateTime.now();

    final members = state.filteredSortedMembers;
    final dueList = state.dueMembers;
    final dueCount = dueList.length;
    final allCount = state.activeGymMembers.length;
    final expiringCount = state.activeGymMembers
        .where((m) => m.status == MemberPaymentStatus.paid && m.daysLeftFrom(now) <= 7 && m.daysLeftFrom(now) >= 0)
        .length;

    final goal = state.totalGoalAmount;
    final collected = state.totalCollectedAmount;
    final outstanding = state.totalOutstandingAmount;
    final pct = goal > 0 ? (collected / goal).clamp(0.0, 1.0) : 0.0;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(width < 380 ? 12 : 16, 14, width < 380 ? 12 : 16, 110),
                sliver: SliverList.list(
                  children: [
                    if (width < 1024 && state.gyms.length > 1) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('FACILITY', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButton<String>(
                              value: state.activeGymId,
                              isExpanded: true,
                              dropdownColor: ObsidianColors.surfaceContainer,
                              underline: const SizedBox.shrink(),
                              isDense: true,
                              items: state.gyms
                                  .map((g) => DropdownMenuItem(value: g.id, child: Text(g.name, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: (id) {
                                if (id != null) notifier.selectGym(id);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    if (isWide)
                      _DesktopKpiRow(
                        collected: collected,
                        goal: goal,
                        pct: pct,
                        dueCount: dueCount,
                        outstanding: outstanding,
                        activeCount: allCount - dueCount,
                        totalCount: allCount,
                        onTapAnalytics: () => context.go('/analytics'),
                      )
                    else
                      _MobileCollectionCard(
                        collected: collected,
                        goal: goal,
                        pct: pct,
                        paidCount: allCount - dueCount,
                        totalCount: allCount,
                        outstanding: outstanding,
                        onTapAnalytics: () => context.go('/analytics'),
                      ),
                    const SizedBox(height: 14),

                    LayoutBuilder(
                      builder: (context, c) {
                        final stackControls = c.maxWidth < 430;
                        final searchField = Material(
                          color: ObsidianColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => ref.read(searchOverlayOpenProvider.notifier).state = true,
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: ObsidianColors.surfaceBorder),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.search, size: 18, color: ObsidianColors.textMuted),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      state.searchQuery.isNotEmpty
                                          ? state.searchQuery
                                          : 'Search members by name or phone...',
                                      style: TextStyle(
                                        color: state.searchQuery.isNotEmpty
                                            ? ObsidianColors.textPrimary
                                            : ObsidianColors.textDisabled,
                                        fontSize: 14,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (state.searchQuery.isNotEmpty)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => notifier.setSearch(''),
                                      child: const Padding(
                                        padding: EdgeInsets.all(4),
                                        child: Icon(Icons.close, size: 16, color: ObsidianColors.textMuted),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                        final sortBox = Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: ObsidianColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: ObsidianColors.surfaceBorder),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<MemberSortMode>(
                              value: state.sortMode,
                              isExpanded: stackControls,
                              dropdownColor: ObsidianColors.surfaceContainer,
                              style: monoStyle(size: 11),
                              items: const [
                                DropdownMenuItem(value: MemberSortMode.daysLeftAsc, child: Text('Sort: Days Left')),
                                DropdownMenuItem(value: MemberSortMode.mostOverdueDesc, child: Text('Sort: Most Overdue')),
                                DropdownMenuItem(value: MemberSortMode.nameAsc, child: Text('Sort: Name A–Z')),
                                DropdownMenuItem(value: MemberSortMode.newestFirst, child: Text('Sort: Newest')),
                              ],
                              onChanged: (mode) {
                                if (mode != null) notifier.setSort(mode);
                              },
                            ),
                          ),
                        );

                        if (stackControls) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              searchField,
                              const SizedBox(height: 8),
                              sortBox,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: searchField),
                            const SizedBox(width: 10),
                            sortBox,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterPill(
                                label: 'All Members',
                                count: '$allCount',
                                selected: state.filterMode == MemberFilterMode.all,
                                onTap: () => notifier.setFilter(MemberFilterMode.all),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: 'Pending Dues',
                                count: '$dueCount',
                                selected: state.filterMode == MemberFilterMode.pendingDues,
                                countAccent: ObsidianColors.error,
                                onTap: () => notifier.setFilter(MemberFilterMode.pendingDues),
                              ),
                              const SizedBox(width: 8),
                              _FilterPill(
                                label: 'Expiring',
                                count: '$expiringCount',
                                selected: state.filterMode == MemberFilterMode.expiringSoon,
                                countAccent: ObsidianColors.warning,
                                onTap: () => notifier.setFilter(MemberFilterMode.expiringSoon),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ObsidianColors.primary,
                            side: const BorderSide(color: ObsidianColors.surfaceBorder),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            final bytes = ExcelMemberService.exportMembersXlsx(state.activeGymMembers);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  bytes != null
                                      ? 'Exported ${state.activeGymMembers.length} members (.xlsx, ${bytes.length} bytes)'
                                      : 'Export failed',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.download, size: 15),
                          label: Text('Export Excel', style: monoStyle(size: 11)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    Row(
                      children: [
                        const Icon(Icons.touch_app_outlined, size: 14, color: ObsidianColors.textMuted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            state.isSelectionMode
                                ? 'Selection active: Tap members to select or deselect multiple'
                                : 'Tip: Long-press a member to multi-select, or tap to open details',
                            style: const TextStyle(fontSize: 12, color: ObsidianColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (members.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Text('No members yet. Use Add to register members.', style: TextStyle(color: ObsidianColors.textMuted)),
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 1150
                              ? 3
                              : constraints.maxWidth >= 680
                                  ? 2
                                  : 1;
                          if (cols == 1) {
                            return Column(
                              children: members
                                  .map((m) => Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: _MemberTile(member: m, now: now),
                                      ))
                                  .toList(),
                            );
                          }
                          final itemWidth = (constraints.maxWidth - (12 * (cols - 1))) / cols;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: members
                                .map((m) => SizedBox(
                                      width: itemWidth,
                                      child: _MemberTile(member: m, now: now),
                                    ))
                                .toList(),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),

          if (state.isSelectionMode)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceContainerLow.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ObsidianColors.primary.withValues(alpha: 0.25)),
                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16)],
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: notifier.clearSelection,
                              icon: const Icon(Icons.close, size: 16),
                              visualDensity: VisualDensity.compact,
                            ),
                            Text(
                              '${state.selectedMemberIds.length} SELECTED',
                              style: monoStyle(size: 11, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                side: const BorderSide(color: ObsidianColors.surfaceBorder),
                              ),
                              onPressed: () {
                                notifier.batchUpdateStatus(state.selectedMemberIds, MemberPaymentStatus.due);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Selected members marked as Due')),
                                );
                              },
                              icon: const Icon(Icons.event_busy, size: 15, color: ObsidianColors.error),
                              label: const Text('Mark Due', style: TextStyle(color: ObsidianColors.error, fontSize: 12)),
                            ),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: () async {
                                final count = await notifier.sendWhatsAppWarnings(state.selectedMemberIds);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      count > 0
                                          ? 'WhatsApp warnings queued via API for $count member(s)'
                                          : 'Check maintenance subscription or member opt-in',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.chat_bubble_outline, size: 15),
                              label: const Text('Send WhatsApp', style: TextStyle(fontSize: 12)),
                            ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: ObsidianColors.primary,
                                foregroundColor: ObsidianColors.surface,
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () {
                                notifier.batchUpdateStatus(state.selectedMemberIds, MemberPaymentStatus.paid);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Selected members marked as Paid')),
                                );
                              },
                              icon: const Icon(Icons.check_circle, size: 15),
                              label: const Text('Paid', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MobileCollectionCard extends StatelessWidget {
  final double collected;
  final double goal;
  final double pct;
  final int paidCount;
  final int totalCount;
  final double outstanding;
  final VoidCallback onTapAnalytics;

  const _MobileCollectionCard({
    required this.collected,
    required this.goal,
    required this.pct,
    required this.paidCount,
    required this.totalCount,
    required this.outstanding,
    required this.onTapAnalytics,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTapAnalytics,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.payments_outlined, size: 15, color: ObsidianColors.textMuted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'MONTHLY COLLECTION',
                            style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: ObsidianColors.surfaceBorder),
                    ),
                    child: Text('${(pct * 100).round()}% PAID', style: monoStyle(size: 10)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text('₹${collected.toStringAsFixed(0)}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                  Text('/ ₹${goal.toStringAsFixed(0)} goal', style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 13)),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 7,
                  backgroundColor: ObsidianColors.surfaceBase,
                  color: ObsidianColors.primary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('$paidCount of $totalCount members', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                  Text('₹${outstanding.toStringAsFixed(0)} outstanding', style: monoStyle(size: 11, color: ObsidianColors.error)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopKpiRow extends StatelessWidget {
  final double collected;
  final double goal;
  final double pct;
  final int dueCount;
  final double outstanding;
  final int activeCount;
  final int totalCount;
  final VoidCallback onTapAnalytics;

  const _DesktopKpiRow({
    required this.collected,
    required this.goal,
    required this.pct,
    required this.dueCount,
    required this.outstanding,
    required this.activeCount,
    required this.totalCount,
    required this.onTapAnalytics,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 6,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTapAnalytics,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'MONTHLY COLLECTION OVERVIEW',
                              style: monoStyle(size: 10, color: ObsidianColors.textMuted),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('View Analytics →', style: monoStyle(size: 11, color: ObsidianColors.textSecondary)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.end,
                              spacing: 6,
                              children: [
                                Text('₹${collected.toStringAsFixed(0)}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                                Text('/ ₹${goal.toStringAsFixed(0)} GOAL', style: monoStyle(size: 12, color: ObsidianColors.textMuted)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text('${(pct * 100).round()}% MET', style: monoStyle(size: 11)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 8,
                          backgroundColor: ObsidianColors.surfaceBase,
                          color: ObsidianColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('OUTSTANDING DUES', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                    const SizedBox(height: 8),
                    Text('$dueCount Members', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ObsidianColors.error)),
                    const SizedBox(height: 4),
                    Text('₹${outstanding.toStringAsFixed(2)} PENDING', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('FACILITY HEADCOUNT', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                    const SizedBox(height: 8),
                    Text('$activeCount Active', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('$totalCount Total Members', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final String count;
  final bool selected;
  final Color? countAccent;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    this.countAccent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? ObsidianColors.primary : ObsidianColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: selected ? ObsidianColors.primary : ObsidianColors.surfaceBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? ObsidianColors.surface : ObsidianColors.textSecondary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? ObsidianColors.surface
                    : (countAccent?.withValues(alpha: 0.2) ?? ObsidianColors.surfaceContainerHigh),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                count,
                style: monoStyle(
                  size: 10,
                  color: selected ? ObsidianColors.primary : (countAccent ?? ObsidianColors.textMuted),
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends ConsumerWidget {
  final GymMember member;
  final DateTime now;

  const _MemberTile({required this.member, required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final isSelected = state.selectedMemberIds.contains(member.id);
    final daysLeft = member.daysLeftFrom(now);

    final isDue = member.status == MemberPaymentStatus.due || daysLeft < 0;
    final badgeColor = isDue
        ? ObsidianColors.error
        : daysLeft <= 7
            ? ObsidianColors.warning
            : ObsidianColors.success;

    final daysBadge = BillingCycleHelper.formatDaysBadge(member, now);

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onLongPress: () => notifier.toggleMemberSelection(member.id),
      onTap: () {
        if (state.isSelectionMode) {
          notifier.toggleMemberSelection(member.id);
        } else {
          context.push('/member/${member.id}');
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ObsidianColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? ObsidianColors.primary : ObsidianColors.surfaceBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            if (state.isSelectionMode) ...[
              SizedBox(
                width: 28,
                height: 28,
                child: Checkbox(
                  value: isSelected,
                  activeColor: ObsidianColors.primary,
                  checkColor: ObsidianColors.surface,
                  onChanged: (_) => notifier.toggleMemberSelection(member.id),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: ObsidianColors.surfaceContainer,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: ObsidianColors.surfaceBorder),
              ),
              alignment: Alignment.center,
              child: Text(member.initials, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.fullName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), overflow: TextOverflow.ellipsis),
                  Text(
                    member.phone,
                    style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Next: ${DateFormat('MMM dd, yyyy').format(member.subscriptionEndAt)}',
                    style: const TextStyle(color: ObsidianColors.textDisabled, fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    daysBadge,
                    style: monoStyle(size: 10, color: badgeColor, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isDue
                      ? '₹${member.totalDue.toStringAsFixed(0)} DUE'
                      : '₹${member.monthlyFee.toStringAsFixed(0)} ACTIVE',
                  style: monoStyle(
                    size: 11,
                    color: member.isPartiallyPaid
                        ? ObsidianColors.warning
                        : (isDue ? ObsidianColors.error : ObsidianColors.textPrimary),
                  ),
                ),
                if (member.isPartiallyPaid)
                  Text(
                    '₹${member.paidInCurrentCycle.toStringAsFixed(0)} paid',
                    style: monoStyle(size: 10, color: ObsidianColors.success),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
