import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../state/gymflow_state.dart';
import '../theme/obsidian_theme.dart';
import 'member_search_overlay.dart';

class AdaptiveShell extends ConsumerWidget {
  final Widget child;
  final String currentPath;

  const AdaptiveShell({
    super.key,
    required this.child,
    required this.currentPath,
  });

  static const _destinations = [
    ('/members', 'Members', Icons.fitness_center),
    ('/analytics', 'Analytics', Icons.bar_chart_rounded),
    ('/import', 'Add', Icons.post_add_rounded),
    ('/account', 'Account', Icons.account_circle_outlined),
  ];

  int get _selectedIndex {
    for (var i = 0; i < _destinations.length; i++) {
      if (currentPath.startsWith(_destinations[i].$1)) return i;
    }
    return 0;
  }

  String get _pageTitle => _destinations[_selectedIndex].$2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final isSearchOpen = ref.watch(searchOverlayOpenProvider);

    void openSearch() {
      ref.read(searchOverlayOpenProvider.notifier).state = true;
    }

    Widget wrapWithOverlay(Widget shellScaffold) {
      return PopScope(
        canPop: !isSearchOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && isSearchOpen) {
            ref.read(searchOverlayOpenProvider.notifier).state = false;
          }
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyK, control: true): openSearch,
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true): openSearch,
          },
          child: Stack(
            children: [
              AnimatedScale(
                scale: isSearchOpen ? 0.985 : 1.0,
                duration: const Duration(milliseconds: 300),
                curve: const Cubic(0.16, 1.0, 0.3, 1.0),
                child: shellScaffold,
              ),
              const MemberSearchOverlay(),
            ],
          ),
        ),
      );
    }

    // < 600px: Mobile Top AppBar + Bottom NavigationBar (Stitch mobile pattern)
    if (width < 600) {
      return wrapWithOverlay(
        Scaffold(
          appBar: AppBar(
            backgroundColor: ObsidianColors.surface.withValues(alpha: 0.94),
            elevation: 0,
            scrolledUnderElevation: 0,
            titleSpacing: 14,
            shape: const Border(bottom: BorderSide(color: ObsidianColors.surfaceBorderSubtle)),
            title: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: ObsidianColors.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(Icons.fitness_center, color: ObsidianColors.surface, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _pageTitle,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Search members',
                onPressed: openSearch,
                icon: const Icon(Icons.search, size: 20, color: ObsidianColors.textMuted),
              ),
              IconButton(
                tooltip: 'Notifications',
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${state.dueMembers.length} pending due reminders')),
                  );
                },
                icon: const Icon(Icons.notifications_none, size: 20, color: ObsidianColors.textMuted),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => context.go('/account'),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: ObsidianColors.surfaceBorder),
                    ),
                    child: const Icon(Icons.person, size: 16, color: ObsidianColors.primary),
                  ),
                ),
              ),
            ],
          ),
          body: child,
          bottomNavigationBar: AnimatedOpacity(
            opacity: isSearchOpen ? 0.30 : 1.0,
            duration: const Duration(milliseconds: 250),
            child: NavigationBar(
              height: 64,
              backgroundColor: ObsidianColors.surfaceSubtle,
              indicatorColor: ObsidianColors.surfaceContainerHigh,
              selectedIndex: _selectedIndex,
              onDestinationSelected: (idx) => context.go(_destinations[idx].$1),
              destinations: _destinations
                  .map((d) => NavigationDestination(
                        icon: Icon(d.$3, size: 20, color: ObsidianColors.textMuted),
                        selectedIcon: Icon(d.$3, size: 20, color: ObsidianColors.primary),
                        label: d.$2,
                      ))
                  .toList(),
            ),
          ),
        ),
      );
    }

    // 600..1024px: Tablet NavigationRail, >= 1024px: Expanded 256px Sidebar
    final isExpanded = width >= 1024;
    return wrapWithOverlay(
      Scaffold(
      body: Row(
        children: [
          Container(
            width: isExpanded ? 256 : 80,
            decoration: const BoxDecoration(
              color: ObsidianColors.surfaceSubtle,
              border: Border(right: BorderSide(color: ObsidianColors.surfaceBorder)),
            ),
            child: Column(
              children: [
                Container(
                  height: 64,
                  padding: EdgeInsets.symmetric(horizontal: isExpanded ? 16 : 0),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: ObsidianColors.surfaceBorder)),
                  ),
                  child: Row(
                    mainAxisAlignment: isExpanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: ObsidianColors.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.fitness_center, color: ObsidianColors.surface, size: 18),
                      ),
                      if (isExpanded) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('GYMFLOW', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              Text('OS 2.4', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (isExpanded && state.gyms.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: DropdownButtonFormField<String>(
                      initialValue: state.activeGymId,
                      isExpanded: true,
                      dropdownColor: ObsidianColors.surfaceContainer,
                      decoration: const InputDecoration(
                        labelText: 'FACILITY',
                        isDense: true,
                      ),
                      items: state.gyms
                          .map((g) => DropdownMenuItem(value: g.id, child: Text(g.name, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (id) {
                        if (id != null) notifier.selectGym(id);
                      },
                    ),
                  ),

                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    itemCount: _destinations.length,
                    itemBuilder: (context, idx) {
                      final item = _destinations[idx];
                      final selected = idx == _selectedIndex;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => context.go(item.$1),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: isExpanded ? 12 : 0, vertical: 12),
                            decoration: BoxDecoration(
                              color: selected ? ObsidianColors.surfaceContainerHigh : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: selected
                                  ? Border.all(color: ObsidianColors.surfaceBorder)
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: isExpanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                              children: [
                                Icon(
                                  item.$3,
                                  size: 20,
                                  color: selected ? ObsidianColors.primary : ObsidianColors.textMuted,
                                ),
                                if (isExpanded) ...[
                                  const SizedBox(width: 12),
                                  Text(
                                    item.$2,
                                    style: TextStyle(
                                      color: selected ? ObsidianColors.primary : ObsidianColors.textSecondary,
                                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: ObsidianColors.surfaceBorder)),
                  ),
                  child: Row(
                    mainAxisAlignment: isExpanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                    children: [
                      const CircleAvatar(
                        radius: 16,
                        backgroundColor: ObsidianColors.primary,
                        child: Icon(Icons.person, size: 18, color: ObsidianColors.surface),
                      ),
                      if (isExpanded) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.trainer?.fullName ?? 'Alex Mercer',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                state.trainer?.roleLabel ?? 'Owner / Trainer',
                                style: monoStyle(size: 10, color: ObsidianColors.textMuted),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: const BoxDecoration(
                    color: ObsidianColors.surface,
                    border: Border(bottom: BorderSide(color: ObsidianColors.surfaceBorder)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: openSearch,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 400),
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfaceBase,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: ObsidianColors.surfaceBorder),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.search, size: 16, color: ObsidianColors.textMuted),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    state.searchQuery.isNotEmpty
                                        ? state.searchQuery
                                        : 'Search members, records, invoices...',
                                    style: TextStyle(
                                      color: state.searchQuery.isNotEmpty
                                          ? ObsidianColors.textPrimary
                                          : ObsidianColors.textDisabled,
                                      fontSize: 13,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.surfaceContainer,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text('⌘K', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (!isExpanded && state.activeGym != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: ObsidianColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: ObsidianColors.surfaceBorder),
                          ),
                          child: Text(
                            state.activeGym!.name,
                            style: monoStyle(size: 11, color: ObsidianColors.textSecondary),
                          ),
                        ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Notifications',
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${state.dueMembers.length} pending due reminders')),
                          );
                        },
                        icon: const Icon(Icons.notifications_none, size: 20, color: ObsidianColors.textSecondary),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () => context.go('/account'),
                        child: const CircleAvatar(
                          radius: 16,
                          backgroundColor: ObsidianColors.primary,
                          child: Icon(Icons.person, size: 18, color: ObsidianColors.surface),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
