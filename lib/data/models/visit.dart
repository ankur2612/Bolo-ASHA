import 'beneficiary.dart' show parseDate;
import 'enums.dart';

/// The extracted health fields of a visit. Missing values stay null;
/// nothing is ever invented.
class HealthFields {
  const HealthFields({
    this.pregnancyMonth,
    this.bpSystolic,
    this.bpDiastolic,
    this.weightKg,
    this.medicines = const [],
    this.nextVisitDate,
    this.notes = '',
  });

  final int? pregnancyMonth;
  final int? bpSystolic;
  final int? bpDiastolic;
  final double? weightKg;
  final List<String> medicines;
  final DateTime? nextVisitDate;
  final String notes;

  bool get hasBp => bpSystolic != null && bpDiastolic != null;

  HealthFields copyWith({
    int? pregnancyMonth,
    int? bpSystolic,
    int? bpDiastolic,
    double? weightKg,
    List<String>? medicines,
    DateTime? nextVisitDate,
    String? notes,
  }) =>
      HealthFields(
        pregnancyMonth: pregnancyMonth ?? this.pregnancyMonth,
        bpSystolic: bpSystolic ?? this.bpSystolic,
        bpDiastolic: bpDiastolic ?? this.bpDiastolic,
        weightKg: weightKg ?? this.weightKg,
        medicines: medicines ?? this.medicines,
        nextVisitDate: nextVisitDate ?? this.nextVisitDate,
        notes: notes ?? this.notes,
      );

  /// Overlay only the non-null values of [other] (used to preserve earlier
  /// partial values and to apply targeted corrections).
  HealthFields merge(HealthFields other) => HealthFields(
        pregnancyMonth: other.pregnancyMonth ?? pregnancyMonth,
        bpSystolic: other.bpSystolic ?? bpSystolic,
        bpDiastolic: other.bpDiastolic ?? bpDiastolic,
        weightKg: other.weightKg ?? weightKg,
        medicines: other.medicines.isNotEmpty
            ? {...medicines, ...other.medicines}.toList()
            : medicines,
        nextVisitDate: other.nextVisitDate ?? nextVisitDate,
        notes: other.notes.isNotEmpty
            ? (notes.isEmpty ? other.notes : '$notes; ${other.notes}')
            : notes,
      );

  Map<String, dynamic> toJson() => {
        'pregnancy_month': pregnancyMonth,
        'bp_systolic': bpSystolic,
        'bp_diastolic': bpDiastolic,
        'weight_kg': weightKg,
        'medicines_given': medicines,
        'next_visit_date': nextVisitDate?.toIso8601String(),
        'notes': notes,
      };

  factory HealthFields.fromJson(Map<String, dynamic> j) => HealthFields(
        pregnancyMonth: (j['pregnancy_month'] as num?)?.toInt(),
        bpSystolic: (j['bp_systolic'] as num?)?.toInt(),
        bpDiastolic: (j['bp_diastolic'] as num?)?.toInt(),
        weightKg: (j['weight_kg'] as num?)?.toDouble(),
        medicines: ((j['medicines_given'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        nextVisitDate: parseDate(j['next_visit_date']),
        notes: j['notes'] as String? ?? '',
      );
}

class Visit {
  const Visit({
    required this.id,
    required this.beneficiaryId,
    required this.beneficiaryName,
    required this.husbandName,
    required this.ward,
    required this.ashaId,
    required this.villageId,
    required this.visitType,
    required this.visitedAt,
    required this.fields,
    required this.transcript,
    required this.language,
    required this.confirmed,
    required this.confirmedAt,
    required this.confirmationMethod,
    required this.riskStatus,
    this.riskReasons = const [],
    required this.syncStatus,
    this.followupId,
    this.extractionSource = 'local_rules',
    this.transcriptionSource = 'demo',
    this.isDemo = false,
    this.synthetic = false,
    this.unusualValuesConfirmed = const [],
    this.syncedAt,
    this.updatedAt,
  });

  /// Client-generated UUID: makes sync idempotent.
  final String id;
  final String beneficiaryId;
  final String beneficiaryName;
  final String husbandName;
  final int ward;
  final String ashaId;
  final String villageId;
  final VisitType visitType;
  final DateTime visitedAt;
  final HealthFields fields;
  final String transcript;
  final String language;
  final bool confirmed;
  final DateTime confirmedAt;
  final ConfirmationMethod confirmationMethod;
  final RiskStatus riskStatus;
  final List<String> riskReasons;
  final SyncStatus syncStatus;
  final String? followupId;
  final String extractionSource;
  final String transcriptionSource;
  final bool isDemo;
  final bool synthetic;

  /// Fields whose out-of-range values the ASHA explicitly re-confirmed.
  final List<String> unusualValuesConfirmed;
  final DateTime? syncedAt;
  final DateTime? updatedAt;

  bool get isHighRisk => riskStatus == RiskStatus.high;

  Visit copyWith({SyncStatus? syncStatus, DateTime? syncedAt, String? followupId}) =>
      Visit(
        id: id,
        beneficiaryId: beneficiaryId,
        beneficiaryName: beneficiaryName,
        husbandName: husbandName,
        ward: ward,
        ashaId: ashaId,
        villageId: villageId,
        visitType: visitType,
        visitedAt: visitedAt,
        fields: fields,
        transcript: transcript,
        language: language,
        confirmed: confirmed,
        confirmedAt: confirmedAt,
        confirmationMethod: confirmationMethod,
        riskStatus: riskStatus,
        riskReasons: riskReasons,
        syncStatus: syncStatus ?? this.syncStatus,
        followupId: followupId ?? this.followupId,
        extractionSource: extractionSource,
        transcriptionSource: transcriptionSource,
        isDemo: isDemo,
        synthetic: synthetic,
        unusualValuesConfirmed: unusualValuesConfirmed,
        syncedAt: syncedAt ?? this.syncedAt,
        updatedAt: DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'beneficiary_id': beneficiaryId,
        'beneficiary_name': beneficiaryName,
        'husband_name': husbandName,
        'ward': ward,
        'asha_id': ashaId,
        'village_id': villageId,
        'visit_type': visitType.name,
        'visited_at': visitedAt.toIso8601String(),
        ...fields.toJson(),
        'transcript': transcript,
        'language': language,
        'confirmed': confirmed,
        'confirmed_at': confirmedAt.toIso8601String(),
        'confirmation_method': confirmationMethod.name,
        'high_risk': isHighRisk,
        'risk_status': riskStatus.name,
        'risk_reasons': riskReasons,
        'sync_status': syncStatus.name,
        'followup_id': followupId,
        'extraction_source': extractionSource,
        'transcription_source': transcriptionSource,
        'is_demo': isDemo,
        'synthetic': synthetic,
        'unusual_values_confirmed': unusualValuesConfirmed,
        'synced_at': syncedAt?.toIso8601String(),
        'updated_at': (updatedAt ?? confirmedAt).toIso8601String(),
      };

  factory Visit.fromJson(Map<String, dynamic> j) => Visit(
        id: j['id'] as String,
        beneficiaryId: j['beneficiary_id'] as String? ?? '',
        beneficiaryName: j['beneficiary_name'] as String? ?? '',
        husbandName: j['husband_name'] as String? ?? '',
        ward: (j['ward'] as num?)?.toInt() ?? 0,
        ashaId: j['asha_id'] as String? ?? '',
        villageId: j['village_id'] as String? ?? '',
        visitType: VisitType.fromName(j['visit_type'] as String?),
        visitedAt: parseDate(j['visited_at']) ?? DateTime.now(),
        fields: HealthFields.fromJson(j),
        transcript: j['transcript'] as String? ?? '',
        language: j['language'] as String? ?? 'hi',
        confirmed: j['confirmed'] as bool? ?? false,
        confirmedAt: parseDate(j['confirmed_at']) ?? DateTime.now(),
        confirmationMethod: (j['confirmation_method'] == 'voice')
            ? ConfirmationMethod.voice
            : ConfirmationMethod.tap,
        riskStatus: RiskStatus.fromName(j['risk_status'] as String?),
        riskReasons: ((j['risk_reasons'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        syncStatus: SyncStatus.fromName(j['sync_status'] as String?),
        followupId: j['followup_id'] as String?,
        extractionSource: j['extraction_source'] as String? ?? 'local_rules',
        transcriptionSource: j['transcription_source'] as String? ?? 'demo',
        isDemo: j['is_demo'] as bool? ?? false,
        synthetic: j['synthetic'] as bool? ?? false,
        unusualValuesConfirmed: ((j['unusual_values_confirmed'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        syncedAt: parseDate(j['synced_at']),
        updatedAt: parseDate(j['updated_at']),
      );
}
