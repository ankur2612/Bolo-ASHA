import '../../../data/models/enums.dart';
import '../../../data/models/visit.dart';

/// Configurable plausibility + escalation rules.
///
/// IMPORTANT: these thresholds are placeholders for a hackathon prototype.
/// Clinical escalation rules must be reviewed and signed off by qualified
/// healthcare professionals before any real deployment. The app only FLAGS
/// for ANM review — it never diagnoses or prescribes.
class ClinicalRules {
  const ClinicalRules({
    this.systolicMin = 70,
    this.systolicMax = 220,
    this.diastolicMin = 40,
    this.diastolicMax = 150,
    this.weightMinKg = 30,
    this.weightMaxKg = 120,
    this.newbornWeightMinKg = 0.8,
    this.newbornWeightMaxKg = 8,
    this.pregnancyMonthMax = 9,
    this.highBpSystolic = 140,
    this.highBpDiastolic = 90,
  });

  final int systolicMin;
  final int systolicMax;
  final int diastolicMin;
  final int diastolicMax;
  final double weightMinKg;
  final double weightMaxKg;
  final double newbornWeightMinKg;
  final double newbornWeightMaxKg;
  final int pregnancyMonthMax;

  /// High-risk if systolic >= highBpSystolic OR diastolic >= highBpDiastolic
  /// (standard "140/90 or higher" definition: either number qualifies).
  final int highBpSystolic;
  final int highBpDiastolic;

  static const standard = ClinicalRules();

  /// Values that are physiologically implausible / likely mis-heard.
  /// Returns field keys: 'bp', 'weight', 'pregnancy_month'.
  List<String> suspiciousFields(HealthFields f, VisitType type) {
    final out = <String>[];
    final s = f.bpSystolic, d = f.bpDiastolic;
    if ((s != null && (s < systolicMin || s > systolicMax)) ||
        (d != null && (d < diastolicMin || d > diastolicMax)) ||
        (s != null && d != null && d >= s)) {
      out.add('bp');
    }
    final w = f.weightKg;
    if (w != null) {
      final newborn = type == VisitType.newborn;
      final lo = newborn ? newbornWeightMinKg : weightMinKg;
      final hi = newborn ? newbornWeightMaxKg : weightMaxKg;
      if (w < lo || w > hi) out.add('weight');
    }
    final m = f.pregnancyMonth;
    if (m != null && (m < 1 || m > pregnancyMonthMax)) out.add('pregnancy_month');
    return out;
  }

  /// Returns human-readable (English, for records) risk reasons.
  List<String> riskReasons(HealthFields f, VisitType type) {
    final reasons = <String>[];
    final s = f.bpSystolic, d = f.bpDiastolic;
    if ((s != null && s >= highBpSystolic) || (d != null && d >= highBpDiastolic)) {
      reasons.add(
          'BP ${s ?? '?'}/${d ?? '?'} (≥$highBpSystolic/$highBpDiastolic)'
          '${f.pregnancyMonth != null ? ' — pregnancy month ${f.pregnancyMonth}' : ''}');
    }
    return reasons;
  }

  RiskStatus riskStatus(HealthFields f, VisitType type) =>
      riskReasons(f, type).isEmpty ? RiskStatus.normal : RiskStatus.high;

  /// Fields the assistant should ask for (one at a time) when missing.
  List<String> requiredFields(VisitType type) => switch (type) {
        VisitType.pregnancy => const ['pregnancy_month', 'bp', 'weight'],
        VisitType.newborn => const ['weight'],
        VisitType.tb => const ['medicines'],
        VisitType.vaccination => const [],
        VisitType.general => const [],
      };

  bool isMissing(String field, HealthFields f) => switch (field) {
        'pregnancy_month' => f.pregnancyMonth == null,
        'bp' => !f.hasBp,
        'weight' => f.weightKg == null,
        'medicines' => f.medicines.isEmpty,
        'next_visit' => f.nextVisitDate == null,
        _ => false,
      };
}
