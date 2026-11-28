import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gymflow/core/models/gymflow_models.dart';
import 'package:gymflow/core/services/excel_service.dart';
import 'package:gymflow/core/state/gymflow_state.dart';
import 'package:gymflow/core/theme/obsidian_theme.dart';
import 'package:gymflow/core/utils/billing_cycle_helper.dart';
import 'package:gymflow/features/auth/gym_setup_screen.dart';
import 'package:gymflow/features/members/members_screen.dart';
import 'package:gymflow/main.dart';

GymFlowState _signedInFixture() {
  final now = DateTime.now();
  return GymFlowState(
    isLoading: false,
    isSignedIn: true,
    trainer: const TrainerProfile(
      id: 'user-1',
      fullName: 'Alex Mercer',
      email: 'alex@ironclub.in',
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
    ],
    activeGymId: 'gym-1',
    members: [
      GymMember(
        id: 'm-1',
        gymId: 'gym-1',
        memberCode: 'GF-101',
        fullName: 'Marcus Vance',
        phone: '+91 98450 12890',
        whatsappOptIn: true,
        planName: 'Iron Elite',
        monthlyFee: 65,
        latePenalty: 15,
        joinedAt: now.subtract(const Duration(days: 60)),
        lastPaidAt: now.subtract(const Duration(days: 40)),
        subscriptionEndAt: now.subtract(const Duration(days: 10)),
        status: MemberPaymentStatus.due,
      ),
      GymMember(
        id: 'm-2',
        gymId: 'gym-1',
        memberCode: 'GF-102',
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
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  ObsidianThemeConfig.useGoogleFonts = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Login screen renders Google Sign-In without Demo Mode', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gymFlowProvider.overrideWith((_) => GymFlowNotifier(listenAuth: false)),
        ],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('SIGN UP'), findsOneWidget);
    expect(find.text('CONTINUE WITH GOOGLE'), findsOneWidget);
    expect(find.text('Join Invite?'), findsNothing);
    expect(find.textContaining('Demo Mode'), findsNothing);

    // Switch to Sign Up tab: Join Invite? is removed and Sign Up is disabled without gym details
    await tester.tap(find.text('SIGN UP'));
    await tester.pumpAndSettle();

    expect(find.text('Join Invite?'), findsNothing);
    final signUpButtonFinder = find.widgetWithText(FilledButton, 'SIGN UP WITH GOOGLE  →');
    expect(signUpButtonFinder, findsOneWidget);
    expect(tester.widget<FilledButton>(signUpButtonFinder).onPressed, isNull);

    // Entering gym name enables Sign Up
    await tester.enterText(find.byType(TextField).at(0), 'Iron Forge');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(signUpButtonFinder).onPressed, isNotNull);
  });

  testWidgets('Members tab: single tap opens details; long-press enables multi-select & batch actions', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gymFlowProvider.overrideWith((_) => GymFlowNotifier(initialState: _signedInFixture(), listenAuth: false)),
        ],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MONTHLY COLLECTION OVERVIEW'), findsOneWidget);
    expect(find.text('Marcus Vance'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);

    // Single tap opens Member Details
    await tester.tap(find.text('Marcus Vance'));
    await tester.pumpAndSettle();
    expect(find.text('VIEW PAYMENT HISTORY  →'), findsOneWidget);

    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    expect(find.text('MONTHLY COLLECTION OVERVIEW'), findsOneWidget);

    // Long-press enters multi-select mode and reveals checkboxes
    await tester.longPress(find.text('Aaron Brooks'));
    await tester.pumpAndSettle();
    expect(find.text('1 SELECTED'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(2));
    expect(find.text('Mark Due'), findsOneWidget);
    expect(find.text('Send WhatsApp'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);

    // Tap another member to multi-select while selection mode is active
    await tester.tap(find.text('Marcus Vance'));
    await tester.pumpAndSettle();
    expect(find.text('2 SELECTED'), findsOneWidget);

    await tester.tap(find.text('Mark Due'));
    await tester.pumpAndSettle();
    expect(find.text('2 SELECTED'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
  });

  test('MaintenanceSubscription GST calculation is consistent', () {
    final sub = MaintenanceSubscription(
      planName: 'Standard',
      monthlyBase: 500,
      gstPercent: 18,
      isAnnual: false,
      isActive: true,
      whatsappQuotaUsed: 0,
      whatsappQuotaLimit: 1000,
      renewsAt: DateTime(2026, 12, 1),
    );
    expect(sub.totalPayable, 590.0);

    final annual = MaintenanceSubscription(
      planName: 'Standard',
      monthlyBase: 500,
      gstPercent: 18,
      isAnnual: true,
      isActive: true,
      whatsappQuotaUsed: 0,
      whatsappQuotaLimit: 1000,
      renewsAt: DateTime(2027, 11, 1),
    );
    expect(annual.subtotal, 5000.0);
    expect(annual.totalPayable, 5900.0);
  });

  testWidgets('New user with 0 gyms is gated on /setup-gym until gym is added (S25 360x780)', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final newUserState = GymFlowState(
      isLoading: false,
      isSignedIn: true,
      trainer: const TrainerProfile(
        id: 'new-user-1',
        fullName: 'New Trainer',
        email: 'new@gymflow.in',
        roleLabel: 'Owner / Trainer',
      ),
      gyms: const [],
      activeGymId: '',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gymFlowProvider.overrideWith((_) => GymFlowNotifier(initialState: newUserState, listenAuth: false)),
        ],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Blocked from /members and redirected to /setup-gym
    expect(find.byType(GymSetupScreen), findsOneWidget);
    expect(find.byType(MembersScreen), findsNothing);

    // Fill gym details and submit
    await tester.enterText(find.byType(TextField).at(0), 'Apex Barbell');
    await tester.enterText(find.byType(TextField).at(1), 'Mumbai');
    await tester.tap(find.text('CREATE GYM & CONTINUE'));
    await tester.pumpAndSettle();

    // Automatically redirected to /members once gym is created
    expect(find.byType(MembersScreen), findsOneWidget);
    expect(find.byType(GymSetupScreen), findsNothing);
  });

  test('Pre-OAuth pending gym and invite code persist via SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final first = GymFlowNotifier(listenAuth: false);
    await first.queuePendingGym('Titan Fitness', 'Pune');
    await first.setPendingInviteCode('GYM-9482-INV');

    expect(first.state.pendingGyms.length, 1);
    expect(first.state.pendingGyms.first.$1, 'Titan Fitness');
    expect(first.state.pendingInviteCode, 'GYM-9482-INV');

    // Simulate app reload / OAuth redirect recreating the notifier
    final reloaded = GymFlowNotifier(listenAuth: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(reloaded.state.pendingGyms.length, 1);
    expect(reloaded.state.pendingGyms.first.$1, 'Titan Fitness');
    expect(reloaded.state.pendingGyms.first.$2, 'Pune');
    expect(reloaded.state.pendingInviteCode, 'GYM-9482-INV');
  });

  testWidgets('Default Standard Plan ₹500 reflects on Import & can be edited/added per gym in Account', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final twoGymState = GymFlowState(
      isLoading: false,
      isSignedIn: true,
      trainer: const TrainerProfile(
        id: 'owner-1',
        fullName: 'Alex Mercer',
        email: 'alex@ironclub.in',
        roleLabel: 'Owner / Trainer',
      ),
      gyms: const [
        GymBranch(
          id: 'gym-1',
          name: 'Downtown Iron Club',
          city: 'Bengaluru',
          defaultMonthlyFee: 500,
          whatsappProvider: WhatsAppProvider.metaCloud,
          whatsappSenderNumber: '',
          autoRemindersEnabled: true,
          reminderTemplate: 'Hi {{member_name}}, due ₹{{amount}}',
        ),
        GymBranch(
          id: 'gym-2',
          name: 'Eastside Barbell',
          city: 'Mumbai',
          defaultMonthlyFee: 500,
          whatsappProvider: WhatsAppProvider.metaCloud,
          whatsappSenderNumber: '',
          autoRemindersEnabled: true,
          reminderTemplate: 'Hi {{member_name}}, due ₹{{amount}}',
        ),
      ],
      activeGymId: 'gym-1',
    );

    final notifier = GymFlowNotifier(initialState: twoGymState, listenAuth: false);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gymFlowProvider.overrideWith((_) => notifier),
        ],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Add and verify default Standard Plan (₹500/mo) is reflected with no manual fee field
    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    expect(find.text('ADD / ROSTERS'), findsOneWidget);
    expect(find.text('Standard Plan (₹500/mo)'), findsOneWidget);
    expect(find.text('MONTHLY FEE (₹) *'), findsNothing);

    // Phone field limits input to at most 10 digits
    final phoneField = find.byType(TextField).at(1);
    await tester.enterText(phoneField, '98765432101234');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(phoneField).controller?.text, '9876543210');

    // Navigate to Account and verify per-gym Membership Plans manager
    await tester.tap(find.text('Account').first);
    await tester.pumpAndSettle();
    expect(find.text('MEMBERSHIP PLANS'), findsOneWidget);
    expect(find.text('₹500 / month'), findsOneWidget);

    // Edit Standard Plan on gym-1 to ₹650
    await tester.ensureVisible(find.byTooltip('Edit plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Plan Name *'), 'Basic Monthly');
    await tester.enterText(find.widgetWithText(TextField, 'Monthly Fee (₹) *'), '650');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Basic Monthly'), findsOneWidget);
    expect(find.text('₹650 / month'), findsOneWidget);

    // Add a new plan to gym-1
    await tester.ensureVisible(find.text('Add Plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Plan Name *'), 'VIP PT');
    await tester.enterText(find.widgetWithText(TextField, 'Monthly Fee (₹) *'), '1500');
    await tester.tap(find.widgetWithText(FilledButton, 'Add Plan'));
    await tester.pumpAndSettle();
    expect(find.text('VIP PT'), findsOneWidget);
    expect(find.text('₹1500 / month'), findsOneWidget);

    // Switch plan editor to gym-2 and confirm gym-2 still has its independent ₹500 Standard Plan
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Eastside Barbell'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Eastside Barbell'));
    await tester.pumpAndSettle();
    expect(find.text('Standard Plan'), findsOneWidget);
    expect(find.text('₹500 / month'), findsOneWidget);

    // Return to Add for gym-1 and verify edited + newly added plans reflect there without fee input
    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    expect(find.text('Basic Monthly (₹650/mo)'), findsOneWidget);
    expect(find.text('MONTHLY FEE (₹) *'), findsNothing);

    // Select VIP PT from dropdown and confirm no manual Monthly Fee input is shown
    await tester.tap(find.text('Basic Monthly (₹650/mo)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VIP PT (₹1500/mo)').last);
    await tester.pumpAndSettle();
    expect(find.text('VIP PT (₹1500/mo)'), findsOneWidget);
    expect(find.text('MONTHLY FEE (₹) *'), findsNothing);

    // Switch to Custom Plan... and verify both Custom Plan Name and Monthly Fee inputs appear
    await tester.tap(find.text('VIP PT (₹1500/mo)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom Plan...').last);
    await tester.pumpAndSettle();
    expect(find.text('CUSTOM PLAN NAME *'), findsOneWidget);
    expect(find.text('MONTHLY FEE (₹) *'), findsOneWidget);
  });

  testWidgets('Stitch animated Search Overlay opens on S25 & Desktop, filters live, and cancels cleanly', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gymFlowProvider.overrideWith((_) => GymFlowNotifier(initialState: _signedInFixture(), listenAuth: false)),
        ],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Trigger animated search overlay from Mobile AppBar search icon
    expect(find.text('INSTANT SEARCH'), findsNothing);
    await tester.tap(find.byTooltip('Search members'));
    await tester.pumpAndSettle();

    expect(find.text('INSTANT SEARCH'), findsOneWidget);
    expect(find.text('MATCHING MEMBERS (2)'), findsOneWidget);

    // Type 'Mar' and verify live filtering inside the overlay
    await tester.enterText(find.byType(TextField).last, 'Mar');
    await tester.pumpAndSettle();
    expect(find.text('MATCHING MEMBERS (1)'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Tap Cancel -> animates closed and clears search query
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('INSTANT SEARCH'), findsNothing);
    expect(find.text('Aaron Brooks'), findsOneWidget);

    // Trigger overlay from the inline Members search bar trigger
    await tester.tap(find.text('Search members by name or phone...'));
    await tester.pumpAndSettle();
    expect(find.text('INSTANT SEARCH'), findsOneWidget);
  });

  test('BillingCycleHelper anchors renewal day and handles backdated Paid & Due cycles', () {
    final today = DateTime(2026, 11, 28);
    // Joined 2025-10-15, Paid Up to Date -> rolls forward to Nov 15 -> Dec 15, 2026
    final paid = BillingCycleHelper.resolveInitialCycle(
      joinedAt: DateTime(2025, 10, 15),
      today: today,
      assumePaidUpToDate: true,
    );
    expect(paid.status, MemberPaymentStatus.paid);
    expect(paid.lastPaidAt, DateTime(2026, 11, 15));
    expect(paid.subscriptionEndAt, DateTime(2026, 12, 15));

    // Joined 2025-10-15, Currently Due with last payment 2 months ago -> Sep 15 paid, due since Oct 15 (44d)
    final due2m = BillingCycleHelper.resolveInitialCycle(
      joinedAt: DateTime(2025, 10, 15),
      today: today,
      assumePaidUpToDate: false,
      lastPaidMonthsAgo: 2,
    );
    expect(due2m.status, MemberPaymentStatus.due);
    expect(due2m.lastPaidAt, DateTime(2026, 9, 15));
    expect(due2m.subscriptionEndAt, DateTime(2026, 10, 15));

    // Month-end clamping: 31st of Jan across Nov (30d)
    final clamped = BillingCycleHelper.resolveInitialCycle(
      joinedAt: DateTime(2025, 1, 31),
      today: today,
      assumePaidUpToDate: true,
    );
    expect(clamped.lastPaidAt, DateTime(2026, 10, 31));
    expect(clamped.subscriptionEndAt, DateTime(2026, 11, 30));
  });

  test('ExcelMemberService template builds and round-trips with BillingCycleHelper', () {
    final bytes = ExcelMemberService.buildImportTemplateXlsx();
    expect(bytes, isNotNull);
    final preview = ExcelMemberService.parseBytes(
      bytes: Uint8List.fromList(bytes!),
      fileName: 'gymflow_import_template.xlsx',
      gymId: 'gym-1',
    );
    expect(preview.warnings, isEmpty);
    expect(preview.validMembers.length, 2);
    expect(preview.validMembers[0].status, MemberPaymentStatus.paid);
    expect(preview.validMembers[0].daysLeftFrom(DateTime.now()) > 0, isTrue);
    expect(preview.validMembers[1].status, MemberPaymentStatus.due);
    expect(preview.validMembers[1].daysLeftFrom(DateTime.now()) < 0, isTrue);
  });

  testWidgets('Backdated 2025 member on Add screen avoids -365d & Excel tab shows instructions + template button on S25', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gymFlowProvider.overrideWith((_) => GymFlowNotifier(initialState: _signedInFixture(), listenAuth: false)),
        ],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();

    // Enter a member who joined in 2025
    await tester.enterText(find.byType(TextField).at(0), 'Vikram Patel');
    await tester.enterText(find.byType(TextField).at(1), '9988776655');
    await tester.enterText(find.byType(TextField).at(2), '2025-10-15');
    await tester.pumpAndSettle();

    // Paid (Up to Date) preview shows anchored day 15 and positive active cycle (never -365d)
    expect(find.textContaining('Renewal anchored to day 15 monthly'), findsOneWidget);
    expect(find.textContaining('-365'), findsNothing);

    // Toggle Currently Due and select 2 mos ago
    await tester.ensureVisible(find.text('Currently Due'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Currently Due'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 mos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('DUE SINCE:'), findsOneWidget);

    // Switch back to Paid (Up to Date) and save
    await tester.tap(find.text('Paid (Up to Date)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SAVE MEMBER'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE MEMBER'));
    await tester.pumpAndSettle();

    expect(find.text('Vikram Patel'), findsOneWidget);
    expect(find.textContaining('-365d'), findsNothing);

    // Verify Excel / CSV instructions & Download Template button on S25
    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excel / CSV'));
    await tester.pumpAndSettle();
    expect(find.text('REQUIRED SHEET FORMAT (HEADER + ROWS)'), findsOneWidget);
    expect(find.text('DOWNLOAD TEMPLATE'), findsOneWidget);
  });

  testWidgets('Partial payments track paid & remaining across Member Details, Payment History, Members & Analytics', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final now = DateTime.now();
    final initial = GymFlowState(
      isLoading: false,
      isSignedIn: true,
      trainer: const TrainerProfile(
        id: 'owner-1',
        fullName: 'Alex Mercer',
        email: 'alex@ironclub.in',
        roleLabel: 'Owner / Trainer',
      ),
      gyms: const [
        GymBranch(
          id: 'gym-1',
          name: 'Downtown Iron Club',
          city: 'Bengaluru',
          defaultMonthlyFee: 500,
          whatsappProvider: WhatsAppProvider.metaCloud,
          whatsappSenderNumber: '',
          autoRemindersEnabled: true,
          reminderTemplate: 'Hi {{member_name}}, due ₹{{amount}}',
        ),
      ],
      activeGymId: 'gym-1',
      members: [
        GymMember(
          id: 'm-partial',
          gymId: 'gym-1',
          memberCode: 'GF-501',
          fullName: 'Rohan Kulkarni',
          phone: '9876543210',
          whatsappOptIn: true,
          planName: 'Standard Plan',
          monthlyFee: 500,
          latePenalty: 0,
          joinedAt: now.subtract(const Duration(days: 40)),
          lastPaidAt: now.subtract(const Duration(days: 40)),
          subscriptionEndAt: now.subtract(const Duration(days: 10)),
          status: MemberPaymentStatus.due,
        ),
      ],
    );

    final notifier = GymFlowNotifier(initialState: initial, listenAuth: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [gymFlowProvider.overrideWith((_) => notifier)],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Member Details for Rohan Kulkarni and record partial ₹300 payment via sheet
    await tester.tap(find.text('Rohan Kulkarni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as Paid'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Partial'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Amount Received Now (₹)'), '300');
    await tester.pumpAndSettle();
    expect(find.text('₹200.00'), findsWidgets); // Remaining Balance ₹200.00
    await tester.ensureVisible(find.text('RECORD PARTIAL (₹300)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RECORD PARTIAL (₹300)'));
    await tester.pumpAndSettle();

    // Member Details reflects Paid ₹300 & Remaining ₹200 accurately (NOT ₹700!)
    expect(notifier.state.members.first.paidInCurrentCycle, 300.0);
    expect(notifier.state.members.first.totalDue, 200.0);
    expect(notifier.state.members.first.latePenalty, 0.0);
    expect(notifier.state.totalCollectedAmount, 300.0);
    expect(notifier.state.totalOutstandingAmount, 200.0);
    expect(find.text('PARTIAL PAYMENT • ₹200 DUE'), findsOneWidget);

    // Navigate to Payment History and verify paid/remaining ledger breakdown
    await tester.ensureVisible(find.text('VIEW PAYMENT HISTORY  →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VIEW PAYMENT HISTORY  →'));
    await tester.pumpAndSettle();
    expect(find.text('Partially Paid Cycle'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -360));
    await tester.pumpAndSettle();
    expect(find.text('PARTIAL • ₹200 LEFT'), findsOneWidget);

    // Navigate back to Members & check Analytics breakdown
    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();

    expect(find.text('₹200 DUE'), findsOneWidget);
    expect(find.text('₹300 paid'), findsOneWidget);

    await tester.tap(find.text('Analytics').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('PARTIAL PAYMENTS BREAKDOWN'),
      250,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('PARTIAL PAYMENTS BREAKDOWN'), findsOneWidget);
    expect(find.text('Paid ₹300 • ₹200 left'), findsOneWidget);

    // Settle remaining ₹200 balance from Member Details and verify full clearance
    await tester.tap(find.text('Members').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rohan Kulkarni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as Paid'));
    await tester.pumpAndSettle();
    expect(find.text('Already Paid This Cycle'), findsOneWidget);
    await tester.ensureVisible(find.text('SETTLE BALANCE (₹200)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SETTLE BALANCE (₹200)'));
    await tester.pumpAndSettle();
    expect(notifier.state.members.first.status, MemberPaymentStatus.paid);
    expect(notifier.state.members.first.totalDue, 0.0);
  });

  testWidgets('Full amount immutable until Edit, Member Details dropdown & Auto-Upgrade on higher payment', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final initial = GymFlowState(
      isLoading: false,
      isSignedIn: true,
      trainer: const TrainerProfile(
        id: 'u-1',
        fullName: 'Coach',
        email: 'c@gym.in',
        roleLabel: 'Owner',
      ),
      gyms: const [
        GymBranch(
          id: 'gym-1',
          name: 'Apex Arena',
          city: 'Pune',
          defaultMonthlyFee: 500,
          whatsappProvider: WhatsAppProvider.metaCloud,
          whatsappSenderNumber: '',
          autoRemindersEnabled: true,
          reminderTemplate: '',
          plans: [
            GymPlan(id: 'p-500', gymId: 'gym-1', name: 'Standard Plan', monthlyFee: 500, sortOrder: 0),
            GymPlan(id: 'p-800', gymId: 'gym-1', name: 'Gold Plan', monthlyFee: 800, sortOrder: 1),
            GymPlan(id: 'p-1200', gymId: 'gym-1', name: 'Pro Plan', monthlyFee: 1200, sortOrder: 2),
          ],
        ),
      ],
      activeGymId: 'gym-1',
      members: [
        GymMember(
          id: 'm-auto',
          gymId: 'gym-1',
          memberCode: 'GF-701',
          fullName: 'Kiran Nair',
          phone: '9876543211',
          whatsappOptIn: true,
          planName: 'Standard Plan',
          monthlyFee: 500,
          latePenalty: 0,
          joinedAt: now.subtract(const Duration(days: 35)),
          lastPaidAt: now.subtract(const Duration(days: 35)),
          subscriptionEndAt: now.subtract(const Duration(days: 5)),
          status: MemberPaymentStatus.due,
        ),
      ],
    );

    final notifier = GymFlowNotifier(initialState: initial, listenAuth: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [gymFlowProvider.overrideWith((_) => notifier)],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Open Member Details and switch plan dropdown Standard -> Gold -> Standard
    await tester.tap(find.text('Kiran Nair'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('member-details-plan-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gold Plan • ₹800/mo').last);
    await tester.pumpAndSettle();
    expect(notifier.state.members.first.planName, 'Gold Plan');
    expect(notifier.state.members.first.monthlyFee, 800);

    await tester.tap(find.byKey(const Key('member-details-plan-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standard Plan • ₹500/mo').last);
    await tester.pumpAndSettle();
    expect(notifier.state.members.first.planName, 'Standard Plan');

    // 2. Open Update Payment Status: under Full, amount is readOnly and locked to 500
    await tester.tap(find.text('Mark as Paid'));
    await tester.pumpAndSettle();

    final amountFieldFinder = find.byKey(const Key('payment-amount-field'));
    expect(tester.widget<TextField>(amountFieldFinder).readOnly, isTrue);
    expect(tester.widget<TextField>(amountFieldFinder).controller?.text, '500');

    // Attempted edit button toggles Full -> Partial and makes field editable
    await tester.ensureVisible(find.byKey(const Key('payment-amount-edit-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payment-amount-edit-btn')));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(amountFieldFinder).readOnly, isFalse);
    final modeSegment = tester.widget<SegmentedButton<String>>(find.byKey(const Key('payment-mode-segment')));
    expect(modeSegment.selected, {'partial'});

    // 3. Enter 800 on ₹500 Standard Plan -> Auto-upgrades to Gold Plan (₹800/mo)
    await tester.enterText(amountFieldFinder, '800');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('payment-auto-upgrade-banner')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('payment-submit-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payment-submit-btn')));
    await tester.pumpAndSettle();

    expect(notifier.state.members.first.status, MemberPaymentStatus.paid);
    expect(notifier.state.members.first.planName, 'Gold Plan');
    expect(notifier.state.members.first.monthlyFee, 800.0);
  });

  testWidgets('Offer schemes can be created in Account and applied with Advance Months in Update Payment', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final initial = GymFlowState(
      isLoading: false,
      isSignedIn: true,
      trainer: const TrainerProfile(
        id: 'u-1',
        fullName: 'Coach',
        email: 'c@gym.in',
        roleLabel: 'Owner',
      ),
      gyms: const [
        GymBranch(
          id: 'gym-1',
          name: 'Apex Arena',
          city: 'Pune',
          defaultMonthlyFee: 500,
          whatsappProvider: WhatsAppProvider.metaCloud,
          whatsappSenderNumber: '',
          autoRemindersEnabled: true,
          reminderTemplate: '',
          plans: [
            GymPlan(id: 'p-500', gymId: 'gym-1', name: 'Standard Plan', monthlyFee: 500, sortOrder: 0),
            GymPlan(id: 'p-800', gymId: 'gym-1', name: 'Gold Plan', monthlyFee: 800, sortOrder: 1),
          ],
        ),
      ],
      activeGymId: 'gym-1',
      members: [
        GymMember(
          id: 'm-scheme',
          gymId: 'gym-1',
          memberCode: 'GF-702',
          fullName: 'Meera Joshi',
          phone: '9876543212',
          whatsappOptIn: true,
          planName: 'Standard Plan',
          monthlyFee: 500,
          latePenalty: 0,
          joinedAt: DateTime(now.year, now.month, 10),
          lastPaidAt: now.subtract(const Duration(days: 30)),
          subscriptionEndAt: now,
          status: MemberPaymentStatus.due,
        ),
      ],
    );

    final notifier = GymFlowNotifier(initialState: initial, listenAuth: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [gymFlowProvider.overrideWith((_) => notifier)],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Go to Account & create a 3-Month Offer scheme (₹1200) providing Gold Plan
    await tester.tap(find.text('Account').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add Scheme'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Scheme'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scheme-editor-plan-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gold Plan • ₹800/mo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add Scheme'));
    await tester.pumpAndSettle();

    expect(notifier.state.activeGym?.schemes.length, 1);
    expect(notifier.state.activeGym?.schemes.first.name, '3-Month Offer');
    expect(notifier.state.activeGym?.schemes.first.planName, 'Gold Plan');
    expect(notifier.state.activeGym?.schemes.first.durationMonths, 3);
    expect(notifier.state.activeGym?.schemes.first.totalPrice, 1200.0);
    expect(find.textContaining('Plan: Gold Plan'), findsOneWidget);

    // 2. Open Member Details for Meera Joshi & select Scheme in Update Payment Status
    await tester.tap(find.text('Members').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meera Joshi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as Paid'));
    await tester.pumpAndSettle();

    // Verify Advance Months increases total dynamically (2 months = ₹1000)
    await tester.tap(find.text('Advance'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byKey(const Key('payment-amount-field'))).controller?.text,
      '1000',
    );

    // Switch to Offer Scheme -> shows Gold Plan in scheme details & switches member plan to Gold Plan
    await tester.tap(find.text('Scheme'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Provides Gold Plan for 3 months'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(const Key('payment-amount-field'))).controller?.text,
      '1200',
    );
    await tester.ensureVisible(find.byKey(const Key('payment-submit-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payment-submit-btn')));
    await tester.pumpAndSettle();

    expect(notifier.state.members.first.status, MemberPaymentStatus.paid);
    expect(notifier.state.members.first.planName, 'Gold Plan');
    expect(notifier.state.members.first.monthlyFee, 800.0);
    expect(notifier.state.payments.first.amountPaid, 1200.0);
    expect(notifier.state.payments.first.cycleLabel, '3-Month Offer • Gold Plan (3 Mo)');
    final expectedEnd = BillingCycleHelper.addMonthsAnchored(now, 3, anchorDay: 10);
    expect(notifier.state.members.first.subscriptionEndAt.year, expectedEnd.year);
    expect(notifier.state.members.first.subscriptionEndAt.month, expectedEnd.month);
    expect(notifier.state.members.first.subscriptionEndAt.day, expectedEnd.day);
  });

  testWidgets('Adding a gym in Account requires location and shows branch immediately', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final notifier = GymFlowNotifier(initialState: _signedInFixture(), listenAuth: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [gymFlowProvider.overrideWith((_) => notifier)],
        child: const GymFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Account').first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('account-new-gym-name')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('account-new-gym-name')), 'Achiles South');
    await tester.enterText(find.byKey(const Key('account-new-gym-city')), 'Ernakulam');
    await tester.ensureVisible(find.byKey(const Key('account-add-gym-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-add-gym-btn')));
    await tester.pumpAndSettle();

    expect(notifier.state.gyms.length, 2);
    expect(notifier.state.activeGym?.name, 'Achiles South');
    expect(notifier.state.activeGym?.city, 'Ernakulam');
    expect(find.text('Achiles South'), findsWidgets);
    expect(find.textContaining('Ernakulam'), findsWidgets);
  });
}
