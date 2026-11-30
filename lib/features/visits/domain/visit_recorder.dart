import 'package:uuid/uuid.dart';

import '../../../data/models/beneficiary.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/followup.dart';
import '../../../data/models/visit.dart';
import 'clinical_rules.dart';

class RecordOutcome {
  RecordOutcome(this.visit, this.beneficiary, this.followup, this.alert);
  final Visit visit;
  final Beneficiary beneficiary;
  final Followup? followup;
  final Alert? alert;
}

/// Pure domain logic: turns a CONFIRMED draft into persisted records.
/// Must only be called after explicit confirmation by the ASHA.
class VisitRecorder {
  const VisitRecorder({this.rules = ClinicalRules.standard});
  final ClinicalRules rules;
  static const _uuid = Uuid();

  RecordOutcome record({
    required Beneficiary beneficiary,
    required VisitType type,
    required HealthFields fields,
    required String transcript,
    required String language,
    required ConfirmationMethod method,
    required String ashaId,
    required bool demoMode,
    String extractionSource = 'local_rules',
    String transcriptionSource = 'demo',
    List<String> unusualConfirmed = const [],
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final reasons = rules.riskReasons(fields, type);
    final risk = reasons.isEmpty ? RiskStatus.normal : RiskStatus.high;
    final initialSync = SyncStatus.pending;
    final visitId = _uuid.v4();

    Followup? fu;
    Alert? alert;
    if (risk == RiskStatus.high) {
      final fuId = _uuid.v4();
      fu = Followup(
        id: fuId,
        visitId: visitId,
        beneficiaryId: beneficiary.id,
        beneficiaryName: beneficiary.name,
        ward: beneficiary.ward,
        ashaId: ashaId,
        villageId: beneficiary.villageId,
        reason: reasons.join('; '),
        status: FollowupStatus.awaitingReview,
        createdAt: at,
        updatedAt: at,
        // Suggest a follow-up within 2 days; the ANM can reschedule.
        scheduledDate: DateTime(at.year, at.month, at.day).add(const Duration(days: 2)),
        events: [
          FollowupEvent(
              id: _uuid.v4(), at: at, by: ashaId, byRole: 'asha',
              status: FollowupStatus.newCase, note: reasons.join('; ')),
          FollowupEvent(
              id: _uuid.v4(), at: at, by: 'system', byRole: 'system',
              status: FollowupStatus.awaitingReview, note: 'ANM review task created'),
        ],
        syncStatus: initialSync,
        isDemo: demoMode,
      );
      alert = Alert(
        id: _uuid.v4(),
        followupId: fuId,
        visitId: visitId,
        beneficiaryId: beneficiary.id,
        ashaId: ashaId,
        villageId: beneficiary.villageId,
        type: 'high_bp',
        message: '${beneficiary.name} (ward ${beneficiary.ward}): ${reasons.join('; ')}',
        createdAt: at,
        deliveryStatus: DeliveryStatus.pending,
        syncStatus: initialSync,
      );
    }

    final visit = Visit(
      id: visitId,
      beneficiaryId: beneficiary.id,
      beneficiaryName: beneficiary.name,
      husbandName: beneficiary.husbandName,
      ward: beneficiary.ward,
      ashaId: ashaId,
      villageId: beneficiary.villageId,
      visitType: type,
      visitedAt: at,
      fields: fields,
      transcript: transcript,
      language: language,
      confirmed: true,
      confirmedAt: at,
      confirmationMethod: method,
      riskStatus: risk,
      riskReasons: reasons,
      syncStatus: initialSync,
      followupId: fu?.id,
      extractionSource: extractionSource,
      transcriptionSource: transcriptionSource,
      isDemo: demoMode,
      unusualValuesConfirmed: unusualConfirmed,
      updatedAt: at,
    );

    // Next due date: what she said, else a default cadence by category.
    final cadence = switch (beneficiary.category) {
      BeneficiaryCategory.pregnancy => (fields.pregnancyMonth ?? beneficiary.pregnancyMonth ?? 0) >= 8 ? 7 : 30,
      BeneficiaryCategory.newborn => 7,
      BeneficiaryCategory.tb => 7,
    };
    final nextDue = fields.nextVisitDate ??
        DateTime(at.year, at.month, at.day).add(Duration(days: risk == RiskStatus.high ? 2 : cadence));

    final updated = beneficiary.copyWith(
      pregnancyMonth: fields.pregnancyMonth,
      lastBpSystolic: fields.bpSystolic,
      lastBpDiastolic: fields.bpDiastolic,
      lastWeightKg: fields.weightKg,
      lastVisitDate: at,
      nextDueDate: nextDue,
      missedCheckups: 0,
      // A normal reading never silently clears an open high-risk case —
      // only the ANM closing the follow-up does.
      riskStatus: risk == RiskStatus.high ? RiskStatus.high : beneficiary.riskStatus,
      updatedAt: at,
    );
    return RecordOutcome(visit, updated, fu, alert);
  }
}
