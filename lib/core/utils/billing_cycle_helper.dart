import '../models/gymflow_models.dart';

/// Computes billing cycles anchored to a member's join day-of-month so
/// onboarding backdated members rolls monthly renewal cycles forward cleanly
/// instead of leaving `subscriptionEndAt` years in the past.
class BillingCycleHelper {
  /// Returns a valid [DateTime] in `(year, month)` clamping [day] to the month's length.
  static DateTime clampedDate(int year, int month, int day) {
    final normalizedMonth = ((month - 1) % 12) + 1;
    final yearOffset = (month - 1) ~/ 12;
    final targetYear = year + yearOffset;
    final lastDay = DateTime(targetYear, normalizedMonth + 1, 0).day;
    return DateTime(targetYear, normalizedMonth, day.clamp(1, lastDay));
  }

  /// Adds [months] calendar months while keeping [anchorDay] (e.g. 15th -> 15th).
  static DateTime addMonthsAnchored(DateTime date, int months, {int? anchorDay}) {
    final targetMonthTotal = (date.year * 12 + (date.month - 1)) + months;
    final targetYear = targetMonthTotal ~/ 12;
    final targetMonth = (targetMonthTotal % 12) + 1;
    return clampedDate(targetYear, targetMonth, anchorDay ?? date.day);
  }

  /// Resolves [lastPaidAt], [subscriptionEndAt], and [status] for a member
  /// joining on [joinedAt], keeping the renewal day anchored to `joinedAt.day`.
  ///
  /// When [assumePaidUpToDate] is true (default), full monthly cycles are rolled
  /// forward up to [today] so an existing member from 2025 gets an active current
  /// billing cycle ending on their next monthly renewal day.
  ///
  /// When [assumePaidUpToDate] is false (`Currently Due`), [lastPaidMonthsAgo]
  /// (>= 1) determines which billing cycle was last settled so overdue duration is
  /// computed cleanly from the missed renewal date.
  static ({
    DateTime? lastPaidAt,
    DateTime subscriptionEndAt,
    MemberPaymentStatus status,
  }) resolveInitialCycle({
    required DateTime joinedAt,
    DateTime? today,
    bool assumePaidUpToDate = true,
    int lastPaidMonthsAgo = 1,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final joinDate = DateTime(joinedAt.year, joinedAt.month, joinedAt.day);

    // Same-day or future join date starts fresh on joinDate.
    if (!joinDate.isBefore(todayDate)) {
      return (
        lastPaidAt: assumePaidUpToDate ? joinDate : null,
        subscriptionEndAt: assumePaidUpToDate
            ? addMonthsAnchored(joinDate, 1, anchorDay: joinDate.day)
            : joinDate,
        status: assumePaidUpToDate
            ? MemberPaymentStatus.paid
            : MemberPaymentStatus.due,
      );
    }

    var monthsElapsed =
        (todayDate.year - joinDate.year) * 12 + (todayDate.month - joinDate.month);
    var cycleStart = addMonthsAnchored(
      joinDate,
      monthsElapsed,
      anchorDay: joinDate.day,
    );
    if (cycleStart.isAfter(todayDate)) {
      monthsElapsed -= 1;
      cycleStart = addMonthsAnchored(
        joinDate,
        monthsElapsed,
        anchorDay: joinDate.day,
      );
    }
    var cycleEnd = addMonthsAnchored(
      joinDate,
      monthsElapsed + 1,
      anchorDay: joinDate.day,
    );

    if (!cycleEnd.isAfter(todayDate)) {
      monthsElapsed += 1;
      cycleStart = cycleEnd;
      cycleEnd = addMonthsAnchored(
        joinDate,
        monthsElapsed + 1,
        anchorDay: joinDate.day,
      );
    }

    if (assumePaidUpToDate) {
      return (
        lastPaidAt: cycleStart,
        subscriptionEndAt: cycleEnd,
        status: MemberPaymentStatus.paid,
      );
    }

    // Joined within the past < 1 month and immediately marked due.
    if (monthsElapsed <= 0) {
      return (
        lastPaidAt: null,
        subscriptionEndAt: joinDate,
        status: MemberPaymentStatus.due,
      );
    }

    final ago = lastPaidMonthsAgo.clamp(1, 36);
    final lastPaidIdx = (monthsElapsed - ago).clamp(0, monthsElapsed - 1);
    final missedDueIdx = lastPaidIdx + 1;
    return (
      lastPaidAt: addMonthsAnchored(
        joinDate,
        lastPaidIdx,
        anchorDay: joinDate.day,
      ),
      subscriptionEndAt: addMonthsAnchored(
        joinDate,
        missedDueIdx,
        anchorDay: joinDate.day,
      ),
      status: MemberPaymentStatus.due,
    );
  }

  /// Formats member status duration cleanly without ever displaying negative days.
  static String formatDaysBadge(GymMember member, DateTime now) {
    final daysLeft = member.daysLeftFrom(now);
    if (member.status == MemberPaymentStatus.due || daysLeft < 0) {
      if (daysLeft == 0) return 'Due today';
      return '${daysLeft.abs()}d overdue';
    }
    return 'Expires in ${daysLeft}d';
  }
}
