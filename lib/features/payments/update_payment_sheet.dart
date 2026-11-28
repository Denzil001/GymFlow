import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';
import '../../core/utils/billing_cycle_helper.dart';

class UpdatePaymentSheet extends ConsumerStatefulWidget {
  final GymMember member;

  const UpdatePaymentSheet({super.key, required this.member});

  @override
  ConsumerState<UpdatePaymentSheet> createState() => _UpdatePaymentSheetState();
}

class _UpdatePaymentSheetState extends ConsumerState<UpdatePaymentSheet> {
  String _mode = 'full'; // 'full' | 'partial' | 'waiver'
  String _coverageMode = 'single'; // 'single' | 'advance' | 'scheme'
  int _advanceMonths = 2;
  bool _waivePenalty = false;
  late TextEditingController _amountCtrl;
  late TextEditingController _waiverCtrl;
  final _noteCtrl = TextEditingController();
  final _amountFocusNode = FocusNode();
  String _method = 'UPI Direct';

  late GymPlan _baselinePlan;
  late GymPlan _selectedPlan;
  GymPlan? _autoUpgradedFrom;
  GymScheme? _selectedScheme;

  bool get _isAdvanceOnPaid => widget.member.status == MemberPaymentStatus.paid;
  double get _lateFee => _isAdvanceOnPaid ? 0.0 : widget.member.latePenalty;
  double get _alreadyPaid => _isAdvanceOnPaid ? 0.0 : widget.member.paidInCurrentCycle;

  double _baseChargeFor(GymPlan plan, GymScheme? scheme) {
    switch (_coverageMode) {
      case 'advance':
        return plan.monthlyFee * _advanceMonths;
      case 'scheme':
        return scheme?.totalPrice ?? plan.monthlyFee;
      case 'single':
      default:
        return plan.monthlyFee;
    }
  }

  double _openBalanceFor(GymPlan plan, GymScheme? scheme) {
    final base = _baseChargeFor(plan, scheme);
    return (base + _lateFee - _alreadyPaid).clamp(0.0, double.infinity);
  }

  double _waiverFor(double openBalance) {
    final raw = _mode == 'waiver'
        ? (double.tryParse(_waiverCtrl.text.trim()) ?? 0.0)
        : (_waivePenalty ? _lateFee : 0.0);
    return raw.clamp(0.0, openBalance);
  }

  void _syncFullAmount(List<GymScheme> schemes) {
    if (_mode != 'full') return;
    final scheme = _resolveActiveScheme(schemes);
    final open = _openBalanceFor(_selectedPlan, scheme);
    final net = (open - _waiverFor(open)).clamp(0.0, double.infinity);
    _amountCtrl.text = net.toStringAsFixed(0);
  }

  void _switchFullToPartial() {
    if (_mode == 'partial') {
      _amountFocusNode.requestFocus();
      return;
    }
    setState(() {
      _mode = 'partial';
      _waivePenalty = false;
      _amountCtrl.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _amountFocusNode.requestFocus();
    });
  }

  GymScheme? _resolveActiveScheme(List<GymScheme> schemes) {
    if (schemes.isEmpty) return null;
    if (_selectedScheme != null) {
      final match = schemes.where((s) => s.id == _selectedScheme!.id).firstOrNull;
      if (match != null) return match;
    }
    return schemes.first;
  }

  void _syncPlanFromScheme(
    GymScheme? scheme,
    List<GymPlan> planOptions,
    GymBranch? activeGym,
  ) {
    if (_coverageMode != 'scheme' || scheme == null) return;
    final targetName = scheme.resolvedPlanName(activeGym);
    final matched = planOptions
        .where((p) => p.name.trim().toLowerCase() == targetName.toLowerCase())
        .firstOrNull;
    _selectedPlan = matched ??
        GymPlan(
          id: 'scheme-plan-${scheme.id}',
          gymId: widget.member.gymId,
          name: targetName,
          monthlyFee: _baselinePlan.monthlyFee,
          sortOrder: -1,
        );
    _autoUpgradedFrom = null;
  }

  void _applyAutoPlanDetection(List<GymPlan> planOptions) {
    if (_coverageMode != 'single') {
      if (_autoUpgradedFrom != null) {
        _selectedPlan = _baselinePlan;
        _autoUpgradedFrom = null;
      }
      return;
    }
    final typed = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final baselineOpen = _openBalanceFor(_baselinePlan, null);
    final waiver = _waiverFor(baselineOpen);
    final effectiveCredit = (_alreadyPaid + typed + waiver - _lateFee).clamp(0.0, double.infinity);

    final upgraded = GymPlan.detectAutoUpgrade(
      availablePlans: planOptions,
      baselinePlan: _baselinePlan,
      effectiveAmount: effectiveCredit,
    );
    if (upgraded != null) {
      _selectedPlan = upgraded;
      _autoUpgradedFrom = _baselinePlan;
    } else if (_autoUpgradedFrom != null) {
      _selectedPlan = _baselinePlan;
      _autoUpgradedFrom = null;
    }
  }

  @override
  void initState() {
    super.initState();
    final activeGym = ref.read(gymFlowProvider).activeGym;
    final resolved = GymPlan.resolveForMember(activeGym, widget.member);
    _baselinePlan = resolved.selected;
    _selectedPlan = resolved.selected;
    final schemes = activeGym?.schemes ?? const <GymScheme>[];
    _selectedScheme = schemes.isNotEmpty ? schemes.first : null;

    final open = _openBalanceFor(_selectedPlan, _selectedScheme);
    _amountCtrl = TextEditingController(text: open.toStringAsFixed(0));
    _waiverCtrl = TextEditingController(
      text: widget.member.latePenalty > 0
          ? widget.member.latePenalty.toStringAsFixed(0)
          : '0',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _waiverCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeGym = ref.watch(gymFlowProvider).activeGym;
    final resolved = GymPlan.resolveForMember(activeGym, widget.member);
    final planOptions = [
      ...resolved.options,
      if (!resolved.options.any((p) => p.id == _selectedPlan.id)) _selectedPlan,
    ];
    final schemes = activeGym?.schemes ?? const <GymScheme>[];
    final activeScheme = _resolveActiveScheme(schemes);

    final lateFee = _lateFee;
    final alreadyPaid = _alreadyPaid;
    final base = _baseChargeFor(_selectedPlan, activeScheme);
    final openBalance = _openBalanceFor(_selectedPlan, activeScheme);
    final waiver = _waiverFor(openBalance);
    final netPayable = (openBalance - waiver).clamp(0.0, double.infinity);
    final typedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final paidToday = (_mode == 'full' ? netPayable : typedAmount).clamp(0.0, netPayable);
    final remaining = (netPayable - paidToday).clamp(0.0, double.infinity);
    final isSettled = remaining <= 0.01 && !(_coverageMode == 'scheme' && activeScheme == null);

    final durationMonths = _coverageMode == 'advance'
        ? _advanceMonths
        : (_coverageMode == 'scheme' && activeScheme != null ? activeScheme.durationMonths : 1);
    final now = DateTime.now();
    final renewalBase = (_isAdvanceOnPaid && widget.member.subscriptionEndAt.isAfter(now))
        ? widget.member.subscriptionEndAt
        : now;
    final previewEndAt = BillingCycleHelper.addMonthsAnchored(
      renewalBase,
      durationMonths,
      anchorDay: widget.member.joinedAt.day,
    );

    final rawAdvanceMultiple = (_baselinePlan.monthlyFee > 0 && _coverageMode == 'single')
        ? (typedAmount / _baselinePlan.monthlyFee).floor()
        : 0;
    final suggestAdvanceMonths =
        (_coverageMode == 'single' && typedAmount > netPayable + 0.01 && rawAdvanceMultiple >= 2)
            ? rawAdvanceMultiple.clamp(2, 24)
            : (_coverageMode == 'single' &&
                    _autoUpgradedFrom != null &&
                    _baselinePlan.monthlyFee > 0 &&
                    (typedAmount / _baselinePlan.monthlyFee) >= 2)
                ? (typedAmount / _baselinePlan.monthlyFee).floor().clamp(2, 24)
                : 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 18 + MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Update Payment Status',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${widget.member.fullName} • ${widget.member.planName}',
                          style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 10),

              // Switchable Plan Selector
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Membership Plan',
                  isDense: true,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const Key('payment-sheet-plan-dropdown'),
                    value: _selectedPlan.id,
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: ObsidianColors.surfaceContainer,
                    items: [
                      for (final p in planOptions)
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
                      final picked = planOptions.where((p) => p.id == selectedId).firstOrNull;
                      if (picked == null) return;
                      setState(() {
                        _baselinePlan = picked;
                        _selectedPlan = picked;
                        _autoUpgradedFrom = null;
                        _syncFullAmount(schemes);
                      });
                    },
                  ),
                ),
              ),
              if (_autoUpgradedFrom != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('payment-auto-upgrade-banner'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: ObsidianColors.success.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: ObsidianColors.success.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.trending_up, size: 16, color: ObsidianColors.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Auto-upgraded: ${_autoUpgradedFrom!.name} (₹${_autoUpgradedFrom!.monthlyFee.toStringAsFixed(0)}) → ${_selectedPlan.name} (₹${_selectedPlan.monthlyFee.toStringAsFixed(0)}/mo)',
                          style: monoStyle(
                            size: 11,
                            color: ObsidianColors.success,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),

              // Coverage Mode: Single Cycle vs Advance Months vs Offer Scheme
              SegmentedButton<String>(
                key: const Key('payment-coverage-segment'),
                segments: const [
                  ButtonSegment(value: 'single', label: Text('1 Month')),
                  ButtonSegment(value: 'advance', label: Text('Advance')),
                  ButtonSegment(value: 'scheme', label: Text('Scheme')),
                ],
                selected: {_coverageMode},
                onSelectionChanged: (sel) {
                  setState(() {
                    _coverageMode = sel.first;
                    if (_coverageMode == 'scheme') {
                      _syncPlanFromScheme(activeScheme, planOptions, activeGym);
                    } else if (_coverageMode != 'single') {
                      _selectedPlan = _baselinePlan;
                      _autoUpgradedFrom = null;
                    } else {
                      _selectedPlan = _baselinePlan;
                      _applyAutoPlanDetection(planOptions);
                    }
                    _syncFullAmount(schemes);
                  });
                },
              ),

              if (_coverageMode == 'advance') ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceBase,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'ADVANCE MONTHS ($_advanceMonths MO)',
                              style: monoStyle(size: 11, color: ObsidianColors.textMuted),
                            ),
                          ),
                          IconButton(
                            key: const Key('advance-months-dec'),
                            visualDensity: VisualDensity.compact,
                            onPressed: _advanceMonths > 2
                                ? () => setState(() {
                                      _advanceMonths--;
                                      _syncFullAmount(schemes);
                                    })
                                : null,
                            icon: const Icon(Icons.remove_circle_outline, size: 18),
                          ),
                          Text(
                            '$_advanceMonths',
                            style: monoStyle(size: 14, weight: FontWeight.w700),
                          ),
                          IconButton(
                            key: const Key('advance-months-inc'),
                            visualDensity: VisualDensity.compact,
                            onPressed: _advanceMonths < 24
                                ? () => setState(() {
                                      _advanceMonths++;
                                      _syncFullAmount(schemes);
                                    })
                                : null,
                            icon: const Icon(Icons.add_circle_outline, size: 18),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final m in [2, 3, 6, 12])
                            ChoiceChip(
                              label: Text('$m Mo', style: const TextStyle(fontSize: 12)),
                              selected: _advanceMonths == m,
                              onSelected: (_) => setState(() {
                                _advanceMonths = m;
                                _syncFullAmount(schemes);
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Covers $_advanceMonths months • Valid until ${DateFormat('MMM dd, yyyy').format(previewEndAt)}',
                        style: monoStyle(size: 11, color: ObsidianColors.success),
                      ),
                    ],
                  ),
                ),
              ],

              if (_coverageMode == 'scheme') ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceBase,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: schemes.isEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'No offer schemes configured for ${activeGym?.name ?? 'this gym'} yet.',
                              style: const TextStyle(fontSize: 12, color: ObsidianColors.textSecondary),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  context.go('/account');
                                },
                                icon: const Icon(Icons.settings_outlined, size: 15),
                                label: const Text('Create Scheme in Account'),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Offer Scheme',
                                isDense: true,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  key: const Key('payment-sheet-scheme-dropdown'),
                                  value: activeScheme?.id,
                                  isExpanded: true,
                                  isDense: true,
                                  dropdownColor: ObsidianColors.surfaceContainer,
                                  items: [
                                    for (final s in schemes)
                                      DropdownMenuItem(
                                        value: s.id,
                                        child: Text(
                                          '${s.name} • ${s.resolvedPlanName(activeGym)} (${s.durationMonths} Mo) • ₹${s.totalPrice.toStringAsFixed(0)}',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (id) {
                                    if (id == null) return;
                                    final picked = schemes.where((s) => s.id == id).firstOrNull;
                                    if (picked == null) return;
                                    setState(() {
                                      _selectedScheme = picked;
                                      _syncPlanFromScheme(picked, planOptions, activeGym);
                                      _syncFullAmount(schemes);
                                    });
                                  },
                                ),
                              ),
                            ),
                            if (activeScheme != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Provides ${activeScheme.resolvedPlanName(activeGym)} for ${activeScheme.durationMonths} months • Valid until ${DateFormat('MMM dd, yyyy').format(previewEndAt)}',
                                style: monoStyle(size: 11, color: ObsidianColors.success),
                              ),
                            ],
                          ],
                        ),
                ),
              ],

              const SizedBox(height: 10),
              SegmentedButton<String>(
                key: const Key('payment-mode-segment'),
                segments: const [
                  ButtonSegment(value: 'full', label: Text('Full')),
                  ButtonSegment(value: 'partial', label: Text('Partial')),
                  ButtonSegment(value: 'waiver', label: Text('Waiver')),
                ],
                selected: {_mode},
                onSelectionChanged: (sel) {
                  setState(() {
                    _mode = sel.first;
                    _waivePenalty = _mode == 'waiver' && lateFee > 0;
                    final updatedNet = (openBalance - _waiverFor(openBalance)).clamp(0.0, double.infinity);
                    if (_mode == 'full') {
                      _amountCtrl.text = updatedNet.toStringAsFixed(0);
                    } else if (_mode == 'partial' && (double.tryParse(_amountCtrl.text.trim()) ?? 0.0) >= updatedNet) {
                      _amountCtrl.clear();
                    }
                    _applyAutoPlanDetection(planOptions);
                  });
                },
              ),
              const SizedBox(height: 10),

              if (lateFee > 0 && _mode != 'waiver')
                CheckboxListTile(
                  value: _waivePenalty,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Waive Late Penalty (₹${lateFee.toStringAsFixed(0)})', style: const TextStyle(fontSize: 13)),
                  onChanged: (val) {
                    setState(() {
                      _waivePenalty = val ?? false;
                      _applyAutoPlanDetection(planOptions);
                      _syncFullAmount(schemes);
                    });
                  },
                ),

              if (_mode == 'waiver') ...[
                TextField(
                  controller: _waiverCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Waiver / Discount Amount (₹)'),
                  onChanged: (_) => setState(() => _applyAutoPlanDetection(planOptions)),
                ),
                const SizedBox(height: 10),
              ],

              TextField(
                key: const Key('payment-amount-field'),
                controller: _amountCtrl,
                focusNode: _amountFocusNode,
                readOnly: _mode == 'full',
                keyboardType: TextInputType.number,
                onTap: _mode == 'full' ? _switchFullToPartial : null,
                decoration: InputDecoration(
                  labelText: _mode == 'full'
                      ? 'Amount Received Now (₹) • Locked to Full'
                      : 'Amount Received Now (₹)',
                  hintText: _mode == 'partial'
                      ? 'Due ₹${netPayable.toStringAsFixed(0)} • partial or higher for upgrade'
                      : null,
                  suffixIcon: _mode == 'full'
                      ? TextButton.icon(
                          key: const Key('payment-amount-edit-btn'),
                          onPressed: _switchFullToPartial,
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Edit'),
                        )
                      : null,
                ),
                onChanged: (_) => setState(() => _applyAutoPlanDetection(planOptions)),
              ),

              if (suggestAdvanceMonths >= 2) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: ObsidianColors.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Paying for $suggestAdvanceMonths months on ${_baselinePlan.name} instead?',
                          style: const TextStyle(fontSize: 11, color: ObsidianColors.textSecondary),
                        ),
                      ),
                      TextButton(
                        key: const Key('switch-to-advance-btn'),
                        onPressed: () {
                          setState(() {
                            _coverageMode = 'advance';
                            _advanceMonths = suggestAdvanceMonths;
                            _selectedPlan = _baselinePlan;
                            _autoUpgradedFrom = null;
                          });
                        },
                        child: Text('Switch to $suggestAdvanceMonths Mo'),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ObsidianColors.surfaceBase,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ObsidianColors.surfaceBorder),
                ),
                child: Column(
                  children: [
                    _RowLine(
                      _coverageMode == 'advance'
                          ? '${_selectedPlan.name} × $_advanceMonths Mo'
                          : (_coverageMode == 'scheme' && activeScheme != null
                              ? '${activeScheme.name} (${activeScheme.resolvedPlanName(activeGym)} • ${activeScheme.durationMonths} Mo)'
                              : 'Cycle Plan Fee (${_selectedPlan.name})'),
                      '₹${base.toStringAsFixed(2)}',
                    ),
                    if (lateFee > 0) _RowLine('Late Penalty', '+₹${lateFee.toStringAsFixed(2)}'),
                    if (alreadyPaid > 0)
                      _RowLine('Already Paid This Cycle', '-₹${alreadyPaid.toStringAsFixed(2)}', color: ObsidianColors.success),
                    if (alreadyPaid > 0)
                      _RowLine('Current Balance Due', '₹${openBalance.toStringAsFixed(2)}', bold: true),
                    if (waiver > 0)
                      _RowLine('Waiver Applied', '-₹${waiver.toStringAsFixed(2)}', color: ObsidianColors.success),
                    _RowLine('Paying Today', '-₹${paidToday.toStringAsFixed(2)}'),
                    const Divider(),
                    _RowLine(
                      'Remaining Balance',
                      '₹${remaining.toStringAsFixed(2)}',
                      color: isSettled ? ObsidianColors.success : ObsidianColors.warning,
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'UPI Direct', label: Text('UPI')),
                  ButtonSegment(value: 'Cash', label: Text('Cash')),
                  ButtonSegment(value: 'Card', label: Text('Card')),
                ],
                selected: {_method},
                onSelectionChanged: (s) => setState(() => _method = s.first),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(labelText: 'Internal Ledger Note (Optional)'),
              ),
              const SizedBox(height: 14),

              FilledButton(
                key: const Key('payment-submit-btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: ObsidianColors.primary,
                  foregroundColor: ObsidianColors.surface,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () {
                  if (_coverageMode == 'scheme' && activeScheme == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Create or select an offer scheme first.')),
                    );
                    return;
                  }
                  if (paidToday <= 0 && !(waiver > 0 && isSettled)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Enter an amount received today.')),
                    );
                    return;
                  }

                  final planChanged =
                      _selectedPlan.name.trim() != widget.member.planName.trim() ||
                          (_selectedPlan.monthlyFee - widget.member.monthlyFee).abs() > 0.01;
                  final activeSchemePlan = activeScheme?.resolvedPlanName(activeGym);
                  final cycleLabelOverride = _coverageMode == 'advance'
                      ? 'Advance $_advanceMonths Mo (${now.month}/${now.year})'
                      : (_coverageMode == 'scheme' && activeScheme != null
                          ? '${activeScheme.name} • $activeSchemePlan (${activeScheme.durationMonths} Mo)'
                          : null);
                  final needsTotalOverride = _coverageMode != 'single' || planChanged;

                  final defaultNote = _coverageMode == 'scheme' && activeScheme != null
                      ? '${activeScheme.name} • $activeSchemePlan (${activeScheme.durationMonths} mo)'
                      : (_coverageMode == 'advance'
                          ? 'Advance payment ($_advanceMonths mo)'
                          : (isSettled ? 'Settled at desk' : 'Partial payment at desk'));

                  ref.read(gymFlowProvider.notifier).recordPayment(
                        memberId: widget.member.id,
                        baseAmount: base,
                        lateFee: lateFee,
                        waiverAmount: waiver,
                        amountPaid: paidToday,
                        method: _method,
                        note: _noteCtrl.text.trim().isEmpty ? defaultNote : _noteCtrl.text.trim(),
                        updatedPlanName: planChanged ? _selectedPlan.name : null,
                        updatedMonthlyFee: planChanged ? _selectedPlan.monthlyFee : null,
                        cycleTotalOverride: needsTotalOverride ? openBalance : null,
                        durationMonths: durationMonths,
                        cycleLabelOverride: cycleLabelOverride,
                      );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isSettled
                            ? 'Settled ₹${paidToday.toStringAsFixed(0)} for ${widget.member.fullName}'
                            : 'Recorded partial ₹${paidToday.toStringAsFixed(0)} • ₹${remaining.toStringAsFixed(0)} remaining',
                      ),
                    ),
                  );
                },
                child: Text(
                  isSettled
                      ? 'SETTLE BALANCE (₹${paidToday.toStringAsFixed(0)})'
                      : 'RECORD PARTIAL (₹${paidToday.toStringAsFixed(0)})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowLine extends StatelessWidget {
  final String left;
  final String right;
  final Color? color;
  final bool bold;

  const _RowLine(this.left, this.right, {this.color, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              left,
              style: TextStyle(color: color ?? ObsidianColors.textMuted, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(right, style: monoStyle(size: 12, color: color ?? ObsidianColors.textPrimary, weight: bold ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }
}
