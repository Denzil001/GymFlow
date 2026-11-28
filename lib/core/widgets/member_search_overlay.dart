import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../models/gymflow_models.dart';
import '../state/gymflow_state.dart';
import '../theme/obsidian_theme.dart';
import '../utils/billing_cycle_helper.dart';

/// Animated top search overlay matching the Stitch "Members - Search Active Overlay" design:
/// slides down the pinned search bar + quick filters + live highlighted results while
/// blurring and dimming the underlying viewport.
class MemberSearchOverlay extends ConsumerStatefulWidget {
  const MemberSearchOverlay({super.key});

  @override
  ConsumerState<MemberSearchOverlay> createState() => _MemberSearchOverlayState();
}

class _MemberSearchOverlayState extends ConsumerState<MemberSearchOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  final _queryCtrl = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 240),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.16, 1.0, 0.3, 1.0),
      reverseCurve: Curves.easeOut,
    );
    _fadeAnim = curve;
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.05),
      end: Offset.zero,
    ).animate(curve);
  }

  @override
  void dispose() {
    _controller.dispose();
    _queryCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _close({required bool clearQuery}) {
    _focusNode.unfocus();
    if (clearQuery) {
      _queryCtrl.clear();
      ref.read(gymFlowProvider.notifier).setSearch('');
    }
    ref.read(searchOverlayOpenProvider.notifier).state = false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(searchOverlayOpenProvider, (prev, isOpen) {
      if (isOpen && prev != true) {
        final current = ref.read(gymFlowProvider).searchQuery;
        if (_queryCtrl.text != current) {
          _queryCtrl.value = TextEditingValue(
            text: current,
            selection: TextSelection.collapsed(offset: current.length),
          );
        }
        _controller.forward(from: 0);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusNode.requestFocus();
        });
      } else if (!isOpen && prev == true) {
        _focusNode.unfocus();
        _controller.reverse();
      }
    });

    final isOpen = ref.watch(searchOverlayOpenProvider);
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (!isOpen && _controller.isDismissed) {
          return const SizedBox.shrink();
        }

        final t = _fadeAnim.value;
        final now = DateTime.now();
        final allMembers = state.activeGymMembers;
        final dueCount = state.dueMembers.length;
        final expiringCount = allMembers
            .where((m) => m.status == MemberPaymentStatus.paid && m.daysLeftFrom(now) <= 7 && m.daysLeftFrom(now) >= 0)
            .length;
        final matches = state.filteredSortedMembers;
        final screenHeight = MediaQuery.sizeOf(context).height;

        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              // Blurred & dimmed backdrop (tap outside results sheet to dismiss)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _close(clearQuery: false),
                  child: t > 0.01
                      ? BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 8 * t, sigmaY: 8 * t),
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.60 * t),
                          ),
                        )
                      : Container(
                          color: Colors.black.withValues(alpha: 0.60 * t),
                        ),
                ),
              ),

              // Pinned Top Search Bar + Quick Filters + Instant Results
              Align(
                alignment: Alignment.topCenter,
                child: SlideTransition(
                  position: _slideAnim,
                  child: FadeTransition(
                    opacity: _fadeAnim,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: ObsidianColors.surface.withValues(alpha: 0.96),
                          border: Border(
                            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
                            left: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                            right: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          boxShadow: const [
                            BoxShadow(color: Colors.black87, blurRadius: 28, offset: Offset(0, 12)),
                          ],
                        ),
                        child: SafeArea(
                          bottom: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Focused search input + Cancel action
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            height: 44,
                                            padding: const EdgeInsets.symmetric(horizontal: 12),
                                            decoration: BoxDecoration(
                                              color: ObsidianColors.surfaceContainerLow,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: Colors.white.withValues(alpha: 0.30),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.white.withValues(alpha: 0.06),
                                                  blurRadius: 10,
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(Icons.search, size: 19, color: Colors.white),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: TextField(
                                                    controller: _queryCtrl,
                                                    focusNode: _focusNode,
                                                    textInputAction: TextInputAction.search,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                    decoration: const InputDecoration(
                                                      hintText: 'Search members by name or phone...',
                                                      border: InputBorder.none,
                                                      enabledBorder: InputBorder.none,
                                                      focusedBorder: InputBorder.none,
                                                      filled: false,
                                                      isDense: true,
                                                      contentPadding: EdgeInsets.zero,
                                                    ),
                                                    onChanged: (value) {
                                                      notifier.setSearch(value);
                                                      setState(() {});
                                                    },
                                                    onSubmitted: (_) => _close(clearQuery: false),
                                                  ),
                                                ),
                                                if (_queryCtrl.text.isNotEmpty)
                                                  InkWell(
                                                    borderRadius: BorderRadius.circular(12),
                                                    onTap: () {
                                                      _queryCtrl.clear();
                                                      notifier.setSearch('');
                                                      setState(() {});
                                                    },
                                                    child: Container(
                                                      width: 22,
                                                      height: 22,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white.withValues(alpha: 0.12),
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: const Icon(Icons.close, size: 14, color: Colors.white),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        TextButton(
                                          onPressed: () => _close(clearQuery: true),
                                          child: const Text(
                                            'Cancel',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    // Quick filter chips
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          Text('FILTER:', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                                          const SizedBox(width: 8),
                                          _QuickFilterChip(
                                            label: 'All (${allMembers.length})',
                                            selected: state.filterMode == MemberFilterMode.all,
                                            onTap: () => notifier.setFilter(MemberFilterMode.all),
                                          ),
                                          const SizedBox(width: 6),
                                          _QuickFilterChip(
                                            label: 'Overdue ($dueCount)',
                                            selected: state.filterMode == MemberFilterMode.pendingDues,
                                            accent: ObsidianColors.error,
                                            onTap: () => notifier.setFilter(MemberFilterMode.pendingDues),
                                          ),
                                          const SizedBox(width: 6),
                                          _QuickFilterChip(
                                            label: 'Expiring ($expiringCount)',
                                            selected: state.filterMode == MemberFilterMode.expiringSoon,
                                            accent: ObsidianColors.warning,
                                            onTap: () => notifier.setFilter(MemberFilterMode.expiringSoon),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),

                              // Matching results header + scrollable cards
                              Padding(
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      'MATCHING MEMBERS (${matches.length})',
                                      style: monoStyle(size: 10, color: ObsidianColors.textMuted),
                                    ),
                                    Text(
                                      'INSTANT SEARCH',
                                      style: monoStyle(size: 10, color: ObsidianColors.textDisabled),
                                    ),
                                  ],
                                ),
                              ),

                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: math.min(screenHeight * 0.42, 360),
                                ),
                                child: matches.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                                        child: Text(
                                          'No members matching "${_queryCtrl.text}".',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 13),
                                        ),
                                      )
                                    : ListView.separated(
                                        shrinkWrap: true,
                                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                                        itemCount: matches.length,
                                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                                        itemBuilder: (context, idx) {
                                          final m = matches[idx];
                                          final daysLeft = m.daysLeftFrom(now);
                                          final isDue = m.status == MemberPaymentStatus.due || daysLeft < 0;
                                          final statusSubtitle = m.isPartiallyPaid
                                              ? 'Paid ₹${m.paidInCurrentCycle.toStringAsFixed(0)} • ${BillingCycleHelper.formatDaysBadge(m, now)}'
                                              : (isDue
                                                  ? BillingCycleHelper.formatDaysBadge(m, now)
                                                  : 'Paid ${DateFormat('MMM dd').format(m.lastPaidAt ?? m.joinedAt)}');
                                          return InkWell(
                                            borderRadius: BorderRadius.circular(8),
                                            onTap: () {
                                              _close(clearQuery: false);
                                              context.push('/member/${m.id}');
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: ObsidianColors.surfaceContainerLow,
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: idx == 0 && _queryCtrl.text.trim().isNotEmpty
                                                      ? Colors.white.withValues(alpha: 0.30)
                                                      : Colors.white.withValues(alpha: 0.08),
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 32,
                                                    height: 32,
                                                    decoration: BoxDecoration(
                                                      color: ObsidianColors.surfaceContainerHigh,
                                                      borderRadius: BorderRadius.circular(4),
                                                      border: Border.all(color: ObsidianColors.surfaceBorder),
                                                    ),
                                                    alignment: Alignment.center,
                                                    child: Text(
                                                      m.initials,
                                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        _HighlightedMemberName(
                                                          name: m.fullName,
                                                          query: _queryCtrl.text,
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          m.phone,
                                                          style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Column(
                                                    crossAxisAlignment: CrossAxisAlignment.end,
                                                    children: [
                                                      Text(
                                                        isDue
                                                            ? '₹${m.totalDue.toStringAsFixed(0)}'
                                                            : 'ACTIVE',
                                                        style: monoStyle(
                                                          size: isDue ? 12 : 10,
                                                          color: isDue ? ObsidianColors.error : ObsidianColors.success,
                                                          weight: FontWeight.w700,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        statusSubtitle,
                                                        style: monoStyle(
                                                          size: 10,
                                                          color: isDue ? ObsidianColors.error : ObsidianColors.textMuted,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  if (isDue) ...[
                                                    const SizedBox(width: 8),
                                                    InkWell(
                                                      borderRadius: BorderRadius.circular(6),
                                                      onTap: () async {
                                                        final sent = await notifier.sendWhatsAppWarnings({m.id});
                                                        if (!context.mounted) return;
                                                        ScaffoldMessenger.of(context).showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              sent > 0
                                                                  ? 'WhatsApp reminder queued for ${m.fullName}'
                                                                  : 'Check maintenance plan or opt-in for ${m.fullName}',
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                      child: Container(
                                                        width: 28,
                                                        height: 28,
                                                        decoration: BoxDecoration(
                                                          color: ObsidianColors.surfaceContainerHigh,
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                                        ),
                                                        child: const Icon(Icons.chat_bubble_outline, size: 14, color: Colors.white),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? accent;
  final VoidCallback onTap;

  const _QuickFilterChip({
    required this.label,
    required this.selected,
    this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? Colors.white.withValues(alpha: 0.30)
        : Colors.white.withValues(alpha: 0.08);
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withValues(alpha: 0.12) : ObsidianColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: monoStyle(
            size: 11,
            color: selected ? (accent ?? Colors.white) : ObsidianColors.textMuted,
            weight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _HighlightedMemberName extends StatelessWidget {
  final String name;
  final String query;

  const _HighlightedMemberName({
    required this.name,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return Text(
        name,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white),
        overflow: TextOverflow.ellipsis,
      );
    }

    final lowerName = name.toLowerCase();
    final lowerQuery = trimmed.toLowerCase();
    final start = lowerName.indexOf(lowerQuery);
    if (start < 0) {
      return Text(
        name,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white),
        overflow: TextOverflow.ellipsis,
      );
    }

    final end = start + trimmed.length;
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white),
        children: [
          if (start > 0) TextSpan(text: name.substring(0, start)),
          TextSpan(
            text: name.substring(start, end),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              decoration: TextDecoration.underline,
              decorationColor: Colors.white,
              decorationThickness: 2,
            ),
          ),
          if (end < name.length) TextSpan(text: name.substring(end)),
        ],
      ),
      overflow: TextOverflow.ellipsis,
    );
  }
}
