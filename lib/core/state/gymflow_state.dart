import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/gymflow_models.dart';
import '../services/supabase_sync_service.dart';
import '../utils/billing_cycle_helper.dart';

class GymFlowState {
  final bool isLoading;
  final bool isSignedIn;
  final TrainerProfile? trainer;
  final List<GymBranch> gyms;
  final List<(String name, String city)> pendingGyms;
  final String? pendingInviteCode;
  final String? authError;
  final String activeGymId;
  final List<GymMember> members;
  final List<PaymentRecord> payments;
  final List<StatusEventItem> statusEvents;
  final MaintenanceSubscription? subscription;
  final MemberFilterMode filterMode;
  final MemberSortMode sortMode;
  final String searchQuery;
  final Set<String> selectedMemberIds;

  const GymFlowState({
    this.isLoading = true,
    this.isSignedIn = false,
    this.trainer,
    this.gyms = const [],
    this.pendingGyms = const [],
    this.pendingInviteCode,
    this.authError,
    this.activeGymId = '',
    this.members = const [],
    this.payments = const [],
    this.statusEvents = const [],
    this.subscription,
    this.filterMode = MemberFilterMode.all,
    this.sortMode = MemberSortMode.daysLeftAsc,
    this.searchQuery = '',
    this.selectedMemberIds = const {},
  });

  bool get isSelectionMode => selectedMemberIds.isNotEmpty;

  /// True when user completed Google Sign-In but has no gyms yet (must add or join a gym).
  bool get needsGymSetup => isSignedIn && !isLoading && gyms.isEmpty;

  GymBranch? get activeGym {
    for (final g in gyms) {
      if (g.id == activeGymId) return g;
    }
    return gyms.isNotEmpty ? gyms.first : null;
  }

  List<GymMember> get activeGymMembers {
    return members.where((m) => m.gymId == activeGymId).toList();
  }

  List<GymMember> get dueMembers {
    final now = DateTime.now();
    final list = activeGymMembers.where((m) => m.status == MemberPaymentStatus.due).toList();
    list.sort((a, b) => a.daysLeftFrom(now).compareTo(b.daysLeftFrom(now)));
    return list;
  }

  List<GymMember> get filteredSortedMembers {
    final now = DateTime.now();
    var list = activeGymMembers.where((m) {
      if (searchQuery.trim().isNotEmpty) {
        final q = searchQuery.toLowerCase();
        if (!m.fullName.toLowerCase().contains(q) &&
            !m.phone.toLowerCase().contains(q) &&
            !m.memberCode.toLowerCase().contains(q)) {
          return false;
        }
      }
      switch (filterMode) {
        case MemberFilterMode.all:
          return true;
        case MemberFilterMode.pendingDues:
          return m.status == MemberPaymentStatus.due;
        case MemberFilterMode.expiringSoon:
          final days = m.daysLeftFrom(now);
          return m.status == MemberPaymentStatus.paid && days >= 0 && days <= 7;
      }
    }).toList();

    switch (sortMode) {
      case MemberSortMode.daysLeftAsc:
      case MemberSortMode.mostOverdueDesc:
        list.sort((a, b) => a.daysLeftFrom(now).compareTo(b.daysLeftFrom(now)));
        break;
      case MemberSortMode.nameAsc:
        list.sort((a, b) => a.fullName.compareTo(b.fullName));
        break;
      case MemberSortMode.newestFirst:
        list.sort((a, b) => b.joinedAt.compareTo(a.joinedAt));
        break;
    }
    return list;
  }

  double get totalGoalAmount => activeGymMembers.fold(0.0, (s, m) => s + m.monthlyFee);
  double get totalCollectedAmount => activeGymMembers.fold(0.0, (s, m) {
        if (m.status == MemberPaymentStatus.paid) return s + m.monthlyFee;
        return s + m.paidInCurrentCycle;
      });
  double get totalOutstandingAmount => dueMembers.fold(0.0, (s, m) => s + m.totalDue);

  GymFlowState copyWith({
    bool? isLoading,
    bool? isSignedIn,
    TrainerProfile? trainer,
    List<GymBranch>? gyms,
    List<(String name, String city)>? pendingGyms,
    String? pendingInviteCode,
    bool clearInviteCode = false,
    String? authError,
    bool clearAuthError = false,
    String? activeGymId,
    List<GymMember>? members,
    List<PaymentRecord>? payments,
    List<StatusEventItem>? statusEvents,
    MaintenanceSubscription? subscription,
    MemberFilterMode? filterMode,
    MemberSortMode? sortMode,
    String? searchQuery,
    Set<String>? selectedMemberIds,
  }) {
    return GymFlowState(
      isLoading: isLoading ?? this.isLoading,
      isSignedIn: isSignedIn ?? this.isSignedIn,
      trainer: trainer ?? this.trainer,
      gyms: gyms ?? this.gyms,
      pendingGyms: pendingGyms ?? this.pendingGyms,
      pendingInviteCode: clearInviteCode ? null : (pendingInviteCode ?? this.pendingInviteCode),
      authError: clearAuthError ? null : (authError ?? this.authError),
      activeGymId: activeGymId ?? this.activeGymId,
      members: members ?? this.members,
      payments: payments ?? this.payments,
      statusEvents: statusEvents ?? this.statusEvents,
      subscription: subscription ?? this.subscription,
      filterMode: filterMode ?? this.filterMode,
      sortMode: sortMode ?? this.sortMode,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedMemberIds: selectedMemberIds ?? this.selectedMemberIds,
    );
  }
}

class GymFlowNotifier extends StateNotifier<GymFlowState> {
  static const _pendingGymsKey = 'gymflow_pending_gyms';
  static const _pendingInviteKey = 'gymflow_pending_invite';
  static const _gymPlansKeyPrefix = 'gymflow_gym_plans_';
  static const _gymSchemesKeyPrefix = 'gymflow_gym_schemes_';

  GymFlowNotifier({GymFlowState? initialState, bool listenAuth = true})
      : super(initialState ?? const GymFlowState(isLoading: false)) {
    if (listenAuth) {
      _init();
    }
  }

  final _uuid = const Uuid();

  Future<void> _init() async {
    await _loadPendingOnboardingFromPrefs();
    final sync = SupabaseSyncService.tryGet();
    if (sync == null) {
      state = state.copyWith(isLoading: false);
      return;
    }

    final session = sync.client.auth.currentSession;
    if (session != null) {
      await syncFromSupabase(sync);
    } else {
      state = state.copyWith(isLoading: false);
    }

    sync.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn && data.session != null) {
        syncFromSupabase(sync);
      } else if (data.event == AuthChangeEvent.signedOut) {
        state = const GymFlowState(isLoading: false, isSignedIn: false);
      }
    });
  }

  Future<void> _loadPendingOnboardingFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawGyms = prefs.getString(_pendingGymsKey);
      final invite = prefs.getString(_pendingInviteKey);
      var parsedGyms = <(String, String)>[];
      if (rawGyms != null && rawGyms.isNotEmpty) {
        final decoded = jsonDecode(rawGyms) as List;
        parsedGyms = decoded
            .map((e) => ((e['name'] as String?) ?? '', (e['city'] as String?) ?? ''))
            .where((g) => g.$1.isNotEmpty)
            .toList();
      }
      if (parsedGyms.isNotEmpty || (invite != null && invite.isNotEmpty)) {
        state = state.copyWith(pendingGyms: parsedGyms, pendingInviteCode: invite);
      }
    } catch (_) {}
  }

  Future<void> _persistPendingOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        state.pendingGyms.map((g) => {'name': g.$1, 'city': g.$2}).toList(),
      );
      await prefs.setString(_pendingGymsKey, encoded);
      if (state.pendingInviteCode != null && state.pendingInviteCode!.isNotEmpty) {
        await prefs.setString(_pendingInviteKey, state.pendingInviteCode!);
      } else {
        await prefs.remove(_pendingInviteKey);
      }
    } catch (_) {}
  }

  Future<void> _clearPendingOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_pendingGymsKey);
      await prefs.remove(_pendingInviteKey);
    } catch (_) {}
  }

  Future<void> syncFromSupabase(SupabaseSyncService sync) async {
    final user = sync.client.auth.currentUser;
    if (user == null) return;

    state = state.copyWith(isLoading: true, clearAuthError: true);
    String? onboardingError;

    // 1. Guarantee profiles row exists before creating gyms (handles legacy users too)
    await sync.ensureProfile(user);

    // 2. Create any gyms queued before Google OAuth redirect
    for (final pending in state.pendingGyms) {
      await sync.createGym(ownerId: user.id, name: pending.$1, city: pending.$2);
    }

    // 3. Redeem any invite code queued before Google OAuth redirect
    if (state.pendingInviteCode != null && state.pendingInviteCode!.trim().isNotEmpty) {
      try {
        await sync.joinGymByCode(state.pendingInviteCode!);
      } catch (e) {
        onboardingError = 'Invite code could not be redeemed: $e';
      }
    }

    await _clearPendingOnboarding();

    // 4. Fetch user's gyms (owned or staff). If empty, GoRouter routes to /setup-gym!
    final fetchedGyms = await sync.fetchGyms();
    final gyms = <GymBranch>[];
    for (final g in fetchedGyms) {
      List<GymPlan> resolvedPlans;
      if (g.plans.isNotEmpty) {
        await _savePlansToPrefs(g.id, g.plans);
        resolvedPlans = g.plans;
      } else {
        final cached = await _loadPlansFromPrefs(g.id);
        resolvedPlans = cached.isNotEmpty ? cached : [GymPlan.standardDefaultFor(g.id)];
      }
      List<GymScheme> resolvedSchemes;
      if (g.schemes.isNotEmpty) {
        await _saveSchemesToPrefs(g.id, g.schemes);
        resolvedSchemes = g.schemes;
      } else {
        resolvedSchemes = await _loadSchemesFromPrefs(g.id);
      }
      gyms.add(
        g.copyWith(
          plans: resolvedPlans,
          defaultMonthlyFee: resolvedPlans.first.monthlyFee,
          schemes: resolvedSchemes,
        ),
      );
    }
    final activeId = gyms.isNotEmpty ? gyms.first.id : '';
    final rawMembers = activeId.isNotEmpty ? await sync.fetchMembers(activeId) : <GymMember>[];
    final payments = activeId.isNotEmpty ? await sync.fetchPayments(activeId) : <PaymentRecord>[];
    final members = _hydrateMembersWithOpenBalances(rawMembers, payments);
    final events = activeId.isNotEmpty ? await sync.fetchStatusEvents(activeId) : <StatusEventItem>[];
    final sub = await sync.fetchSubscription(user.id);

    state = state.copyWith(
      isLoading: false,
      isSignedIn: true,
      pendingGyms: const [],
      clearInviteCode: true,
      authError: onboardingError,
      trainer: TrainerProfile(
        id: user.id,
        fullName: (user.userMetadata?['full_name'] as String?) ?? user.email ?? 'Trainer',
        email: user.email ?? '',
        roleLabel: 'Owner / Trainer',
      ),
      gyms: gyms,
      activeGymId: activeId,
      members: members,
      payments: payments,
      statusEvents: events,
      subscription: sub ??
          MaintenanceSubscription(
            planName: 'GymFlow Standard (WhatsApp API + Cloud Sync)',
            monthlyBase: 500.0,
            gstPercent: 18.0,
            isAnnual: false,
            isActive: false,
            whatsappQuotaUsed: 0,
            whatsappQuotaLimit: 1000,
            renewsAt: DateTime.now().add(const Duration(days: 30)),
          ),
    );
  }

  Future<void> queuePendingGym(String name, String city) async {
    if (name.trim().isEmpty) return;
    state = state.copyWith(
      pendingGyms: [...state.pendingGyms, (name.trim(), city.trim())],
    );
    await _persistPendingOnboarding();
  }

  Future<void> removePendingGymAt(int index) async {
    final next = List<(String, String)>.from(state.pendingGyms)..removeAt(index);
    state = state.copyWith(pendingGyms: next);
    await _persistPendingOnboarding();
  }

  Future<void> setPendingInviteCode(String? code) async {
    state = state.copyWith(
      pendingInviteCode: code?.trim(),
      clearInviteCode: code == null || code.trim().isEmpty,
    );
    await _persistPendingOnboarding();
  }

  Future<void> joinGymByCode(String code) async {
    final sync = SupabaseSyncService.tryGet();
    if (sync == null) return;
    final gymId = await sync.joinGymByCode(code);
    final gyms = await sync.fetchGyms();
    final rawMembers = await sync.fetchMembers(gymId);
    final payments = await sync.fetchPayments(gymId);
    final members = _hydrateMembersWithOpenBalances(rawMembers, payments);
    final events = await sync.fetchStatusEvents(gymId);
    state = state.copyWith(
      gyms: gyms,
      activeGymId: gymId,
      members: members,
      payments: payments,
      statusEvents: events,
      clearAuthError: true,
    );
  }

  Future<void> signOut() async {
    await SupabaseSyncService.tryGet()?.signOut();
    await _clearPendingOnboarding();
    state = const GymFlowState(isLoading: false, isSignedIn: false);
  }

  Future<void> selectGym(String gymId) async {
    state = state.copyWith(activeGymId: gymId, selectedMemberIds: {});
    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      final rawMembers = await sync.fetchMembers(gymId);
      final payments = await sync.fetchPayments(gymId);
      final members = _hydrateMembersWithOpenBalances(rawMembers, payments);
      final events = await sync.fetchStatusEvents(gymId);
      state = state.copyWith(members: members, payments: payments, statusEvents: events);
    }
  }

  /// Recovers open partial-payment balances from Postgres `payments.remaining_due`
  /// when reloading members so `paidInCurrentCycle` and `totalDue` stay exact.
  List<GymMember> _hydrateMembersWithOpenBalances(
    List<GymMember> members,
    List<PaymentRecord> payments,
  ) {
    return members.map((m) {
      if (m.status != MemberPaymentStatus.due) return m;
      final latest = payments.where((p) => p.memberId == m.id).firstOrNull;
      if (latest == null || latest.remainingDue <= 0.01) return m;
      if (m.lastPaidAt != null &&
          latest.paidAt.isBefore(m.lastPaidAt!.subtract(const Duration(minutes: 2)))) {
        return m;
      }
      final settled = (m.cycleTotal - latest.remainingDue).clamp(0.0, m.cycleTotal);
      return m.copyWith(cyclePaidAmount: settled);
    }).toList();
  }

  Future<void> addGym(String name, String city) async {
    final trimmedName = name.trim();
    final trimmedCity = city.trim();
    if (trimmedName.isEmpty) return;

    final sync = SupabaseSyncService.tryGet();
    final uid = sync?.client.auth.currentUser?.id;
    if (sync != null && uid != null) {
      await sync.ensureProfile(sync.client.auth.currentUser!);
      final created = await sync.createGym(ownerId: uid, name: trimmedName, city: trimmedCity);
      await _savePlansToPrefs(created.id, created.plans);
      state = state.copyWith(
        gyms: [...state.gyms, created],
        activeGymId: created.id,
        members: [],
        payments: [],
        statusEvents: [],
      );
      return;
    }
    if (state.isSignedIn) {
      // Offline/test fallback when already signed in without live Supabase
      final id = 'gym-${_uuid.v4().substring(0, 8)}';
      final defaultPlan = GymPlan.standardDefaultFor(id);
      final created = GymBranch(
        id: id,
        name: trimmedName,
        city: trimmedCity,
        defaultMonthlyFee: defaultPlan.monthlyFee,
        whatsappProvider: WhatsAppProvider.metaCloud,
        whatsappSenderNumber: '',
        autoRemindersEnabled: true,
        reminderTemplate: 'Hi {{member_name}}, your {{gym_name}} membership due of ₹{{amount}} is pending.',
        plans: [defaultPlan],
      );
      await _savePlansToPrefs(created.id, created.plans);
      state = state.copyWith(
        gyms: [...state.gyms, created],
        activeGymId: created.id,
        members: [],
        payments: [],
        statusEvents: [],
      );
      return;
    }
    await queuePendingGym(trimmedName, trimmedCity);
  }

  Future<void> removeGym(String gymId) async {
    if (state.gyms.length <= 1) return;
    await SupabaseSyncService.tryGet()?.deleteGym(gymId);
    final remaining = state.gyms.where((g) => g.id != gymId).toList();
    state = state.copyWith(
      gyms: remaining,
      activeGymId: remaining.first.id,
      selectedMemberIds: {},
    );
    await selectGym(remaining.first.id);
  }

  void setFilter(MemberFilterMode mode) => state = state.copyWith(filterMode: mode);
  void setSort(MemberSortMode mode) => state = state.copyWith(sortMode: mode);
  void setSearch(String query) => state = state.copyWith(searchQuery: query);

  void toggleMemberSelection(String memberId) {
    final next = Set<String>.from(state.selectedMemberIds);
    if (!next.add(memberId)) {
      next.remove(memberId);
    }
    state = state.copyWith(selectedMemberIds: next);
  }

  void clearSelection() => state = state.copyWith(selectedMemberIds: {});

  Future<void> batchUpdateStatus(Set<String> memberIds, MemberPaymentStatus nextStatus) async {
    final now = DateTime.now();
    final sync = SupabaseSyncService.tryGet();
    final uid = sync?.client.auth.currentUser?.id;

    final updated = <GymMember>[];
    for (final m in state.members) {
      if (!memberIds.contains(m.id)) {
        updated.add(m);
        continue;
      }
      final next = nextStatus == MemberPaymentStatus.paid
          ? m.copyWith(
              status: MemberPaymentStatus.paid,
              latePenalty: 0.0,
              cyclePaidAmount: 0.0,
              lastPaidAt: now,
              subscriptionEndAt: BillingCycleHelper.addMonthsAnchored(
                now,
                1,
                anchorDay: m.joinedAt.day,
              ),
            )
          : m.copyWith(
              status: MemberPaymentStatus.due,
              cyclePaidAmount: 0.0,
            );
      updated.add(next);
      if (sync != null) {
        await sync.updateMember(next);
        await sync.insertStatusEvent(
          gymId: state.activeGymId,
          memberId: next.id,
          eventType: nextStatus == MemberPaymentStatus.paid ? 'marked_paid' : 'marked_due',
          summary: 'Batch updated by ${state.trainer?.fullName ?? 'Trainer'}',
          actorId: uid,
        );
      }
    }

    final newEvents = memberIds.map((id) {
      return StatusEventItem(
        id: _uuid.v4(),
        memberId: id,
        title: nextStatus == MemberPaymentStatus.paid ? 'marked_paid' : 'marked_due',
        subtitle: 'Batch updated by ${state.trainer?.fullName ?? 'Trainer'}',
        timestamp: now,
      );
    }).toList();

    state = state.copyWith(
      members: updated,
      statusEvents: [...newEvents, ...state.statusEvents],
      selectedMemberIds: {},
    );
  }

  Future<int> sendWhatsAppWarnings(Set<String> memberIds) async {
    final sub = state.subscription;
    if (sub == null || !sub.isActive) return 0;

    final now = DateTime.now();
    final provider = state.activeGym?.whatsappProvider ?? WhatsAppProvider.metaCloud;
    final providerLabel = provider == WhatsAppProvider.twilio ? 'Twilio' : 'Meta Cloud API';

    var sentCount = 0;
    final newEvents = <StatusEventItem>[];
    for (final m in state.members) {
      if (memberIds.contains(m.id) && m.whatsappOptIn) {
        sentCount++;
        newEvents.add(StatusEventItem(
          id: _uuid.v4(),
          memberId: m.id,
          title: 'WhatsApp Warning Queued',
          subtitle: 'Provider: $providerLabel (${m.phone})',
          timestamp: now,
          deliveryStatus: WhatsAppDeliveryStatus.queued,
        ));
      }
    }

    state = state.copyWith(
      statusEvents: [...newEvents, ...state.statusEvents],
      selectedMemberIds: {},
    );
    return sentCount;
  }

  Future<void> recordPayment({
    required String memberId,
    required double baseAmount,
    required double lateFee,
    required double waiverAmount,
    required double amountPaid,
    required String method,
    required String note,
    String? updatedPlanName,
    double? updatedMonthlyFee,
    double? cycleTotalOverride,
    int durationMonths = 1,
    String? cycleLabelOverride,
  }) async {
    final now = DateTime.now();
    final sync = SupabaseSyncService.tryGet();
    final uid = sync?.client.auth.currentUser?.id;

    final target = state.members.where((m) => m.id == memberId).firstOrNull;
    if (target == null) return;

    final currentOpen = cycleTotalOverride ??
        (target.status == MemberPaymentStatus.paid
            ? (updatedMonthlyFee ?? target.monthlyFee)
            : target.totalDue);
    final effectiveWaiver = waiverAmount.clamp(0.0, currentOpen);
    final netPayable = (currentOpen - effectiveWaiver).clamp(0.0, double.infinity);
    final effectivePaid = amountPaid.clamp(0.0, netPayable);
    final remaining = (netPayable - effectivePaid).clamp(0.0, double.infinity);
    final isSettled = remaining <= 0.01;
    final monthsCount = durationMonths.clamp(1, 36);

    final record = PaymentRecord(
      id: _uuid.v4(),
      memberId: memberId,
      cycleLabel: cycleLabelOverride ?? '${now.month}/${now.year} Cycle',
      baseAmount: baseAmount,
      lateFee: lateFee,
      waiverAmount: effectiveWaiver,
      amountPaid: effectivePaid,
      remainingDue: remaining,
      method: method,
      note: note,
      paidAt: now,
    );

    final updatedMembers = <GymMember>[];
    for (final m in state.members) {
      if (m.id != memberId) {
        updatedMembers.add(m);
        continue;
      }
      final nextPlanName =
          (updatedPlanName != null && updatedPlanName.trim().isNotEmpty)
              ? updatedPlanName.trim()
              : m.planName;
      final nextMonthlyFee = updatedMonthlyFee ?? m.monthlyFee;
      final renewalBase =
          (m.status == MemberPaymentStatus.paid && m.subscriptionEndAt.isAfter(now))
              ? m.subscriptionEndAt
              : now;
      final nextEndAt = isSettled
          ? BillingCycleHelper.addMonthsAnchored(
              renewalBase,
              monthsCount,
              anchorDay: m.joinedAt.day,
            )
          : m.subscriptionEndAt;
      final next = m.copyWith(
        planName: nextPlanName,
        monthlyFee: nextMonthlyFee,
        status: isSettled ? MemberPaymentStatus.paid : MemberPaymentStatus.due,
        latePenalty: isSettled ? 0.0 : (lateFee > m.latePenalty ? lateFee : m.latePenalty),
        cyclePaidAmount: isSettled ? 0.0 : (m.cyclePaidAmount + effectivePaid + effectiveWaiver),
        lastPaidAt: now,
        subscriptionEndAt: nextEndAt,
      );
      updatedMembers.add(next);
      if (sync != null) {
        await sync.updateMember(next);
        await sync.insertPayment(gymId: state.activeGymId, payment: record, recordedBy: uid);
        await sync.insertStatusEvent(
          gymId: state.activeGymId,
          memberId: memberId,
          eventType: isSettled ? 'marked_paid' : 'marked_due',
          summary:
              'Payment ₹${effectivePaid.toStringAsFixed(0)} via $method • Remaining ₹${remaining.toStringAsFixed(2)}',
          actorId: uid,
        );
      }
    }

    final event = StatusEventItem(
      id: _uuid.v4(),
      memberId: memberId,
      title: isSettled
          ? 'Payment Settled (₹${effectivePaid.toStringAsFixed(0)})'
          : 'Partial Payment (₹${effectivePaid.toStringAsFixed(0)})',
      subtitle: 'Method: $method • Remaining: ₹${remaining.toStringAsFixed(2)}',
      timestamp: now,
    );

    state = state.copyWith(
      members: updatedMembers,
      payments: [record, ...state.payments],
      statusEvents: [event, ...state.statusEvents],
    );
  }

  Future<void> changeMemberPlan({
    required String memberId,
    required String planName,
    required double monthlyFee,
  }) async {
    final trimmed = planName.trim();
    if (trimmed.isEmpty || monthlyFee < 0) return;
    final target = state.members.where((m) => m.id == memberId).firstOrNull;
    if (target == null) return;
    if (target.planName == trimmed && target.monthlyFee == monthlyFee) return;

    final updated = target.copyWith(planName: trimmed, monthlyFee: monthlyFee);
    await updateMember(updated);

    final sync = SupabaseSyncService.tryGet();
    final uid = sync?.client.auth.currentUser?.id;
    final event = StatusEventItem(
      id: _uuid.v4(),
      memberId: memberId,
      title: 'Plan Changed to $trimmed',
      subtitle: '₹${target.monthlyFee.toStringAsFixed(0)} → ₹${monthlyFee.toStringAsFixed(0)}/mo',
      timestamp: DateTime.now(),
    );
    if (sync != null && state.activeGymId.isNotEmpty) {
      try {
        await sync.insertStatusEvent(
          gymId: state.activeGymId,
          memberId: memberId,
          eventType: 'profile_edited',
          summary: '${event.title} (${event.subtitle})',
          actorId: uid,
        );
      } catch (_) {}
    }
    state = state.copyWith(statusEvents: [event, ...state.statusEvents]);
  }

  Future<void> addMember({
    required String fullName,
    required String phone,
    required String planName,
    required double monthlyFee,
    required DateTime joinedAt,
    required bool whatsappOptIn,
    bool isPaidUpToDate = true,
    int lastPaidMonthsAgo = 1,
  }) async {
    final cycle = BillingCycleHelper.resolveInitialCycle(
      joinedAt: joinedAt,
      assumePaidUpToDate: isPaidUpToDate,
      lastPaidMonthsAgo: lastPaidMonthsAgo,
    );
    final code = 'GF-${1000 + state.members.length}';
    final sync = SupabaseSyncService.tryGet();
    if (sync != null && state.activeGymId.isNotEmpty) {
      final created = await sync.insertMember(
        gymId: state.activeGymId,
        memberCode: code,
        fullName: fullName,
        phone: phone,
        whatsappOptIn: whatsappOptIn,
        planName: planName,
        monthlyFee: monthlyFee,
        joinedAt: joinedAt,
        lastPaidAt: cycle.lastPaidAt,
        subscriptionEndAt: cycle.subscriptionEndAt,
        status: cycle.status,
      );
      state = state.copyWith(members: [created, ...state.members]);
      return;
    }

    final member = GymMember(
      id: 'mem-${_uuid.v4().substring(0, 8)}',
      gymId: state.activeGymId,
      memberCode: code,
      fullName: fullName.trim(),
      phone: phone.trim(),
      whatsappOptIn: whatsappOptIn,
      planName: planName.trim(),
      monthlyFee: monthlyFee,
      latePenalty: 0.0,
      joinedAt: joinedAt,
      lastPaidAt: cycle.lastPaidAt,
      subscriptionEndAt: cycle.subscriptionEndAt,
      status: cycle.status,
    );
    state = state.copyWith(members: [member, ...state.members]);
  }

  Future<void> bulkImportMembers(List<GymMember> imported) async {
    final sync = SupabaseSyncService.tryGet();
    if (sync != null && state.activeGymId.isNotEmpty) {
      final created = await sync.insertMembersBulk(state.activeGymId, imported);
      state = state.copyWith(members: [...created, ...state.members]);
      return;
    }
    state = state.copyWith(members: [...imported, ...state.members]);
  }

  Future<void> updateMember(GymMember updated) async {
    await SupabaseSyncService.tryGet()?.updateMember(updated);
    state = state.copyWith(
      members: state.members.map((m) => m.id == updated.id ? updated : m).toList(),
    );
  }

  Future<void> deleteMember(String memberId) async {
    await SupabaseSyncService.tryGet()?.softDeleteMember(memberId);
    final nextSelected = Set<String>.from(state.selectedMemberIds)..remove(memberId);
    state = state.copyWith(
      members: state.members.where((m) => m.id != memberId).toList(),
      selectedMemberIds: nextSelected,
    );
  }

  Future<void> addStatusNote(String memberId, String note) async {
    if (note.trim().isEmpty) return;
    final sync = SupabaseSyncService.tryGet();
    final uid = sync?.client.auth.currentUser?.id;
    if (sync != null && state.activeGymId.isNotEmpty) {
      await sync.insertStatusEvent(
        gymId: state.activeGymId,
        memberId: memberId,
        eventType: 'profile_edited',
        summary: note.trim(),
        actorId: uid,
      );
    }
    final event = StatusEventItem(
      id: _uuid.v4(),
      memberId: memberId,
      title: 'Trainer Note Added',
      subtitle: note.trim(),
      timestamp: DateTime.now(),
    );
    state = state.copyWith(statusEvents: [event, ...state.statusEvents]);
  }

  Future<void> updateWhatsAppSettings({
    required WhatsAppProvider provider,
    required bool autoReminders,
    required String template,
  }) async {
    if (state.activeGymId.isNotEmpty) {
      await SupabaseSyncService.tryGet()?.updateGymWhatsApp(
        gymId: state.activeGymId,
        provider: provider,
        autoReminders: autoReminders,
        template: template,
      );
    }
    final updatedGyms = state.gyms.map((g) {
      if (g.id != state.activeGymId) return g;
      return g.copyWith(
        whatsappProvider: provider,
        autoRemindersEnabled: autoReminders,
        reminderTemplate: template,
      );
    }).toList();
    state = state.copyWith(gyms: updatedGyms);
  }

  Future<List<GymPlan>> _loadPlansFromPrefs(String gymId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_gymPlansKeyPrefix$gymId');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.whereType<Map<String, dynamic>>().map((p) {
        return GymPlan(
          id: (p['id'] as String?) ?? 'plan-${_uuid.v4().substring(0, 8)}',
          gymId: gymId,
          name: (p['name'] as String?) ?? GymPlan.defaultPlanName,
          monthlyFee: (p['monthlyFee'] as num?)?.toDouble() ?? GymPlan.defaultMonthlyFee,
          sortOrder: (p['sortOrder'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _savePlansToPrefs(String gymId, List<GymPlan> plans) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        plans
            .map((p) => {
                  'id': p.id,
                  'name': p.name,
                  'monthlyFee': p.monthlyFee,
                  'sortOrder': p.sortOrder,
                })
            .toList(),
      );
      await prefs.setString('$_gymPlansKeyPrefix$gymId', encoded);
    } catch (_) {}
  }

  void _replaceGymPlansInState(String gymId, List<GymPlan> nextPlans) {
    final normalized = nextPlans.isNotEmpty
        ? nextPlans
        : [GymPlan.standardDefaultFor(gymId)];
    final updatedGyms = state.gyms.map((g) {
      if (g.id != gymId) return g;
      return g.copyWith(
        plans: normalized,
        defaultMonthlyFee: normalized.first.monthlyFee,
      );
    }).toList();
    state = state.copyWith(gyms: updatedGyms);
  }

  Future<void> addGymPlan({
    required String gymId,
    required String name,
    required double monthlyFee,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || monthlyFee < 0) return;
    final gym = state.gyms.where((g) => g.id == gymId).firstOrNull;
    if (gym == null) return;

    final current = List<GymPlan>.from(gym.effectivePlans);
    final sortOrder = current.length;
    GymPlan created = GymPlan(
      id: 'plan-${_uuid.v4().substring(0, 8)}',
      gymId: gymId,
      name: trimmed,
      monthlyFee: monthlyFee,
      sortOrder: sortOrder,
    );

    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      try {
        // Ensure a baseline plan row exists in DB before appending a 2nd plan if needed.
        if (current.length == 1 && current.first.id.startsWith('default-')) {
          final seededFirst = await sync.createGymPlan(
            gymId: gymId,
            name: current.first.name,
            monthlyFee: current.first.monthlyFee,
            sortOrder: 0,
          );
          current[0] = seededFirst;
        }
        created = await sync.createGymPlan(
          gymId: gymId,
          name: trimmed,
          monthlyFee: monthlyFee,
          sortOrder: sortOrder,
        );
      } catch (_) {}
    }

    final nextPlans = [...current, created];
    await _savePlansToPrefs(gymId, nextPlans);
    _replaceGymPlansInState(gymId, nextPlans);
  }

  Future<void> updateGymPlan({
    required String gymId,
    required GymPlan plan,
    required String name,
    required double monthlyFee,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || monthlyFee < 0) return;
    final gym = state.gyms.where((g) => g.id == gymId).firstOrNull;
    if (gym == null) return;

    GymPlan saved = plan.copyWith(name: trimmed, monthlyFee: monthlyFee);
    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      try {
        saved = await sync.updateGymPlan(
          gymId: gymId,
          plan: plan,
          name: trimmed,
          monthlyFee: monthlyFee,
        );
      } catch (_) {}
    }

    final nextPlans = gym.effectivePlans
        .map((p) => p.id == plan.id ? saved : p)
        .toList();
    await _savePlansToPrefs(gymId, nextPlans);
    _replaceGymPlansInState(gymId, nextPlans);
  }

  Future<void> removeGymPlan({
    required String gymId,
    required String planId,
  }) async {
    final gym = state.gyms.where((g) => g.id == gymId).firstOrNull;
    if (gym == null || gym.effectivePlans.length <= 1) return;

    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      try {
        await sync.deleteGymPlan(planId);
      } catch (_) {}
    }

    final remaining = gym.effectivePlans.where((p) => p.id != planId).toList();
    final reindexed = [
      for (var i = 0; i < remaining.length; i++) remaining[i].copyWith(sortOrder: i),
    ];
    await _savePlansToPrefs(gymId, reindexed);
    _replaceGymPlansInState(gymId, reindexed);
  }

  Future<List<GymScheme>> _loadSchemesFromPrefs(String gymId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_gymSchemesKeyPrefix$gymId');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.whereType<Map<String, dynamic>>().map((s) {
        return GymScheme(
          id: (s['id'] as String?) ?? 'scheme-${_uuid.v4().substring(0, 8)}',
          gymId: gymId,
          name: (s['name'] as String?) ?? 'Offer Scheme',
          planName: (s['planName'] as String?) ?? GymPlan.defaultPlanName,
          durationMonths: ((s['durationMonths'] as num?)?.toInt() ?? 3).clamp(1, 36),
          totalPrice: (s['totalPrice'] as num?)?.toDouble() ?? 1200.0,
          sortOrder: (s['sortOrder'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveSchemesToPrefs(String gymId, List<GymScheme> schemes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        schemes
            .map((s) => {
                  'id': s.id,
                  'name': s.name,
                  'planName': s.planName,
                  'durationMonths': s.durationMonths,
                  'totalPrice': s.totalPrice,
                  'sortOrder': s.sortOrder,
                })
            .toList(),
      );
      await prefs.setString('$_gymSchemesKeyPrefix$gymId', encoded);
    } catch (_) {}
  }

  void _replaceGymSchemesInState(String gymId, List<GymScheme> nextSchemes) {
    final updatedGyms = state.gyms.map((g) {
      if (g.id != gymId) return g;
      return g.copyWith(schemes: nextSchemes);
    }).toList();
    state = state.copyWith(gyms: updatedGyms);
  }

  Future<void> addGymScheme({
    required String gymId,
    required String name,
    required String planName,
    required int durationMonths,
    required double totalPrice,
  }) async {
    final trimmed = name.trim();
    final trimmedPlan = planName.trim().isEmpty ? GymPlan.defaultPlanName : planName.trim();
    if (trimmed.isEmpty || durationMonths < 1 || totalPrice < 0) return;
    final gym = state.gyms.where((g) => g.id == gymId).firstOrNull;
    if (gym == null) return;

    final current = List<GymScheme>.from(gym.schemes);
    final sortOrder = current.length;
    GymScheme created = GymScheme(
      id: 'scheme-${_uuid.v4().substring(0, 8)}',
      gymId: gymId,
      name: trimmed,
      planName: trimmedPlan,
      durationMonths: durationMonths,
      totalPrice: totalPrice,
      sortOrder: sortOrder,
    );

    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      try {
        created = await sync.createGymScheme(
          gymId: gymId,
          name: trimmed,
          planName: trimmedPlan,
          durationMonths: durationMonths,
          totalPrice: totalPrice,
          sortOrder: sortOrder,
        );
      } catch (_) {}
    }

    final nextSchemes = [...current, created];
    await _saveSchemesToPrefs(gymId, nextSchemes);
    _replaceGymSchemesInState(gymId, nextSchemes);
  }

  Future<void> updateGymScheme({
    required String gymId,
    required GymScheme scheme,
    required String name,
    required String planName,
    required int durationMonths,
    required double totalPrice,
  }) async {
    final trimmed = name.trim();
    final trimmedPlan = planName.trim().isEmpty ? GymPlan.defaultPlanName : planName.trim();
    if (trimmed.isEmpty || durationMonths < 1 || totalPrice < 0) return;
    final gym = state.gyms.where((g) => g.id == gymId).firstOrNull;
    if (gym == null) return;

    GymScheme saved = scheme.copyWith(
      name: trimmed,
      planName: trimmedPlan,
      durationMonths: durationMonths,
      totalPrice: totalPrice,
    );
    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      try {
        saved = await sync.updateGymScheme(
          scheme: scheme,
          name: trimmed,
          planName: trimmedPlan,
          durationMonths: durationMonths,
          totalPrice: totalPrice,
        );
      } catch (_) {}
    }

    final nextSchemes = gym.schemes
        .map((s) => s.id == scheme.id ? saved : s)
        .toList();
    await _saveSchemesToPrefs(gymId, nextSchemes);
    _replaceGymSchemesInState(gymId, nextSchemes);
  }

  Future<void> removeGymScheme({
    required String gymId,
    required String schemeId,
  }) async {
    final gym = state.gyms.where((g) => g.id == gymId).firstOrNull;
    if (gym == null) return;

    final sync = SupabaseSyncService.tryGet();
    if (sync != null) {
      try {
        await sync.deleteGymScheme(schemeId);
      } catch (_) {}
    }

    final remaining = gym.schemes.where((s) => s.id != schemeId).toList();
    final reindexed = [
      for (var i = 0; i < remaining.length; i++) remaining[i].copyWith(sortOrder: i),
    ];
    await _saveSchemesToPrefs(gymId, reindexed);
    _replaceGymSchemesInState(gymId, reindexed);
  }

  void toggleSubscriptionBillingCycle(bool isAnnual) {
    final sub = state.subscription;
    if (sub == null) return;
    state = state.copyWith(
      subscription: MaintenanceSubscription(
        planName: sub.planName,
        monthlyBase: sub.monthlyBase,
        gstPercent: sub.gstPercent,
        isAnnual: isAnnual,
        isActive: sub.isActive,
        whatsappQuotaUsed: sub.whatsappQuotaUsed,
        whatsappQuotaLimit: sub.whatsappQuotaLimit,
        renewsAt: sub.renewsAt,
      ),
    );
  }
}

final gymFlowProvider = StateNotifierProvider<GymFlowNotifier, GymFlowState>((ref) {
  return GymFlowNotifier();
});

final searchOverlayOpenProvider = StateProvider<bool>((ref) => false);
