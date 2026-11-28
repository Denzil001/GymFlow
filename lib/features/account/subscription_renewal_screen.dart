import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/gymflow_state.dart';
import '../../core/theme/obsidian_theme.dart';

class SubscriptionRenewalScreen extends ConsumerStatefulWidget {
  const SubscriptionRenewalScreen({super.key});

  @override
  ConsumerState<SubscriptionRenewalScreen> createState() => _SubscriptionRenewalScreenState();
}

class _SubscriptionRenewalScreenState extends ConsumerState<SubscriptionRenewalScreen> {
  String _paymentEngine = 'upi';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gymFlowProvider);
    final notifier = ref.read(gymFlowProvider.notifier);
    final sub = state.subscription;
    final isAnnual = sub?.isAnnual ?? false;
    final subtotal = sub?.subtotal ?? 500.0;
    final gst = sub?.gstAmount ?? 90.0;
    final total = sub?.totalPayable ?? 590.0;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 800;

    final leftSection = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ACTIVE DEPLOYMENT PROFILE', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Text(
                  'GymFlow Standard\nMaintenance Plan',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('₹${subtotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                    Text(isAnnual ? '/ YEAR + GST' : '/ MONTH + GST', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('INCLUDED INFRASTRUCTURE & SERVICES', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                final itemW = c.maxWidth >= 460 ? (c.maxWidth - 10) / 2 : c.maxWidth;
                const features = [
                  ('Unlimited Member Registry', 'Zero member cap across your owned gyms'),
                  ('Automated WhatsApp Alerts', 'Meta Cloud API or Twilio template delivery'),
                  ('Multi-Branch Cloud Sync', 'Seamless switching between branches'),
                  ('Receivables & Aging Analytics', 'Live collection progress & due aging'),
                  ('Excel Import & Export', 'Bulk .xlsx / .csv roster onboarding'),
                  ('Audit & Payment Ledger', 'Full, partial, and waiver tracking'),
                ];
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final f in features)
                      Container(
                        width: itemW,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfaceBase,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ObsidianColors.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.check_circle_outline, size: 14, color: ObsidianColors.success),
                                const SizedBox(width: 6),
                                Expanded(child: Text(f.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(f.$2, style: const TextStyle(color: ObsidianColors.textMuted, fontSize: 11)),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );

    final rightSection = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ORDER SUMMARY', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 6),
            Text('GymFlow Standard (${isAnnual ? 'Annual' : 'Monthly'})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            _PriceRow('Subscription Subtotal', '₹${subtotal.toStringAsFixed(2)}'),
            _PriceRow('Integrated GST (${sub?.gstPercent.toStringAsFixed(0) ?? '18'}%)', '₹${gst.toStringAsFixed(2)}'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ObsidianColors.surfaceBase,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: ObsidianColors.surfaceBorder),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('TOTAL DUE', style: monoStyle(size: 11, color: ObsidianColors.textMuted)),
                  Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text('SELECT PAYMENT ENGINE', style: monoStyle(size: 10, color: ObsidianColors.textMuted)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'upi', label: Text('UPI Mandate')),
                ButtonSegment(value: 'card', label: Text('Card / NetBanking')),
              ],
              selected: {_paymentEngine},
              onSelectionChanged: (s) => setState(() => _paymentEngine = s.first),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ObsidianColors.primary,
                foregroundColor: ObsidianColors.surface,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Payment gateway pending setup — ₹${total.toStringAsFixed(0)} (${_paymentEngine.toUpperCase()})')),
                );
              },
              icon: const Icon(Icons.lock_outline, size: 17),
              label: Text(
                'SUBSCRIBE & ACTIVATE ₹${total.toStringAsFixed(0)}',
                style: monoStyle(size: 12, color: ObsidianColors.surface, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: ObsidianColors.surface,
        title: const Text('Subscription & Plan Renewal'),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(width < 380 ? 12 : 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1060),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('UNLOCK FULL ACCESS TO GYMFLOW', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                        SizedBox(height: 4),
                        Text(
                          'Monthly maintenance fee covering WhatsApp Business API & cloud sync.',
                          style: TextStyle(color: ObsidianColors.textMuted, fontSize: 13),
                        ),
                      ],
                    ),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Monthly (₹500)')),
                        ButtonSegment(value: true, label: Text('Annual (2 Mo Free)')),
                      ],
                      selected: {isAnnual},
                      onSelectionChanged: (s) => notifier.toggleSubscriptionBillingCycle(s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: leftSection),
                      const SizedBox(width: 16),
                      Expanded(flex: 5, child: rightSection),
                    ],
                  )
                else ...[
                  leftSection,
                  const SizedBox(height: 14),
                  rightSection,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;

  const _PriceRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: ObsidianColors.textSecondary, fontSize: 13))),
          Text(value, style: monoStyle(size: 13, weight: FontWeight.w500)),
        ],
      ),
    );
  }
}
