import '../../data/models/beneficiary.dart';
import '../../data/models/enums.dart';
import '../../data/models/followup.dart';
import '../../data/models/visit.dart';

enum PlanReason { highRisk, followupOverdue, missedAnc, lateMonths, newborn, vaccination, tb, routine }

class PlanItem {
  PlanItem(this.beneficiary, this.priority, this.reasons, this.done, this.followup);
  final Beneficiary beneficiary;

  /// 1 = most urgent.
  final int priority;
  final List<PlanReason> reasons;
  final bool done;
  final Followup? followup;

  bool get isHighPriority => priority == 1;
}

class DailyPlan {
  DailyPlan(this.items, this.upcoming);
  final List<PlanItem> items;

  /// Due in the next 3 days (reminders), not part of today's count.
  final List<PlanItem> upcoming;

  int get planned => items.length;
  int get completed => items.where((i) => i.done).length;
  int get remaining => planned - completed;
  int get highPriority => items.where((i) => i.isHighPriority && !i.done).length;
  List<PlanItem> get pending => items.where((i) => !i.done).toList();
}

class DailyPlanner {
  const DailyPlanner();

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DailyPlan build({
    required List<Beneficiary> beneficiaries,
    required List<Followup> followups,
    required List<Visit> visits,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final endOfToday = DateTime(t.year, t.month, t.day, 23, 59, 59);
    final startOfToday = DateTime(t.year, t.month, t.day);
    final visitedToday = visits.where((v) => sameDay(v.visitedAt, t)).map((v) => v.beneficiaryId).toSet();

    final items = <PlanItem>[];
    final upcoming = <PlanItem>[];
    for (final b in beneficiaries) {
      final open = followups.where((f) => f.beneficiaryId == b.id && f.isOpen).toList()
        ..sort((a, c) => a.status.index.compareTo(c.status.index));
      final fu = open.isEmpty ? null : open.first;
      final reasons = <PlanReason>[];
      if (fu != null || b.isHighRisk) reasons.add(PlanReason.highRisk);
      if (fu != null && fu.isOverdue) reasons.add(PlanReason.followupOverdue);
      final due = b.nextDueDate;
      final overdue = due != null && due.isBefore(startOfToday);
      if (b.category == BeneficiaryCategory.pregnancy && (b.missedCheckups > 0 || overdue)) {
        reasons.add(PlanReason.missedAnc);
      }
      if (b.category == BeneficiaryCategory.pregnancy && (b.pregnancyMonth ?? 0) >= 8) {
        reasons.add(PlanReason.lateMonths);
      }
      if (b.category == BeneficiaryCategory.newborn) reasons.add(PlanReason.newborn);
      final vaccDue = b.nextVaccinationDate != null && !b.nextVaccinationDate!.isAfter(endOfToday);
      if (vaccDue) reasons.add(PlanReason.vaccination);
      if (b.category == BeneficiaryCategory.tb) reasons.add(PlanReason.tb);
      if (reasons.isEmpty) reasons.add(PlanReason.routine);

      final priority = reasons.map(_rank).reduce((a, c) => a < c ? a : c);
      final done = visitedToday.contains(b.id);
      final isDue = (due != null && !due.isAfter(endOfToday)) || vaccDue || fu != null || done;
      final item = PlanItem(b, priority, reasons, done, fu);
      if (isDue) {
        items.add(item);
      } else if ((due != null && due.isBefore(endOfToday.add(const Duration(days: 3)))) ||
          (b.nextVaccinationDate != null &&
              b.nextVaccinationDate!.isBefore(endOfToday.add(const Duration(days: 3))))) {
        upcoming.add(item);
      }
    }
    int cmp(PlanItem a, PlanItem c) {
      if (a.done != c.done) return a.done ? 1 : -1;
      if (a.priority != c.priority) return a.priority.compareTo(c.priority);
      // Not-yet-reviewed cases before acknowledged ones.
      final sa = a.followup?.status.index ?? 9, sc = c.followup?.status.index ?? 9;
      if (sa != sc) return sa.compareTo(sc);
      if (a.beneficiary.missedCheckups != c.beneficiary.missedCheckups) {
        return c.beneficiary.missedCheckups.compareTo(a.beneficiary.missedCheckups);
      }
      return (c.beneficiary.pregnancyMonth ?? 0).compareTo(a.beneficiary.pregnancyMonth ?? 0);
    }

    items.sort(cmp);
    upcoming.sort((a, c) => (a.beneficiary.nextDueDate ?? t).compareTo(c.beneficiary.nextDueDate ?? t));
    return DailyPlan(items, upcoming);
  }

  static int _rank(PlanReason r) => switch (r) {
        PlanReason.highRisk || PlanReason.followupOverdue => 1,
        PlanReason.missedAnc => 2,
        PlanReason.lateMonths => 3,
        PlanReason.newborn => 4,
        PlanReason.vaccination => 5,
        PlanReason.tb => 6,
        PlanReason.routine => 7,
      };
}
