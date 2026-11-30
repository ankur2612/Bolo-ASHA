import 'package:intl/intl.dart';

import '../../data/models/enums.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/visit.dart';

/// Activity codes are stable identifiers intended for future mapping to
/// official ASHA incentive-eligibility rules. No payment is calculated.
class ActivityCodes {
  static const householdVisit = 'household_visit';
  static const ancFollowup = 'anc_followup';
  static const newbornVisit = 'newborn_visit';
  static const vaccination = 'vaccination_activity';
  static const tbFollowup = 'tb_followup';
  static const highRiskIdentified = 'high_risk_identified';
  static const pendingSync = 'pending_sync';
  static const all = [
    householdVisit, ancFollowup, newbornVisit, vaccination, tbFollowup, highRiskIdentified,
  ];
}

class ActivitySummary {
  ActivitySummary(this.month, this.counts, this.visitIds, this.pending, this.byDay);
  final String month;
  final Map<String, int> counts;
  final List<String> visitIds;
  final int pending;

  /// day-of-month -> visits
  final Map<int, int> byDay;

  int get total => counts[ActivityCodes.householdVisit] ?? 0;

  static String monthKey(DateTime d) => DateFormat('yyyy-MM').format(d);

  static ActivitySummary build(List<Visit> visits, String ashaId, DateTime month) {
    final key = monthKey(month);
    final mine = visits.where((v) => v.ashaId == ashaId && monthKey(v.visitedAt) == key).toList();
    final c = <String, int>{for (final k in ActivityCodes.all) k: 0};
    final byDay = <int, int>{};
    for (final v in mine) {
      c[ActivityCodes.householdVisit] = c[ActivityCodes.householdVisit]! + 1;
      byDay[v.visitedAt.day] = (byDay[v.visitedAt.day] ?? 0) + 1;
      final code = switch (v.visitType) {
        VisitType.pregnancy => ActivityCodes.ancFollowup,
        VisitType.newborn => ActivityCodes.newbornVisit,
        VisitType.tb => ActivityCodes.tbFollowup,
        VisitType.vaccination => ActivityCodes.vaccination,
        VisitType.general => null,
      };
      if (code != null) c[code] = c[code]! + 1;
      if (v.visitType != VisitType.vaccination &&
          v.fields.medicines.any((m) => m.startsWith('Vaccines') || m == 'Td injection')) {
        c[ActivityCodes.vaccination] = c[ActivityCodes.vaccination]! + 1;
      }
      if (v.isHighRisk) c[ActivityCodes.highRiskIdentified] = c[ActivityCodes.highRiskIdentified]! + 1;
    }
    final pending = mine.where((v) => v.syncStatus == SyncStatus.pending || v.syncStatus == SyncStatus.failed).length;
    return ActivitySummary(key, c, mine.map((v) => v.id).toList(), pending, byDay);
  }

  ActivityReport toReport(String ashaId) => ActivityReport(
        id: '${ashaId}_$month',
        ashaId: ashaId,
        month: month,
        generatedAt: DateTime.now(),
        counts: {...counts, ActivityCodes.pendingSync: pending},
        visitIds: visitIds,
        pendingSync: pending,
      );
}
