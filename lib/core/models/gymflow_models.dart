enum MemberPaymentStatus { paid, due, frozen }

enum MemberSortMode { daysLeftAsc, mostOverdueDesc, nameAsc, newestFirst }

enum MemberFilterMode { all, pendingDues, expiringSoon }

enum WhatsAppProvider { metaCloud, twilio }

enum WhatsAppDeliveryStatus { queued, sent, delivered, read, failed }

class TrainerProfile {
  final String id;
  final String fullName;
  final String email;
  final String roleLabel;

  const TrainerProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.roleLabel,
  });
}

class GymPlan {
  final String id;
  final String gymId;
  final String name;
  final double monthlyFee;
  final int sortOrder;

  static const defaultPlanName = 'Standard Plan';
  static const defaultMonthlyFee = 500.0;

  const GymPlan({
    required this.id,
    required this.gymId,
    required this.name,
    required this.monthlyFee,
    this.sortOrder = 0,
  });

  static GymPlan standardDefaultFor(String gymId) => GymPlan(
        id: 'default-$gymId',
        gymId: gymId,
        name: defaultPlanName,
        monthlyFee: defaultMonthlyFee,
      );

  /// Returns deduplicated selectable plan options for [member] along with the
  /// currently matching option so DropdownButtons never hit duplicate/missing values.
  static ({List<GymPlan> options, GymPlan selected}) resolveForMember(
    GymBranch? gym,
    GymMember member,
  ) {
    final base = gym?.effectivePlans ?? [standardDefaultFor(member.gymId)];
    final seenIds = <String>{};
    final options = <GymPlan>[];
    for (final p in base) {
      if (seenIds.add(p.id)) options.add(p);
    }

    final targetName = member.planName.trim().toLowerCase();
    for (final p in options) {
      if (p.name.trim().toLowerCase() == targetName &&
          (p.monthlyFee - member.monthlyFee).abs() < 0.01) {
        return (options: options, selected: p);
      }
    }
    for (final p in options) {
      if (p.name.trim().toLowerCase() == targetName) {
        final adjusted = p.copyWith(monthlyFee: member.monthlyFee);
        if ((adjusted.monthlyFee - member.monthlyFee).abs() < 0.01 &&
            (p.monthlyFee - member.monthlyFee).abs() < 0.01) {
          return (options: options, selected: p);
        }
        break;
      }
    }

    final custom = GymPlan(
      id: 'member-custom-${member.id}',
      gymId: member.gymId,
      name: member.planName.trim().isEmpty ? defaultPlanName : member.planName.trim(),
      monthlyFee: member.monthlyFee,
      sortOrder: -1,
    );
    return (options: [custom, ...options], selected: custom);
  }

  /// Finds the appropriate higher-tier plan when [effectiveAmount] exceeds
  /// [baselinePlan.monthlyFee]. Returns null when no higher plan exists or when
  /// [effectiveAmount] does not exceed [baselinePlan.monthlyFee].
  static GymPlan? detectAutoUpgrade({
    required List<GymPlan> availablePlans,
    required GymPlan baselinePlan,
    required double effectiveAmount,
  }) {
    if (effectiveAmount <= baselinePlan.monthlyFee + 0.01) return null;
    final higher = availablePlans
        .where((p) => p.id != baselinePlan.id && p.monthlyFee > baselinePlan.monthlyFee + 0.01)
        .toList()
      ..sort((a, b) => a.monthlyFee.compareTo(b.monthlyFee));
    if (higher.isEmpty) return null;
    for (final p in higher) {
      if (p.monthlyFee + 0.01 >= effectiveAmount) {
        return p;
      }
    }
    return higher.last;
  }

  GymPlan copyWith({
    String? id,
    String? name,
    double? monthlyFee,
    int? sortOrder,
  }) {
    return GymPlan(
      id: id ?? this.id,
      gymId: gymId,
      name: name ?? this.name,
      monthlyFee: monthlyFee ?? this.monthlyFee,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class GymScheme {
  final String id;
  final String gymId;
  final String name;
  final String planName;
  final int durationMonths;
  final double totalPrice;
  final int sortOrder;

  const GymScheme({
    required this.id,
    required this.gymId,
    required this.name,
    this.planName = GymPlan.defaultPlanName,
    required this.durationMonths,
    required this.totalPrice,
    this.sortOrder = 0,
  });

  double get effectiveMonthlyRate =>
      durationMonths > 0 ? totalPrice / durationMonths : totalPrice;

  String resolvedPlanName([GymBranch? gym]) {
    final trimmed = planName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return gym?.primaryPlan.name ?? GymPlan.defaultPlanName;
  }

  GymScheme copyWith({
    String? id,
    String? name,
    String? planName,
    int? durationMonths,
    double? totalPrice,
    int? sortOrder,
  }) {
    return GymScheme(
      id: id ?? this.id,
      gymId: gymId,
      name: name ?? this.name,
      planName: planName ?? this.planName,
      durationMonths: durationMonths ?? this.durationMonths,
      totalPrice: totalPrice ?? this.totalPrice,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class GymBranch {
  final String id;
  final String name;
  final String city;
  final double defaultMonthlyFee;
  final WhatsAppProvider whatsappProvider;
  final String whatsappSenderNumber;
  final bool autoRemindersEnabled;
  final String reminderTemplate;
  final List<GymPlan> plans;
  final List<GymScheme> schemes;

  const GymBranch({
    required this.id,
    required this.name,
    required this.city,
    required this.defaultMonthlyFee,
    required this.whatsappProvider,
    required this.whatsappSenderNumber,
    required this.autoRemindersEnabled,
    required this.reminderTemplate,
    this.plans = const [],
    this.schemes = const [],
  });

  List<GymPlan> get effectivePlans =>
      plans.isNotEmpty ? plans : [GymPlan.standardDefaultFor(id)];

  GymPlan get primaryPlan => effectivePlans.first;

  GymBranch copyWith({
    String? name,
    String? city,
    double? defaultMonthlyFee,
    WhatsAppProvider? whatsappProvider,
    String? whatsappSenderNumber,
    bool? autoRemindersEnabled,
    String? reminderTemplate,
    List<GymPlan>? plans,
    List<GymScheme>? schemes,
  }) {
    return GymBranch(
      id: id,
      name: name ?? this.name,
      city: city ?? this.city,
      defaultMonthlyFee: defaultMonthlyFee ?? this.defaultMonthlyFee,
      whatsappProvider: whatsappProvider ?? this.whatsappProvider,
      whatsappSenderNumber: whatsappSenderNumber ?? this.whatsappSenderNumber,
      autoRemindersEnabled: autoRemindersEnabled ?? this.autoRemindersEnabled,
      reminderTemplate: reminderTemplate ?? this.reminderTemplate,
      plans: plans ?? this.plans,
      schemes: schemes ?? this.schemes,
    );
  }
}

class GymMember {
  final String id;
  final String gymId;
  final String memberCode;
  final String fullName;
  final String phone;
  final bool whatsappOptIn;
  final String planName;
  final double monthlyFee;
  final double latePenalty;
  final double cyclePaidAmount;
  final DateTime joinedAt;
  final DateTime? lastPaidAt;
  final DateTime subscriptionEndAt;
  final MemberPaymentStatus status;

  const GymMember({
    required this.id,
    required this.gymId,
    required this.memberCode,
    required this.fullName,
    required this.phone,
    required this.whatsappOptIn,
    required this.planName,
    required this.monthlyFee,
    required this.latePenalty,
    this.cyclePaidAmount = 0.0,
    required this.joinedAt,
    required this.lastPaidAt,
    required this.subscriptionEndAt,
    required this.status,
  });

  /// Positive = days remaining until expiry; negative = days overdue.
  int daysLeftFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(subscriptionEndAt.year, subscriptionEndAt.month, subscriptionEndAt.day);
    return end.difference(today).inDays;
  }

  double get cycleTotal => monthlyFee + latePenalty;
  double get paidInCurrentCycle => status == MemberPaymentStatus.paid
      ? cycleTotal
      : cyclePaidAmount.clamp(0.0, cycleTotal);
  double get totalDue => status == MemberPaymentStatus.paid
      ? 0.0
      : (cycleTotal - cyclePaidAmount).clamp(0.0, double.infinity);
  bool get isPartiallyPaid =>
      status == MemberPaymentStatus.due &&
      paidInCurrentCycle > 0.01 &&
      totalDue > 0.01;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return fullName.isNotEmpty ? fullName[0].toUpperCase() : 'M';
  }

  GymMember copyWith({
    String? gymId,
    String? fullName,
    String? phone,
    bool? whatsappOptIn,
    String? planName,
    double? monthlyFee,
    double? latePenalty,
    double? cyclePaidAmount,
    DateTime? joinedAt,
    DateTime? lastPaidAt,
    DateTime? subscriptionEndAt,
    MemberPaymentStatus? status,
  }) {
    return GymMember(
      id: id,
      gymId: gymId ?? this.gymId,
      memberCode: memberCode,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      whatsappOptIn: whatsappOptIn ?? this.whatsappOptIn,
      planName: planName ?? this.planName,
      monthlyFee: monthlyFee ?? this.monthlyFee,
      latePenalty: latePenalty ?? this.latePenalty,
      cyclePaidAmount: cyclePaidAmount ?? this.cyclePaidAmount,
      joinedAt: joinedAt ?? this.joinedAt,
      lastPaidAt: lastPaidAt ?? this.lastPaidAt,
      subscriptionEndAt: subscriptionEndAt ?? this.subscriptionEndAt,
      status: status ?? this.status,
    );
  }
}

class PaymentRecord {
  final String id;
  final String memberId;
  final String cycleLabel;
  final double baseAmount;
  final double lateFee;
  final double waiverAmount;
  final double amountPaid;
  final double remainingDue;
  final String method;
  final String note;
  final DateTime paidAt;

  const PaymentRecord({
    required this.id,
    required this.memberId,
    required this.cycleLabel,
    required this.baseAmount,
    required this.lateFee,
    required this.waiverAmount,
    required this.amountPaid,
    required this.remainingDue,
    required this.method,
    required this.note,
    required this.paidAt,
  });
}

class StatusEventItem {
  final String id;
  final String memberId;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final WhatsAppDeliveryStatus? deliveryStatus;

  const StatusEventItem({
    required this.id,
    required this.memberId,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    this.deliveryStatus,
  });
}

class MaintenanceSubscription {
  final String planName;
  final double monthlyBase;
  final double gstPercent;
  final bool isAnnual;
  final bool isActive;
  final int whatsappQuotaUsed;
  final int whatsappQuotaLimit;
  final DateTime renewsAt;

  const MaintenanceSubscription({
    required this.planName,
    required this.monthlyBase,
    required this.gstPercent,
    required this.isAnnual,
    required this.isActive,
    required this.whatsappQuotaUsed,
    required this.whatsappQuotaLimit,
    required this.renewsAt,
  });

  double get subtotal => isAnnual ? monthlyBase * 10 : monthlyBase;
  double get gstAmount => subtotal * (gstPercent / 100);
  double get totalPayable => subtotal + gstAmount;
}
