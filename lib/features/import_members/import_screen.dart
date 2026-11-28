import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/gymflow_models.dart';
import '../../core/services/excel_service.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';
import '../../core/utils/billing_cycle_helper.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  static const _customPlanValue = '__custom__';

  String _mode = 'manual';
  String? _selectedPlanId;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _planCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(text: DateTime.now().toIso8601String().split('T').first);
  bool _isPaidUpToDate = true;
  int _lastPaidMonthsAgo = 1;
  bool _optIn = true;

  String? _pickedFileName;
  ExcelImportPreview? _preview;

  @override
  void initState() {
    super.initState();
    final primary = ref.read(gymFlowProvider).activeGym?.primaryPlan ??
        GymPlan.standardDefaultFor('');
    _selectedPlanId = primary.id;
    _planCtrl.text = primary.name;
    _feeCtrl.text = primary.monthlyFee.toStringAsFixed(0);
    _dateCtrl.addListener(_onJoinDateChanged);
  }

  void _onJoinDateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _dateCtrl.removeListener(_onJoinDateChanged);
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _planCtrl.dispose();
    _feeCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<GymFlowState>(gymFlowProvider, (prev, next) {
      final nextGym = next.activeGym;
      if (nextGym == null) return;
      final plans = nextGym.effectivePlans;
      if (prev?.activeGymId != next.activeGymId || _selectedPlanId == null) {
        final primary = plans.first;
        setState(() {
          _selectedPlanId = primary.id;
          _planCtrl.text = primary.name;
          _feeCtrl.text = primary.monthlyFee.toStringAsFixed(0);
        });
        return;
      }
      if (_selectedPlanId != _customPlanValue) {
        final match = plans.where((p) => p.id == _selectedPlanId).firstOrNull;
        if (match != null) {
          final feeText = match.monthlyFee.toStringAsFixed(0);
          if (_planCtrl.text != match.name || _feeCtrl.text != feeText) {
            setState(() {
              _planCtrl.text = match.name;
              _feeCtrl.text = feeText;
            });
          }
        } else {
          final primary = plans.first;
          setState(() {
            _selectedPlanId = primary.id;
            _planCtrl.text = primary.name;
            _feeCtrl.text = primary.monthlyFee.toStringAsFixed(0);
          });
        }
      }
    });

    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final activeGym = state.activeGym;
    final plans = activeGym?.effectivePlans ?? [GymPlan.standardDefaultFor('')];
    final effectiveSelectedId = (_selectedPlanId == _customPlanValue ||
            plans.any((p) => p.id == _selectedPlanId))
        ? _selectedPlanId!
        : plans.first.id;

    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.all(width < 380 ? 12 : 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('ADD / ROSTERS', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                const SizedBox(height: 4),
                Text(
                  'Adding to ${state.activeGym?.name ?? 'Active Gym'}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),

                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'manual', icon: Icon(Icons.person_add_alt), label: Text('Manual Entry')),
                    ButtonSegment(value: 'excel', icon: Icon(Icons.table_chart_outlined), label: Text('Excel / CSV')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
                const SizedBox(height: 16),

                if (_mode == 'manual')
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Add New Member', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              Text('SPEC // 01', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Quickly register an individual member to your GymFlow roster.',
                            style: TextStyle(color: ObsidianColors.textMuted, fontSize: 12),
                          ),
                          const SizedBox(height: 14),
                          Text('FULL NAME *', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                          const SizedBox(height: 4),
                          TextField(controller: _nameCtrl, decoration: const InputDecoration(hintText: 'Enter full legal name', isDense: true)),
                          const SizedBox(height: 12),
                          Text('PHONE NUMBER *', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            maxLength: 10,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            decoration: const InputDecoration(
                              hintText: '9845000000',
                              counterText: '',
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('MEMBERSHIP PLAN', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                              InkWell(
                                onTap: () => context.go('/account'),
                                child: Text(
                                  'Manage',
                                  style: monoStyle(size: 10, color: ObsidianColors.primary),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          InputDecorator(
                            decoration: const InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: effectiveSelectedId,
                                isExpanded: true,
                                isDense: true,
                                dropdownColor: ObsidianColors.surfaceContainer,
                                items: [
                                  for (final p in plans)
                                    DropdownMenuItem(
                                      value: p.id,
                                      child: Text(
                                        '${p.name} (₹${p.monthlyFee.toStringAsFixed(0)}/mo)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  const DropdownMenuItem(
                                    value: _customPlanValue,
                                    child: Text('Custom Plan...'),
                                  ),
                                ],
                                onChanged: (val) {
                                  if (val == null) return;
                                  setState(() {
                                    _selectedPlanId = val;
                                    if (val == _customPlanValue) {
                                      _planCtrl.clear();
                                    } else {
                                      final picked = plans.firstWhere((p) => p.id == val);
                                      _planCtrl.text = picked.name;
                                      _feeCtrl.text = picked.monthlyFee.toStringAsFixed(0);
                                    }
                                  });
                                },
                              ),
                            ),
                          ),
                          if (effectiveSelectedId == _customPlanValue) ...[
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (context, c) {
                                final stack = c.maxWidth < 400;
                                final customNameField = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('CUSTOM PLAN NAME *', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                                    const SizedBox(height: 4),
                                    TextField(
                                      controller: _planCtrl,
                                      decoration: const InputDecoration(hintText: 'e.g., Personal Training', isDense: true),
                                    ),
                                  ],
                                );
                                final customFeeField = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('MONTHLY FEE (₹) *', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                                    const SizedBox(height: 4),
                                    TextField(
                                      controller: _feeCtrl,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                      decoration: const InputDecoration(hintText: 'e.g., 1200', isDense: true),
                                    ),
                                  ],
                                );
                                if (stack) {
                                  return Column(children: [customNameField, const SizedBox(height: 12), customFeeField]);
                                }
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: customNameField),
                                    const SizedBox(width: 10),
                                    Expanded(child: customFeeField),
                                  ],
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text('DATE OF JOINING (YYYY-MM-DD)', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _dateCtrl,
                            decoration: InputDecoration(
                              hintText: 'YYYY-MM-DD',
                              isDense: true,
                              suffixIcon: IconButton(
                                tooltip: 'Pick join date',
                                icon: const Icon(Icons.calendar_today_outlined, size: 17),
                                onPressed: () async {
                                  final initial = DateTime.tryParse(_dateCtrl.text.trim()) ?? DateTime.now();
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: initial,
                                    firstDate: DateTime(2015),
                                    lastDate: DateTime.now().add(const Duration(days: 30)),
                                  );
                                  if (picked != null && mounted) {
                                    _dateCtrl.text = picked.toIso8601String().split('T').first;
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('INITIAL BILLING STATUS', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                          const SizedBox(height: 6),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: true, label: Text('Paid (Up to Date)')),
                              ButtonSegment(value: false, label: Text('Currently Due')),
                            ],
                            selected: {_isPaidUpToDate},
                            onSelectionChanged: (s) => setState(() => _isPaidUpToDate = s.first),
                          ),
                          if (!_isPaidUpToDate) ...[
                            const SizedBox(height: 12),
                            Text('LAST PAYMENT WAS HOW MANY MONTHS AGO?', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                for (final m in [1, 2, 3, 6])
                                  ChoiceChip(
                                    label: Text('$m mo${m == 1 ? '' : 's'}', style: const TextStyle(fontSize: 12)),
                                    selected: _lastPaidMonthsAgo == m,
                                    onSelected: (_) => setState(() => _lastPaidMonthsAgo = m),
                                  ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.surfaceBase,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: ObsidianColors.surfaceBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Decrease months',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: _lastPaidMonthsAgo > 1
                                            ? () => setState(() => _lastPaidMonthsAgo--)
                                            : null,
                                        icon: const Icon(Icons.remove, size: 16),
                                      ),
                                      Text(
                                        '$_lastPaidMonthsAgo mo${_lastPaidMonthsAgo == 1 ? '' : 's'}',
                                        style: monoStyle(size: 12, weight: FontWeight.w600),
                                      ),
                                      IconButton(
                                        tooltip: 'Increase months',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: _lastPaidMonthsAgo < 36
                                            ? () => setState(() => _lastPaidMonthsAgo++)
                                            : null,
                                        icon: const Icon(Icons.add, size: 16),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          _BillingCyclePreviewBox(
                            joinedAt: DateTime.tryParse(_dateCtrl.text.trim()) ?? DateTime.now(),
                            isPaidUpToDate: _isPaidUpToDate,
                            lastPaidMonthsAgo: _lastPaidMonthsAgo,
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _optIn,
                            title: const Text('WhatsApp Reminders Opt-In', style: TextStyle(fontSize: 13)),
                            onChanged: (v) => setState(() => _optIn = v),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ObsidianColors.primary,
                              foregroundColor: ObsidianColors.surface,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () {
                              final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
                              if (_nameCtrl.text.trim().isEmpty || phoneDigits.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Name and Phone are required.')),
                                );
                                return;
                              }
                              if (phoneDigits.length > 10) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Phone number cannot exceed 10 digits.')),
                                );
                                return;
                              }
                              final isCustom = effectiveSelectedId == _customPlanValue;
                              final pickedPlan = plans.where((p) => p.id == effectiveSelectedId).firstOrNull;
                              final customFee = double.tryParse(_feeCtrl.text.trim());
                              if (isCustom && (_planCtrl.text.trim().isEmpty || customFee == null || customFee < 0)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Enter a custom plan name and valid monthly fee.')),
                                );
                                return;
                              }
                              final resolvedPlanName = isCustom
                                  ? _planCtrl.text.trim()
                                  : (pickedPlan?.name ?? GymPlan.defaultPlanName);
                              final resolvedFee = isCustom
                                  ? customFee!
                                  : (pickedPlan?.monthlyFee ?? GymPlan.defaultMonthlyFee);
                              notifier.addMember(
                                fullName: _nameCtrl.text,
                                phone: phoneDigits,
                                planName: resolvedPlanName,
                                monthlyFee: resolvedFee,
                                joinedAt: DateTime.tryParse(_dateCtrl.text.trim()) ?? DateTime.now(),
                                whatsappOptIn: _optIn,
                                isPaidUpToDate: _isPaidUpToDate,
                                lastPaidMonthsAgo: _lastPaidMonthsAgo,
                              );
                              _nameCtrl.clear();
                              _phoneCtrl.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Member added!')),
                              );
                              context.go('/members');
                            },
                            icon: const Icon(Icons.check_circle_outline, size: 17),
                            label: Text('SAVE MEMBER', style: monoStyle(size: 12, color: ObsidianColors.surface, weight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Bulk Spreadsheet Import', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              Text('SPEC // 02', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Your import spreadsheet (.xlsx or .csv) should follow this exact column format. Download the sample template below to get started.',
                            style: TextStyle(color: ObsidianColors.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfaceBase,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: ObsidianColors.surfaceBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('REQUIRED SHEET FORMAT (HEADER + ROWS)', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                                const SizedBox(height: 8),
                                Text(
                                  '1. Name *  •  2. Phone (10 digits) *  •  3. Plan  •  4. Monthly Fee  •  5. Joined (YYYY-MM-DD)  •  6. Status (Paid / Due)  •  7. Last Paid Months Ago',
                                  style: monoStyle(size: 11, color: ObsidianColors.textPrimary),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '• Blank Plan / Fee uses your gym\'s default plan.\n'
                                  '• Past Joined dates default to Paid (Up to Date) anchored to their renewal day (unless Status is "Due").',
                                  style: TextStyle(color: ObsidianColors.textMuted, fontSize: 11, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfaceBase,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: ObsidianColors.surfaceBorder),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.cloud_upload_outlined, size: 32, color: ObsidianColors.textMuted),
                                const SizedBox(height: 8),
                                Text(_pickedFileName ?? 'Choose .xlsx or .csv member sheet', style: const TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        final bytes = ExcelMemberService.buildImportTemplateXlsx(
                                          defaultPlan: activeGym?.primaryPlan,
                                        );
                                        if (bytes == null) return;
                                        try {
                                          await FilePicker.platform.saveFile(
                                            dialogTitle: 'Save GymFlow Import Template',
                                            fileName: 'gymflow_import_template.xlsx',
                                            type: FileType.custom,
                                            allowedExtensions: ['xlsx'],
                                            bytes: Uint8List.fromList(bytes),
                                          );
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Template prepared (gymflow_import_template.xlsx)')),
                                          );
                                        } catch (e) {
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Could not save template: $e')),
                                          );
                                        }
                                      },
                                      icon: const Icon(Icons.download_outlined, size: 16),
                                      label: const Text('DOWNLOAD TEMPLATE'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        final res = await FilePicker.platform.pickFiles(
                                          type: FileType.custom,
                                          allowedExtensions: ['xlsx', 'csv'],
                                          withData: true,
                                        );
                                        if (res == null || res.files.single.bytes == null) return;
                                        final file = res.files.single;
                                        final parsed = ExcelMemberService.parseBytes(
                                          bytes: file.bytes!,
                                          fileName: file.name,
                                          gymId: state.activeGymId,
                                          defaultPlan: activeGym?.primaryPlan,
                                        );
                                        setState(() {
                                          _pickedFileName = file.name;
                                          _preview = parsed;
                                        });
                                      },
                                      icon: const Icon(Icons.folder_open, size: 16),
                                      label: const Text('CHOOSE FILE'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (_preview != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              'Validated ${_preview!.validMembers.length} member(s) • ${_preview!.warnings.length} warning(s)',
                              style: monoStyle(size: 12, color: ObsidianColors.success),
                            ),
                            for (final w in _preview!.warnings.take(5))
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(w, style: const TextStyle(color: ObsidianColors.warning, fontSize: 12)),
                              ),
                            const SizedBox(height: 14),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: ObsidianColors.primary,
                                foregroundColor: ObsidianColors.surface,
                              ),
                              onPressed: _preview!.validMembers.isEmpty
                                  ? null
                                  : () {
                                      notifier.bulkImportMembers(_preview!.validMembers);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Imported ${_preview!.validMembers.length} members!')),
                                      );
                                      context.go('/members');
                                    },
                              child: Text('IMPORT ${_preview!.validMembers.length} MEMBERS'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BillingCyclePreviewBox extends StatelessWidget {
  final DateTime joinedAt;
  final bool isPaidUpToDate;
  final int lastPaidMonthsAgo;

  const _BillingCyclePreviewBox({
    required this.joinedAt,
    required this.isPaidUpToDate,
    required this.lastPaidMonthsAgo,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cycle = BillingCycleHelper.resolveInitialCycle(
      joinedAt: joinedAt,
      today: now,
      assumePaidUpToDate: isPaidUpToDate,
      lastPaidMonthsAgo: lastPaidMonthsAgo,
    );
    final fmt = DateFormat('MMM dd, yyyy');
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(
      cycle.subscriptionEndAt.year,
      cycle.subscriptionEndAt.month,
      cycle.subscriptionEndAt.day,
    );
    final daysDiff = end.difference(today).inDays;
    final statusBadge = cycle.status == MemberPaymentStatus.due || daysDiff < 0
        ? (daysDiff == 0 ? 'Due today' : '${daysDiff.abs()}d overdue')
        : 'Expires in ${daysDiff}d';

    final color = cycle.status == MemberPaymentStatus.due
        ? ObsidianColors.error
        : ObsidianColors.success;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceBase,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                cycle.status == MemberPaymentStatus.due
                    ? Icons.event_busy_outlined
                    : Icons.event_available_outlined,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  cycle.status == MemberPaymentStatus.paid
                      ? 'ACTIVE CYCLE: ${fmt.format(cycle.lastPaidAt!)} → ${fmt.format(cycle.subscriptionEndAt)} ($statusBadge)'
                      : 'DUE SINCE: ${fmt.format(cycle.subscriptionEndAt)} ($statusBadge)',
                  style: monoStyle(size: 10, color: color, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Renewal anchored to day ${joinedAt.day} monthly • Correctable anytime in Member Details',
            style: const TextStyle(fontSize: 11, color: ObsidianColors.textMuted),
          ),
        ],
      ),
    );
  }
}
