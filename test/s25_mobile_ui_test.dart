import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gymflow/core/models/gymflow_models.dart';
import 'package:gymflow/core/state/gymflow_state.dart';
import 'package:gymflow/core/theme/obsidian_theme.dart';
import 'package:gymflow/main.dart';

GymFlowState _fixture() {
  final now = DateTime.now();
  return GymFlowState(
    isLoading: false,
    isSignedIn: true,
    trainer: const TrainerProfile(
      id: 'user-1',
      fullName: 'Alex Mercer',
      email: 'alex.mercer@gymflow.app',
      roleLabel: 'Owner / Trainer',
    ),
    gyms: const [
      GymBranch(
        id: 'gym-1',
        name: 'Downtown Iron Club',
        city: 'Bengaluru',
        defaultMonthlyFee: 65,
        whatsappProvider: WhatsAppProvider.metaCloud,
        whatsappSenderNumber: '+91 80 4120 9900',
        autoRemindersEnabled: true,
        reminderTemplate: 'Hi {{member_name}}, due ₹{{amount}}',
      ),
      GymBranch(
        id: 'gym-2',
        name: 'Zen Club Westside',
        city: 'Bengaluru',
        defaultMonthlyFee: 65,
        whatsappProvider: WhatsAppProvider.twilio,
        whatsappSenderNumber: '+91 80 4120 9901',
        autoRemindersEnabled: true,
        reminderTemplate: 'Hi {{member_name}}, due ₹{{amount}}',
      ),
    ],
    activeGymId: 'gym-1',
    members: [
      GymMember(
        id: 'm-1',
        gymId: 'gym-1',
        memberCode: 'GF-8842',
        fullName: 'Marcus Vance',
        phone: '+91 98450 12890',
        whatsappOptIn: true,
        planName: 'Iron Elite (Full Access)',
        monthlyFee: 50,
        latePenalty: 15,
        joinedAt: now.subtract(const Duration(days: 400)),
        lastPaidAt: now.subtract(const Duration(days: 71)),
        subscriptionEndAt: now.subtract(const Duration(days: 41)),
        status: MemberPaymentStatus.due,
      ),
      GymMember(
        id: 'm-2',
        gymId: 'gym-1',
        memberCode: 'GF-84029',
        fullName: 'Aaron Brooks',
        phone: '+91 98111 23456',
        whatsappOptIn: true,
        planName: 'Barbell Pro',
        monthlyFee: 85,
        latePenalty: 0,
        joinedAt: now.subtract(const Duration(days: 26)),
        lastPaidAt: now.subtract(const Duration(days: 26)),
        subscriptionEndAt: now.add(const Duration(days: 4)),
        status: MemberPaymentStatus.paid,
      ),
    ],
    subscription: MaintenanceSubscription(
      planName: 'GymFlow Standard',
      monthlyBase: 500,
      gstPercent: 18,
      isAnnual: false,
      isActive: true,
      whatsappQuotaUsed: 184,
      whatsappQuotaLimit: 1000,
      renewsAt: now.add(const Duration(days: 20)),
    ),
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  const dir = r'C:\Users\USER\.gemini\antigravity\brain\49b729cb-e5a8-4b47-956d-27dd8424893c\scratch\goal_verify';
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$dir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(byteData!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  ObsidianThemeConfig.useGoogleFonts = false;

  testWidgets('Verify all 10 Stitch pages across S25 (360x780), Tablet (768x1024) & Desktop (1280x800)', (tester) async {
    for (final vp in [(360.0, 780.0, 's25'), (768.0, 1024.0, 'tablet'), (1280.0, 800.0, 'desktop')]) {
      tester.view.physicalSize = Size(vp.$1, vp.$2);
      tester.view.devicePixelRatio = 1.0;

      // 1. Login
      final loginKey = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('login_${vp.$3}'),
          overrides: [gymFlowProvider.overrideWith((_) => GymFlowNotifier(listenAuth: false))],
          child: RepaintBoundary(key: loginKey, child: const GymFlowApp()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CONTINUE WITH GOOGLE'), findsOneWidget);
      expect(find.textContaining('Demo Mode'), findsNothing);
      await _capture(tester, loginKey, '01_login_${vp.$3}');

      // 2. Signed-in 9 pages
      final appKey = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('app_${vp.$3}'),
          overrides: [
            gymFlowProvider.overrideWith((_) => GymFlowNotifier(initialState: _fixture(), listenAuth: false)),
          ],
          child: RepaintBoundary(key: appKey, child: const GymFlowApp()),
        ),
      );
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '02_members_${vp.$3}');

      // Analytics
      await tester.tap(find.byIcon(Icons.bar_chart_rounded).first);
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '03_analytics_${vp.$3}');

      // Import
      await tester.tap(find.byIcon(Icons.post_add_rounded).first);
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '04_import_${vp.$3}');

      // Account
      await tester.tap(find.byIcon(Icons.account_circle_outlined).first);
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '05_account_${vp.$3}');

      // Subscription Renewal
      await tester.ensureVisible(find.text('Manage Plan & Billing'));
      await tester.tap(find.text('Manage Plan & Billing'));
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '06_subscription_${vp.$3}');
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();

      // Member Details
      await tester.tap(find.byIcon(Icons.fitness_center).last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Marcus Vance').first);
      await tester.tap(find.text('Marcus Vance').first);
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '07_member_details_${vp.$3}');

      // Payment History
      await tester.ensureVisible(find.text('VIEW PAYMENT HISTORY  →'));
      await tester.tap(find.text('VIEW PAYMENT HISTORY  →'));
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '08_payment_history_${vp.$3}');
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();

      // Status History
      await tester.ensureVisible(find.text('VIEW STATUS AUDIT HISTORY  →'));
      await tester.tap(find.text('VIEW STATUS AUDIT HISTORY  →'));
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '09_status_history_${vp.$3}');
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();

      // Update Payment Sheet
      await tester.ensureVisible(find.text('Mark as Paid'));
      await tester.tap(find.text('Mark as Paid'));
      await tester.pumpAndSettle();
      await _capture(tester, appKey, '10_update_payment_${vp.$3}');
    }
    tester.view.resetPhysicalSize();
  });
}
