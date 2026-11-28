import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _newGymCtrl = TextEditingController();
  final _newGymCityCtrl = TextEditingController();
  final _templateCtrl = TextEditingController();
  String? _selectedPlanGymId;
  bool _addingGym = false;

  @override
  void dispose() {
    _newGymCtrl.dispose();
    _newGymCityCtrl.dispose();
    _templateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final gym = state.activeGym;
    final sub = state.subscription;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;

    final planGym = state.gyms.where((g) => g.id == _selectedPlanGymId).firstOrNull ??
        gym ??
        (state.gyms.isNotEmpty ? state.gyms.first : null);

    if (gym != null && _templateCtrl.text.isEmpty) {
      _templateCtrl.text = gym.reminderTemplate;
    }

    final profileCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: ObsidianColors.surfaceContainerHigh,
              child: Icon(Icons.verified_user_outlined, color: ObsidianColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(state.trainer?.fullName ?? 'Alex Mercer', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(state.trainer?.email ?? '', style: monoStyle(size: 11, color: ObsidianColors.textMuted), overflow: TextOverflow.ellipsis),
                  Text(state.trainer?.roleLabel ?? 'Owner / Trainer', style: const TextStyle(fontSize: 12, color: ObsidianColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final whatsAppCard = gym == null
        ? null
        : Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('WHATSAPP BUSINESS API SETUP', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: gym.autoRemindersEnabled,
                    title: const Text('Automated Due Reminders', style: TextStyle(fontSize: 14)),
                    onChanged: (v) => notifier.updateWhatsAppSettings(
                      provider: gym.whatsappProvider,
                      autoReminders: v,
                      template: _templateCtrl.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _templateCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Reminder Message Template'),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: () {
                        notifier.updateWhatsAppSettings(
                          provider: gym.whatsappProvider,
                          autoReminders: gym.autoRemindersEnabled,
                          template: _templateCtrl.text,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('WhatsApp template saved')),
                        );
                      },
                      child: const Text('Save Template'),
                    ),
                  ),
                ],
              ),
            ),
          );

    final maintenanceCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text('WHATSAPP API MAINTENANCE PLAN', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (sub?.isActive == true ? ObsidianColors.success : ObsidianColors.warning).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    sub?.isActive == true ? 'ACTIVE' : 'PENDING SETUP',
                    style: monoStyle(size: 10, color: sub?.isActive == true ? ObsidianColors.success : ObsidianColors.warning),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '₹${(sub?.totalPayable ?? 590).toStringAsFixed(0)} / ${sub?.isAnnual == true ? 'year' : 'month'} (incl. 18% GST)',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Covers automated WhatsApp Business API delivery, webhook tracking & multi-gym cloud sync.',
              style: TextStyle(color: ObsidianColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ObsidianColors.primary,
                  foregroundColor: ObsidianColors.surface,
                ),
                onPressed: () => context.push('/subscription'),
                child: const Text('Manage Plan & Billing'),
              ),
            ),
          ],
        ),
      ),
    );

    final gymsCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ACTIVE GYM LOCATIONS (${state.gyms.length})', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
            const SizedBox(height: 10),
            for (var i = 0; i < state.gyms.length; i++) ...[
              Container(
                margin: EdgeInsets.only(bottom: i == state.gyms.length - 1 ? 0 : 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: ObsidianColors.surfaceBase,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: state.gyms[i].id == state.activeGymId
                        ? ObsidianColors.primary.withValues(alpha: 0.4)
                        : ObsidianColors.surfaceBorder,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.apartment,
                      size: 18,
                      color: state.gyms[i].id == state.activeGymId
                          ? ObsidianColors.primary
                          : ObsidianColors.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.gyms[i].name,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${state.members.where((m) => m.gymId == state.gyms[i].id).length} members • ${state.gyms[i].city.isNotEmpty ? '${state.gyms[i].city} • ' : ''}${state.gyms[i].effectivePlans.length} plan(s)',
                            style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => setState(() => _selectedPlanGymId = state.gyms[i].id),
                      child: const Text('Plans'),
                    ),
                    if (state.gyms[i].id == state.activeGymId)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: ObsidianColors.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('ACTIVE', style: monoStyle(size: 10, color: ObsidianColors.success)),
                      )
                    else
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => notifier.selectGym(state.gyms[i].id),
                        child: const Text('Switch'),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text('ADD ANOTHER GYM BRANCH', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final inline = constraints.maxWidth >= 420;
                final nameField = TextField(
                  key: const Key('account-new-gym-name'),
                  controller: _newGymCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Gym Name *',
                    hintText: 'e.g., Achiles North',
                    isDense: true,
                  ),
                );
                final cityField = TextField(
                  key: const Key('account-new-gym-city'),
                  controller: _newGymCityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Location / City *',
                    hintText: 'e.g., Kochi',
                    isDense: true,
                  ),
                );
                final addButton = FilledButton.icon(
                  key: const Key('account-add-gym-btn'),
                  onPressed: _addingGym
                      ? null
                      : () async {
                          final name = _newGymCtrl.text.trim();
                          final city = _newGymCityCtrl.text.trim();
                          if (name.isEmpty || city.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Enter both gym name and location.')),
                            );
                            return;
                          }
                          setState(() => _addingGym = true);
                          try {
                            await notifier.addGym(name, city);
                            if (!context.mounted) return;
                            _newGymCtrl.clear();
                            _newGymCityCtrl.clear();
                            setState(() {
                              _selectedPlanGymId = ref.read(gymFlowProvider).activeGymId;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Added "$name" ($city)')),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Could not add gym: $e')),
                            );
                          } finally {
                            if (mounted) setState(() => _addingGym = false);
                          }
                        },
                  icon: _addingGym
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add, size: 16),
                  label: Text(_addingGym ? 'Adding...' : 'Add'),
                );

                if (inline) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 3, child: nameField),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: cityField),
                      const SizedBox(width: 8),
                      addButton,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    nameField,
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: cityField),
                        const SizedBox(width: 8),
                        addButton,
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );

    final leftCol = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        profileCard,
        const SizedBox(height: 14),
        gymsCard,
        if (whatsAppCard != null) ...[
          const SizedBox(height: 14),
          whatsAppCard,
        ],
      ],
    );

    final rightCol = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        maintenanceCard,
        if (planGym != null) ...[
          const SizedBox(height: 14),
          _buildMembershipPlansCard(context, notifier, state.gyms, planGym),
          const SizedBox(height: 14),
          _buildOfferSchemesCard(context, notifier, planGym),
        ],
      ],
    );

    return Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: width >= 1024 ? 24 : (width < 380 ? 12 : 16),
              vertical: width >= 1024 ? 20 : 16,
            ),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Account & Settings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                        Text(
                          'Manage gyms, WhatsApp API & maintenance billing',
                          style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await notifier.signOut();
                      if (context.mounted) context.go('/login');
                    },
                    icon: const Icon(Icons.logout, size: 16),
                    label: const Text('Sign Out'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: leftCol),
                    const SizedBox(width: 16),
                    Expanded(child: rightCol),
                  ],
                )
              else ...[
                profileCard,
                const SizedBox(height: 14),
                maintenanceCard,
                const SizedBox(height: 14),
                gymsCard,
                if (planGym != null) ...[
                  const SizedBox(height: 14),
                  _buildMembershipPlansCard(context, notifier, state.gyms, planGym),
                  const SizedBox(height: 14),
                  _buildOfferSchemesCard(context, notifier, planGym),
                ],
                if (whatsAppCard != null) ...[
                  const SizedBox(height: 14),
                  whatsAppCard,
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMembershipPlansCard(
    BuildContext context,
    GymFlowNotifier notifier,
    List<GymBranch> gyms,
    GymBranch planGym,
  ) {
    final plans = planGym.effectivePlans;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('MEMBERSHIP PLANS', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(
                        'Default: ${planGym.primaryPlan.name} • ₹${planGym.primaryPlan.monthlyFee.toStringAsFixed(0)}/mo',
                        style: const TextStyle(fontSize: 12, color: ObsidianColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _showPlanDialog(context, notifier, planGym.id),
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('Add Plan'),
                ),
              ],
            ),
            if (gyms.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final g in gyms)
                    ChoiceChip(
                      label: Text(g.name, style: const TextStyle(fontSize: 12)),
                      selected: g.id == planGym.id,
                      onSelected: (_) => setState(() => _selectedPlanGymId = g.id),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            for (var i = 0; i < plans.length; i++) ...[
              Container(
                margin: EdgeInsets.only(bottom: i < plans.length - 1 ? 8 : 0),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: ObsidianColors.surfaceBase,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: ObsidianColors.surfaceBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  plans[i].name,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (i == 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text('DEFAULT', style: monoStyle(size: 9, color: ObsidianColors.primary)),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '₹${plans[i].monthlyFee.toStringAsFixed(0)} / month',
                            style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit plan',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showPlanDialog(context, notifier, planGym.id, existing: plans[i]),
                      icon: const Icon(Icons.edit_outlined, size: 17, color: ObsidianColors.textSecondary),
                    ),
                    if (plans.length > 1)
                      IconButton(
                        tooltip: 'Delete plan',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => notifier.removeGymPlan(gymId: planGym.id, planId: plans[i].id),
                        icon: const Icon(Icons.delete_outline, size: 17, color: ObsidianColors.error),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOfferSchemesCard(
    BuildContext context,
    GymFlowNotifier notifier,
    GymBranch planGym,
  ) {
    final schemes = planGym.schemes;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('OFFER SCHEMES (${planGym.name})',
                          style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                      const SizedBox(height: 2),
                      const Text(
                        'Multi-month bundles available in Update Payment Status',
                        style: TextStyle(fontSize: 12, color: ObsidianColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _showSchemeDialog(
                    context,
                    notifier,
                    planGym.id,
                    plans: planGym.effectivePlans,
                  ),
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('Add Scheme'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (schemes.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ObsidianColors.surfaceBase,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: ObsidianColors.surfaceBorder),
                ),
                child: Text(
                  'No offer schemes yet. Add deals like "3-Month Offer • ₹1,200" for fast multi-month checkout.',
                  style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                ),
              )
            else
              for (var i = 0; i < schemes.length; i++) ...[
                Container(
                  margin: EdgeInsets.only(bottom: i == schemes.length - 1 ? 0 : 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceBase,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  schemes[i].name,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.success.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${schemes[i].durationMonths} MO',
                                    style: monoStyle(
                                      size: 9,
                                      color: ObsidianColors.success,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.surfaceContainer,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: ObsidianColors.surfaceBorder),
                                  ),
                                  child: Text(
                                    schemes[i].resolvedPlanName(planGym),
                                    style: monoStyle(
                                      size: 9,
                                      color: ObsidianColors.textPrimary,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Plan: ${schemes[i].resolvedPlanName(planGym)} • ₹${schemes[i].totalPrice.toStringAsFixed(0)} total (≈ ₹${schemes[i].effectiveMonthlyRate.toStringAsFixed(0)}/mo)',
                              style: monoStyle(size: 11, color: ObsidianColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit scheme',
                        icon: const Icon(Icons.edit_outlined, size: 17, color: ObsidianColors.textSecondary),
                        onPressed: () => _showSchemeDialog(
                          context,
                          notifier,
                          planGym.id,
                          plans: planGym.effectivePlans,
                          existing: schemes[i],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete scheme',
                        icon: const Icon(Icons.delete_outline, size: 17, color: ObsidianColors.error),
                        onPressed: () => notifier.removeGymScheme(
                          gymId: planGym.id,
                          schemeId: schemes[i].id,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Future<void> _showSchemeDialog(
    BuildContext context,
    GymFlowNotifier notifier,
    String gymId, {
    required List<GymPlan> plans,
    GymScheme? existing,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _SchemeEditorDialog(
        plans: plans,
        existing: existing,
        onSave: (name, planName, months, price) async {
          if (existing == null) {
            await notifier.addGymScheme(
              gymId: gymId,
              name: name,
              planName: planName,
              durationMonths: months,
              totalPrice: price,
            );
          } else {
            await notifier.updateGymScheme(
              gymId: gymId,
              scheme: existing,
              name: name,
              planName: planName,
              durationMonths: months,
              totalPrice: price,
            );
          }
        },
      ),
    );
  }

  Future<void> _showPlanDialog(
    BuildContext context,
    GymFlowNotifier notifier,
    String gymId, {
    GymPlan? existing,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _PlanEditorDialog(
        existing: existing,
        onSave: (name, fee) async {
          if (existing == null) {
            await notifier.addGymPlan(gymId: gymId, name: name, monthlyFee: fee);
          } else {
            await notifier.updateGymPlan(
              gymId: gymId,
              plan: existing,
              name: name,
              monthlyFee: fee,
            );
          }
        },
      ),
    );
  }
}

class _PlanEditorDialog extends StatefulWidget {
  final GymPlan? existing;
  final Future<void> Function(String name, double fee) onSave;

  const _PlanEditorDialog({
    this.existing,
    required this.onSave,
  });

  @override
  State<_PlanEditorDialog> createState() => _PlanEditorDialogState();
}

class _PlanEditorDialogState extends State<_PlanEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _feeCtrl;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _feeCtrl = TextEditingController(
      text: widget.existing != null
          ? widget.existing!.monthlyFee.toStringAsFixed(0)
          : '500',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      backgroundColor: ObsidianColors.surfaceContainer,
      title: Text(isEdit ? 'Edit Membership Plan' : 'Add Membership Plan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Plan Name *',
              hintText: 'e.g., Standard Plan',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _feeCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Monthly Fee (₹) *',
              hintText: 'e.g., 500',
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(_errorText!, style: const TextStyle(color: ObsidianColors.error, fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  final name = _nameCtrl.text.trim();
                  final fee = double.tryParse(_feeCtrl.text.trim());
                  if (name.isEmpty || fee == null || fee < 0) {
                    setState(() => _errorText = 'Enter a valid plan name and fee.');
                    return;
                  }
                  setState(() => _saving = true);
                  await widget.onSave(name, fee);
                  if (context.mounted) Navigator.pop(context);
                },
          child: Text(_saving ? 'Saving...' : (isEdit ? 'Save' : 'Add Plan')),
        ),
      ],
    );
  }
}

class _SchemeEditorDialog extends StatefulWidget {
  final List<GymPlan> plans;
  final GymScheme? existing;
  final Future<void> Function(
    String name,
    String planName,
    int durationMonths,
    double totalPrice,
  ) onSave;

  const _SchemeEditorDialog({
    required this.plans,
    this.existing,
    required this.onSave,
  });

  @override
  State<_SchemeEditorDialog> createState() => _SchemeEditorDialogState();
}

class _SchemeEditorDialogState extends State<_SchemeEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _monthsCtrl;
  late final TextEditingController _priceCtrl;
  late List<({String name, double? monthlyFee})> _planChoices;
  late String _selectedPlanName;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '3-Month Offer');
    _monthsCtrl = TextEditingController(
      text: (widget.existing?.durationMonths ?? 3).toString(),
    );
    _priceCtrl = TextEditingController(
      text: widget.existing != null
          ? widget.existing!.totalPrice.toStringAsFixed(0)
          : '1200',
    );
    final seenNames = <String>{};
    _planChoices = [];
    for (final p in widget.plans) {
      final trimmed = p.name.trim();
      if (trimmed.isNotEmpty && seenNames.add(trimmed.toLowerCase())) {
        _planChoices.add((name: trimmed, monthlyFee: p.monthlyFee));
      }
    }
    final existingPlan = widget.existing?.planName.trim() ?? '';
    if (existingPlan.isNotEmpty) {
      final matched = _planChoices
          .where((c) => c.name.trim().toLowerCase() == existingPlan.toLowerCase())
          .firstOrNull;
      if (matched != null) {
        _selectedPlanName = matched.name;
      } else {
        _planChoices = [
          (name: existingPlan, monthlyFee: null),
          ..._planChoices,
        ];
        _selectedPlanName = existingPlan;
      }
    } else if (_planChoices.isNotEmpty) {
      _selectedPlanName = _planChoices.first.name;
    } else {
      _planChoices = [(name: GymPlan.defaultPlanName, monthlyFee: GymPlan.defaultMonthlyFee)];
      _selectedPlanName = GymPlan.defaultPlanName;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _monthsCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      backgroundColor: ObsidianColors.surfaceContainer,
      title: Text(isEdit ? 'Edit Offer Scheme' : 'Add Offer Scheme'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Scheme Name *',
                hintText: 'e.g., 3-Month Offer',
              ),
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Plan Provided *',
                isDense: true,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const Key('scheme-editor-plan-dropdown'),
                  value: _selectedPlanName,
                  isExpanded: true,
                  isDense: true,
                  dropdownColor: ObsidianColors.surfaceContainer,
                  items: [
                    for (final c in _planChoices)
                      DropdownMenuItem(
                        value: c.name,
                        child: Text(
                          c.monthlyFee != null
                              ? '${c.name} • ₹${c.monthlyFee!.toStringAsFixed(0)}/mo'
                              : c.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedPlanName = val);
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _monthsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Months *',
                      hintText: '3',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Price (₹) *',
                      hintText: '1200',
                    ),
                  ),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(_errorText!, style: const TextStyle(color: ObsidianColors.error, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  final name = _nameCtrl.text.trim();
                  final months = int.tryParse(_monthsCtrl.text.trim());
                  final price = double.tryParse(_priceCtrl.text.trim());
                  if (name.isEmpty || months == null || months < 1 || price == null || price < 0) {
                    setState(() => _errorText = 'Enter valid name, months (>= 1), and price.');
                    return;
                  }
                  setState(() => _saving = true);
                  await widget.onSave(name, _selectedPlanName, months, price);
                  if (context.mounted) Navigator.pop(context);
                },
          child: Text(_saving ? 'Saving...' : (isEdit ? 'Save' : 'Add Scheme')),
        ),
      ],
    );
  }
}
