import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/gymflow_models.dart';
import 'desktop_oauth.dart';

/// Handles all live Supabase Auth and Postgres reads/writes.
class SupabaseSyncService {
  final SupabaseClient client;

  SupabaseSyncService(this.client);

  static SupabaseSyncService? tryGet() {
    try {
      return SupabaseSyncService(Supabase.instance.client);
    } catch (_) {
      return null;
    }
  }

  Future<void> signInWithGoogle() async {
    if (!kIsWeb && isDesktopOAuthPlatform) {
      final oauth = await startDesktopLoopbackOAuth();
      try {
        final launched = await client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: oauth.redirectUri.toString(),
          authScreenLaunchMode: LaunchMode.externalApplication,
        );
        if (!launched) {
          throw Exception('Could not open browser for Google sign-in.');
        }
        final callbackUri = await oauth.waitForCallback;
        await client.auth.getSessionFromUrl(callbackUri);
      } finally {
        await oauth.close();
      }
      return;
    }
    await client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb
          ? Uri.base.replace(query: null, fragment: null).toString()
          : 'com.gymflow.app://login-callback',
    );
  }

  Future<void> signOut() async {
    await client.auth.signOut();
  }

  Future<void> ensureProfile(User user) async {
    final fullName = (user.userMetadata?['full_name'] as String?) ??
        (user.userMetadata?['name'] as String?) ??
        (user.email?.split('@').first ?? 'Trainer');
    await client.from('profiles').upsert({
      'id': user.id,
      'full_name': fullName,
      'email': user.email ?? '',
      'avatar_url': user.userMetadata?['avatar_url'] as String?,
    });
  }

  Future<String> joinGymByCode(String inviteCode) async {
    final res = await client.rpc('join_gym_by_code', params: {'invite_code': inviteCode.trim()});
    return res as String;
  }

  Future<List<GymBranch>> fetchGyms() async {
    List<dynamic> rows;
    try {
      rows = await client
          .from('gyms')
          .select('*, gym_plans(*), gym_schemes(*)')
          .order('created_at') as List<dynamic>;
    } catch (_) {
      try {
        rows = await client.from('gyms').select('*, gym_plans(*)').order('created_at') as List<dynamic>;
      } catch (_) {
        rows = await client.from('gyms').select().order('created_at') as List<dynamic>;
      }
    }
    return rows.map((r) {
      final m = r as Map<String, dynamic>;
      final gymId = m['id'] as String;
      final parsedPlans = _parseGymPlans(gymId, m['gym_plans']);
      final parsedSchemes = _parseGymSchemes(gymId, m['gym_schemes']);
      final fallbackFee = parsedPlans.isNotEmpty
          ? parsedPlans.first.monthlyFee
          : ((m['default_monthly_fee'] as num?)?.toDouble() ?? GymPlan.defaultMonthlyFee);
      return GymBranch(
        id: gymId,
        name: m['name'] as String,
        city: m['city'] as String? ?? '',
        defaultMonthlyFee: fallbackFee,
        whatsappProvider: m['whatsapp_provider'] == 'twilio'
            ? WhatsAppProvider.twilio
            : WhatsAppProvider.metaCloud,
        whatsappSenderNumber: m['whatsapp_sender_number'] as String? ?? '',
        autoRemindersEnabled: m['whatsapp_auto_remind'] as bool? ?? true,
        reminderTemplate: m['whatsapp_template'] as String? ?? '',
        plans: parsedPlans,
        schemes: parsedSchemes,
      );
    }).toList();
  }

  List<GymScheme> _parseGymSchemes(String gymId, dynamic raw) {
    if (raw is! List) return const [];
    final rows = raw.whereType<Map<String, dynamic>>().toList()
      ..sort((a, b) {
        final orderCmp = ((a['sort_order'] as num?)?.toInt() ?? 0)
            .compareTo((b['sort_order'] as num?)?.toInt() ?? 0);
        if (orderCmp != 0) return orderCmp;
        return (a['created_at']?.toString() ?? '').compareTo(b['created_at']?.toString() ?? '');
      });
    return rows
        .map(
          (s) => GymScheme(
            id: s['id'] as String,
            gymId: (s['gym_id'] as String?) ?? gymId,
            name: s['name'] as String? ?? 'Offer Scheme',
            planName: (s['plan_name'] as String?)?.trim().isNotEmpty == true
                ? (s['plan_name'] as String).trim()
                : GymPlan.defaultPlanName,
            durationMonths: ((s['duration_months'] as num?)?.toInt() ?? 3).clamp(1, 36),
            totalPrice: (s['total_price'] as num?)?.toDouble() ?? 1200.0,
            sortOrder: (s['sort_order'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }

  List<GymPlan> _parseGymPlans(String gymId, dynamic raw) {
    if (raw is! List) return const [];
    final rows = raw.whereType<Map<String, dynamic>>().toList()
      ..sort((a, b) {
        final orderCmp = ((a['sort_order'] as num?)?.toInt() ?? 0)
            .compareTo((b['sort_order'] as num?)?.toInt() ?? 0);
        if (orderCmp != 0) return orderCmp;
        return (a['created_at']?.toString() ?? '').compareTo(b['created_at']?.toString() ?? '');
      });
    return rows
        .map(
          (p) => GymPlan(
            id: p['id'] as String,
            gymId: (p['gym_id'] as String?) ?? gymId,
            name: p['name'] as String? ?? GymPlan.defaultPlanName,
            monthlyFee: (p['monthly_fee'] as num?)?.toDouble() ?? GymPlan.defaultMonthlyFee,
            sortOrder: (p['sort_order'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }

  Future<GymBranch> createGym({
    required String ownerId,
    required String name,
    required String city,
  }) async {
    final res = await client
        .from('gyms')
        .insert({
          'owner_id': ownerId,
          'name': name.trim(),
          'city': city.trim(),
          'default_monthly_fee': GymPlan.defaultMonthlyFee,
        })
        .select()
        .single();
    final gymId = res['id'] as String;
    var plans = <GymPlan>[];
    try {
      final planRows = await client.from('gym_plans').select().eq('gym_id', gymId).order('sort_order');
      plans = _parseGymPlans(gymId, planRows);
      if (plans.isEmpty) {
        final inserted = await createGymPlan(
          gymId: gymId,
          name: GymPlan.defaultPlanName,
          monthlyFee: GymPlan.defaultMonthlyFee,
          sortOrder: 0,
        );
        plans = [inserted];
      }
    } catch (_) {
      plans = [GymPlan.standardDefaultFor(gymId)];
    }
    return GymBranch(
      id: gymId,
      name: res['name'] as String,
      city: res['city'] as String? ?? '',
      defaultMonthlyFee: (res['default_monthly_fee'] as num?)?.toDouble() ?? GymPlan.defaultMonthlyFee,
      whatsappProvider: WhatsAppProvider.metaCloud,
      whatsappSenderNumber: res['whatsapp_sender_number'] as String? ?? '',
      autoRemindersEnabled: res['whatsapp_auto_remind'] as bool? ?? true,
      reminderTemplate: res['whatsapp_template'] as String? ?? '',
      plans: plans,
    );
  }

  Future<GymPlan> createGymPlan({
    required String gymId,
    required String name,
    required double monthlyFee,
    required int sortOrder,
  }) async {
    final res = await client
        .from('gym_plans')
        .insert({
          'gym_id': gymId,
          'name': name.trim(),
          'monthly_fee': monthlyFee,
          'sort_order': sortOrder,
        })
        .select()
        .single();
    return GymPlan(
      id: res['id'] as String,
      gymId: res['gym_id'] as String,
      name: res['name'] as String,
      monthlyFee: (res['monthly_fee'] as num).toDouble(),
      sortOrder: (res['sort_order'] as num?)?.toInt() ?? sortOrder,
    );
  }

  Future<GymPlan> updateGymPlan({
    required String gymId,
    required GymPlan plan,
    required String name,
    required double monthlyFee,
  }) async {
    GymPlan saved;
    if (plan.id.startsWith('default-')) {
      saved = await createGymPlan(
        gymId: gymId,
        name: name,
        monthlyFee: monthlyFee,
        sortOrder: plan.sortOrder,
      );
    } else {
      final res = await client
          .from('gym_plans')
          .update({
            'name': name.trim(),
            'monthly_fee': monthlyFee,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', plan.id)
          .select()
          .single();
      saved = GymPlan(
        id: res['id'] as String,
        gymId: res['gym_id'] as String,
        name: res['name'] as String,
        monthlyFee: (res['monthly_fee'] as num).toDouble(),
        sortOrder: (res['sort_order'] as num?)?.toInt() ?? plan.sortOrder,
      );
    }
    if (saved.sortOrder == 0) {
      await client.from('gyms').update({'default_monthly_fee': monthlyFee}).eq('id', gymId);
    }
    return saved;
  }

  Future<void> deleteGymPlan(String planId) async {
    if (planId.startsWith('default-')) return;
    await client.from('gym_plans').delete().eq('id', planId);
  }

  Future<GymScheme> createGymScheme({
    required String gymId,
    required String name,
    required String planName,
    required int durationMonths,
    required double totalPrice,
    required int sortOrder,
  }) async {
    Map<String, dynamic> res;
    try {
      res = await client
          .from('gym_schemes')
          .insert({
            'gym_id': gymId,
            'name': name.trim(),
            'plan_name': planName.trim(),
            'duration_months': durationMonths,
            'total_price': totalPrice,
            'sort_order': sortOrder,
          })
          .select()
          .single();
    } catch (_) {
      res = await client
          .from('gym_schemes')
          .insert({
            'gym_id': gymId,
            'name': name.trim(),
            'duration_months': durationMonths,
            'total_price': totalPrice,
            'sort_order': sortOrder,
          })
          .select()
          .single();
    }
    return GymScheme(
      id: res['id'] as String,
      gymId: res['gym_id'] as String,
      name: res['name'] as String,
      planName: (res['plan_name'] as String?)?.trim().isNotEmpty == true
          ? (res['plan_name'] as String).trim()
          : planName.trim(),
      durationMonths: (res['duration_months'] as num).toInt(),
      totalPrice: (res['total_price'] as num).toDouble(),
      sortOrder: (res['sort_order'] as num?)?.toInt() ?? sortOrder,
    );
  }

  Future<GymScheme> updateGymScheme({
    required GymScheme scheme,
    required String name,
    required String planName,
    required int durationMonths,
    required double totalPrice,
  }) async {
    Map<String, dynamic> res;
    try {
      res = await client
          .from('gym_schemes')
          .update({
            'name': name.trim(),
            'plan_name': planName.trim(),
            'duration_months': durationMonths,
            'total_price': totalPrice,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', scheme.id)
          .select()
          .single();
    } catch (_) {
      res = await client
          .from('gym_schemes')
          .update({
            'name': name.trim(),
            'duration_months': durationMonths,
            'total_price': totalPrice,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', scheme.id)
          .select()
          .single();
    }
    return GymScheme(
      id: res['id'] as String,
      gymId: res['gym_id'] as String,
      name: res['name'] as String,
      planName: (res['plan_name'] as String?)?.trim().isNotEmpty == true
          ? (res['plan_name'] as String).trim()
          : planName.trim(),
      durationMonths: (res['duration_months'] as num).toInt(),
      totalPrice: (res['total_price'] as num).toDouble(),
      sortOrder: (res['sort_order'] as num?)?.toInt() ?? scheme.sortOrder,
    );
  }

  Future<void> deleteGymScheme(String schemeId) async {
    await client.from('gym_schemes').delete().eq('id', schemeId);
  }

  Future<void> deleteGym(String gymId) async {
    await client.from('gyms').delete().eq('id', gymId);
  }

  Future<void> updateGymWhatsApp({
    required String gymId,
    required WhatsAppProvider provider,
    required bool autoReminders,
    required String template,
  }) async {
    await client.from('gyms').update({
      'whatsapp_provider': provider == WhatsAppProvider.twilio ? 'twilio' : 'meta_cloud',
      'whatsapp_auto_remind': autoReminders,
      'whatsapp_template': template,
    }).eq('id', gymId);
  }

  Future<List<GymMember>> fetchMembers(String gymId) async {
    final rows = await client
        .from('members')
        .select()
        .eq('gym_id', gymId)
        .isFilter('archived_at', null)
        .order('subscription_end_at');
    return (rows as List).map((r) => _memberFromRow(r as Map<String, dynamic>)).toList();
  }

  Future<GymMember> insertMember({
    required String gymId,
    required String memberCode,
    required String fullName,
    required String phone,
    required bool whatsappOptIn,
    required String planName,
    required double monthlyFee,
    required DateTime joinedAt,
    required DateTime? lastPaidAt,
    required DateTime subscriptionEndAt,
    required MemberPaymentStatus status,
  }) async {
    final res = await client
        .from('members')
        .insert({
          'gym_id': gymId,
          'member_code': memberCode,
          'full_name': fullName.trim(),
          'phone_e164': phone.trim(),
          'whatsapp_opt_in': whatsappOptIn,
          'plan_name': planName.trim(),
          'monthly_fee': monthlyFee,
          'late_penalty': 0.0,
          'joined_at': joinedAt.toIso8601String().split('T').first,
          'last_paid_at': lastPaidAt?.toIso8601String().split('T').first,
          'subscription_end_at': subscriptionEndAt.toIso8601String().split('T').first,
          'payment_status': status.name,
        })
        .select()
        .single();
    return _memberFromRow(res);
  }

  Future<List<GymMember>> insertMembersBulk(String gymId, List<GymMember> members) async {
    if (members.isEmpty) return [];
    final payload = members
        .map((m) => {
              'gym_id': gymId,
              'member_code': m.memberCode,
              'full_name': m.fullName,
              'phone_e164': m.phone,
              'whatsapp_opt_in': m.whatsappOptIn,
              'plan_name': m.planName,
              'monthly_fee': m.monthlyFee,
              'late_penalty': m.latePenalty,
              'joined_at': m.joinedAt.toIso8601String().split('T').first,
              'last_paid_at': m.lastPaidAt?.toIso8601String().split('T').first,
              'subscription_end_at': m.subscriptionEndAt.toIso8601String().split('T').first,
              'payment_status': m.status.name,
            })
        .toList();
    final rows = await client.from('members').insert(payload).select();
    return (rows as List).map((r) => _memberFromRow(r as Map<String, dynamic>)).toList();
  }

  Future<void> updateMember(GymMember m) async {
    await client.from('members').update({
      'full_name': m.fullName,
      'phone_e164': m.phone,
      'whatsapp_opt_in': m.whatsappOptIn,
      'plan_name': m.planName,
      'monthly_fee': m.monthlyFee,
      'late_penalty': m.latePenalty,
      'last_paid_at': m.lastPaidAt?.toIso8601String().split('T').first,
      'subscription_end_at': m.subscriptionEndAt.toIso8601String().split('T').first,
      'payment_status': m.status.name,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', m.id);
  }

  Future<void> softDeleteMember(String memberId) async {
    await client
        .from('members')
        .update({'archived_at': DateTime.now().toIso8601String()})
        .eq('id', memberId);
  }

  Future<List<PaymentRecord>> fetchPayments(String gymId) async {
    final rows = await client.from('payments').select().eq('gym_id', gymId).order('paid_at', ascending: false);
    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      return PaymentRecord(
        id: m['id'] as String,
        memberId: m['member_id'] as String,
        cycleLabel: m['cycle_label'] as String? ?? '',
        baseAmount: (m['base_amount'] as num).toDouble(),
        lateFee: (m['late_fee'] as num?)?.toDouble() ?? 0.0,
        waiverAmount: (m['waiver_amount'] as num?)?.toDouble() ?? 0.0,
        amountPaid: (m['amount_paid'] as num).toDouble(),
        remainingDue: (m['remaining_due'] as num?)?.toDouble() ?? 0.0,
        method: m['method'] as String? ?? 'upi',
        note: m['note'] as String? ?? '',
        paidAt: DateTime.tryParse(m['paid_at']?.toString() ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> insertPayment({
    required String gymId,
    required PaymentRecord payment,
    required String? recordedBy,
  }) async {
    await client.from('payments').insert({
      'member_id': payment.memberId,
      'gym_id': gymId,
      'cycle_label': payment.cycleLabel,
      'base_amount': payment.baseAmount,
      'late_fee': payment.lateFee,
      'waiver_amount': payment.waiverAmount,
      'amount_paid': payment.amountPaid,
      'remaining_due': payment.remainingDue,
      'method': payment.method.toLowerCase().contains('upi')
          ? 'upi'
          : payment.method.toLowerCase().contains('cash')
              ? 'cash'
              : 'card',
      'note': payment.note,
      'recorded_by': recordedBy,
    });
  }

  Future<List<StatusEventItem>> fetchStatusEvents(String gymId) async {
    final rows = await client.from('status_events').select().eq('gym_id', gymId).order('created_at', ascending: false);
    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      return StatusEventItem(
        id: m['id'] as String,
        memberId: m['member_id'] as String,
        title: m['event_type'] as String? ?? 'event',
        subtitle: m['summary'] as String? ?? '',
        timestamp: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> insertStatusEvent({
    required String gymId,
    required String memberId,
    required String eventType,
    required String summary,
    required String? actorId,
  }) async {
    await client.from('status_events').insert({
      'gym_id': gymId,
      'member_id': memberId,
      'event_type': eventType,
      'summary': summary,
      'actor_id': actorId,
    });
  }

  Future<MaintenanceSubscription?> fetchSubscription(String ownerId) async {
    final res = await client.from('saas_subscriptions').select().eq('owner_id', ownerId).maybeSingle();
    if (res == null) return null;
    final planCode = res['plan_code'] as String? ?? 'monthly_590';
    return MaintenanceSubscription(
      planName: 'GymFlow Standard (WhatsApp API + Cloud Sync)',
      monthlyBase: (res['base_amount'] as num?)?.toDouble() ?? 500.0,
      gstPercent: 18.0,
      isAnnual: planCode == 'annual_5900',
      isActive: res['status'] == 'active' || res['status'] == 'grace',
      whatsappQuotaUsed: res['whatsapp_quota_used'] as int? ?? 0,
      whatsappQuotaLimit: res['whatsapp_quota_limit'] as int? ?? 1000,
      renewsAt: DateTime.tryParse(res['current_period_end']?.toString() ?? '') ?? DateTime.now().add(const Duration(days: 30)),
    );
  }

  GymMember _memberFromRow(Map<String, dynamic> m) {
    final statusStr = m['payment_status'] as String? ?? 'due';
    return GymMember(
      id: m['id'] as String,
      gymId: m['gym_id'] as String,
      memberCode: m['member_code'] as String? ?? 'GF-000',
      fullName: m['full_name'] as String,
      phone: m['phone_e164'] as String,
      whatsappOptIn: m['whatsapp_opt_in'] as bool? ?? true,
      planName: m['plan_name'] as String? ?? GymPlan.defaultPlanName,
      monthlyFee: (m['monthly_fee'] as num?)?.toDouble() ?? GymPlan.defaultMonthlyFee,
      latePenalty: (m['late_penalty'] as num?)?.toDouble() ?? 0.0,
      joinedAt: DateTime.tryParse(m['joined_at']?.toString() ?? '') ?? DateTime.now(),
      lastPaidAt: m['last_paid_at'] != null ? DateTime.tryParse(m['last_paid_at'].toString()) : null,
      subscriptionEndAt: DateTime.tryParse(m['subscription_end_at']?.toString() ?? '') ?? DateTime.now(),
      status: statusStr == 'paid'
          ? MemberPaymentStatus.paid
          : statusStr == 'frozen'
              ? MemberPaymentStatus.frozen
              : MemberPaymentStatus.due,
    );
  }
}
