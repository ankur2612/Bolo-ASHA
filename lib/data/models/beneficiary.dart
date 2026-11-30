import 'enums.dart';

DateTime? _date(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  // Firestore Timestamp (duck-typed to avoid importing Firestore here).
  try {
    return (v as dynamic).toDate() as DateTime;
  } catch (_) {
    return null;
  }
}

DateTime? parseDate(dynamic v) => _date(v);

class Beneficiary {
  const Beneficiary({
    required this.id,
    required this.name,
    required this.nameLocal,
    required this.husbandName,
    required this.husbandNameLocal,
    required this.ward,
    required this.villageId,
    required this.ashaId,
    required this.category,
    this.pregnancyMonth,
    this.birthDate,
    this.lastBpSystolic,
    this.lastBpDiastolic,
    this.lastWeightKg,
    this.history = '',
    this.nextDueDate,
    this.nextVaccinationDate,
    this.vaccineDue,
    this.missedCheckups = 0,
    this.riskStatus = RiskStatus.normal,
    this.lastVisitDate,
    this.tbTreatmentDay,
    this.synthetic = true,
    this.updatedAt,
  });

  final String id;

  /// Latin-script name (used for romanized speech and the ANM table).
  final String name;

  /// Devanagari name (Hindi/Marathi read-back; transliterated for Kannada).
  final String nameLocal;

  /// Husband's name, or parent's name for newborns.
  final String husbandName;
  final String husbandNameLocal;
  final int ward;
  final String villageId;
  final String ashaId;
  final BeneficiaryCategory category;
  final int? pregnancyMonth;
  final DateTime? birthDate;
  final int? lastBpSystolic;
  final int? lastBpDiastolic;
  final double? lastWeightKg;
  final String history;
  final DateTime? nextDueDate;
  final DateTime? nextVaccinationDate;
  final String? vaccineDue;
  final int missedCheckups;
  final RiskStatus riskStatus;
  final DateTime? lastVisitDate;
  final int? tbTreatmentDay;

  /// All seed records are synthetic demonstration data.
  final bool synthetic;
  final DateTime? updatedAt;

  bool get isHighRisk => riskStatus == RiskStatus.high;

  Beneficiary copyWith({
    int? pregnancyMonth,
    int? lastBpSystolic,
    int? lastBpDiastolic,
    double? lastWeightKg,
    DateTime? nextDueDate,
    bool clearNextDueDate = false,
    int? missedCheckups,
    RiskStatus? riskStatus,
    DateTime? lastVisitDate,
    DateTime? updatedAt,
  }) =>
      Beneficiary(
        id: id,
        name: name,
        nameLocal: nameLocal,
        husbandName: husbandName,
        husbandNameLocal: husbandNameLocal,
        ward: ward,
        villageId: villageId,
        ashaId: ashaId,
        category: category,
        pregnancyMonth: pregnancyMonth ?? this.pregnancyMonth,
        birthDate: birthDate,
        lastBpSystolic: lastBpSystolic ?? this.lastBpSystolic,
        lastBpDiastolic: lastBpDiastolic ?? this.lastBpDiastolic,
        lastWeightKg: lastWeightKg ?? this.lastWeightKg,
        history: history,
        nextDueDate: clearNextDueDate ? null : (nextDueDate ?? this.nextDueDate),
        nextVaccinationDate: nextVaccinationDate,
        vaccineDue: vaccineDue,
        missedCheckups: missedCheckups ?? this.missedCheckups,
        riskStatus: riskStatus ?? this.riskStatus,
        lastVisitDate: lastVisitDate ?? this.lastVisitDate,
        tbTreatmentDay: tbTreatmentDay,
        synthetic: synthetic,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'name_local': nameLocal,
        'husband_name': husbandName,
        'husband_name_local': husbandNameLocal,
        'ward': ward,
        'village_id': villageId,
        'asha_id': ashaId,
        'category': category.name,
        'pregnancy_month': pregnancyMonth,
        'birth_date': birthDate?.toIso8601String(),
        'last_bp_systolic': lastBpSystolic,
        'last_bp_diastolic': lastBpDiastolic,
        'last_weight_kg': lastWeightKg,
        'history': history,
        'next_due_date': nextDueDate?.toIso8601String(),
        'next_vaccination_date': nextVaccinationDate?.toIso8601String(),
        'vaccine_due': vaccineDue,
        'missed_checkups': missedCheckups,
        'risk_status': riskStatus.name,
        'last_visit_date': lastVisitDate?.toIso8601String(),
        'tb_treatment_day': tbTreatmentDay,
        'synthetic': synthetic,
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory Beneficiary.fromJson(Map<String, dynamic> j) => Beneficiary(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        nameLocal: j['name_local'] as String? ?? '',
        husbandName: j['husband_name'] as String? ?? '',
        husbandNameLocal: j['husband_name_local'] as String? ?? '',
        ward: (j['ward'] as num?)?.toInt() ?? 0,
        villageId: j['village_id'] as String? ?? '',
        ashaId: j['asha_id'] as String? ?? '',
        category: BeneficiaryCategory.fromName(j['category'] as String?),
        pregnancyMonth: (j['pregnancy_month'] as num?)?.toInt(),
        birthDate: _date(j['birth_date']),
        lastBpSystolic: (j['last_bp_systolic'] as num?)?.toInt(),
        lastBpDiastolic: (j['last_bp_diastolic'] as num?)?.toInt(),
        lastWeightKg: (j['last_weight_kg'] as num?)?.toDouble(),
        history: j['history'] as String? ?? '',
        nextDueDate: _date(j['next_due_date']),
        nextVaccinationDate: _date(j['next_vaccination_date']),
        vaccineDue: j['vaccine_due'] as String?,
        missedCheckups: (j['missed_checkups'] as num?)?.toInt() ?? 0,
        riskStatus: RiskStatus.fromName(j['risk_status'] as String?),
        lastVisitDate: _date(j['last_visit_date']),
        tbTreatmentDay: (j['tb_treatment_day'] as num?)?.toInt(),
        synthetic: j['synthetic'] as bool? ?? true,
        updatedAt: _date(j['updated_at']),
      );
}
