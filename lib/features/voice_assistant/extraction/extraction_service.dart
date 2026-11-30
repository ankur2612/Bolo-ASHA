import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_config.dart';
import '../../../data/firebase/firebase_bootstrap.dart';
import '../../../data/models/beneficiary.dart' show parseDate;
import '../../../data/models/enums.dart';
import '../../../data/models/visit.dart';
import 'extraction_result.dart';
import 'rule_based_extractor.dart';

/// Turns a transcript into structured fields.
///
/// 1. Local rule-based extraction ALWAYS runs (offline, deterministic).
/// 2. If enabled + online + backend configured, the secure `extractVisit`
///    Cloud Function (LLM, key held server-side) is asked as well.
/// 3. LLM values are accepted only if they pass type checks AND every number
///    actually occurs in the transcript — the model cannot invent readings.
class ExtractionService {
  ExtractionService({this.local = const RuleBasedExtractor()});
  final RuleBasedExtractor local;

  Future<ExtractionResult> extract(
    String transcript, {
    required String language,
    required bool useCloud,
    required bool online,
    VisitType? contextType,
    double? confidence,
  }) async {
    final base = local.extract(transcript,
        fallbackLanguage: language, contextType: contextType, confidence: confidence);
    if (!useCloud || !online || !FirebaseBootstrap.isReady) return base;
    // Short commands don't need the LLM.
    if (base.intent != VoiceIntent.visitData && base.intent != VoiceIntent.unknown) return base;
    try {
      final fn = FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion).httpsCallable(
          'extractVisit',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 12)));
      final res = await fn.call<Map<String, dynamic>>({'transcript': transcript, 'language': language});
      final j = Map<String, dynamic>.from(res.data);
      return mergeCloud(base, j);
    } catch (e) {
      debugPrint('cloud extraction unavailable, using local rules: $e');
      return base;
    }
  }

  /// Exposed for tests.
  static ExtractionResult mergeCloud(ExtractionResult base, Map<String, dynamic> j) {
    final spokenNumbers = RegExp(r'\d+(?:\.\d+)?')
        .allMatches(base.canonicalText)
        .map((m) => num.parse(m[0]!))
        .toSet();
    bool present(num? n) => n != null && spokenNumbers.contains(n);
    int? asInt(dynamic v) => v is num && v == v.roundToDouble() ? v.toInt() : null;
    double? asDouble(dynamic v) => v is num ? v.toDouble() : null;

    final month = asInt(j['pregnancy_month']);
    final sys = asInt(j['bp_systolic']);
    final dia = asInt(j['bp_diastolic']);
    final wt = asDouble(j['weight_kg']);
    final meds = (j['medicines_given'] is List)
        ? (j['medicines_given'] as List).whereType<String>().where((s) => s.length < 60).toList()
        : <String>[];
    final next = parseDate(j['next_visit_date']);
    final notes = j['notes'] is String ? (j['notes'] as String) : '';

    final f = base.fields;
    final merged = HealthFields(
      pregnancyMonth: f.pregnancyMonth ?? (present(month) ? month : null),
      bpSystolic: f.bpSystolic ?? (present(sys) ? sys : null),
      bpDiastolic: f.bpDiastolic ?? (present(dia) ? dia : null),
      weightKg: f.weightKg ?? (present(wt) ? wt : null),
      medicines: f.medicines.isNotEmpty ? f.medicines : meds,
      nextVisitDate: f.nextVisitDate ?? (next != null && next.isAfter(DateTime.now()) ? next : null),
      notes: f.notes.isNotEmpty ? f.notes : (notes.length < 300 ? notes : ''),
    );
    final mentioned = {...base.mentioned};
    if (merged.pregnancyMonth != null) mentioned.add('pregnancy_month');
    if (merged.bpSystolic != null) mentioned.add('bp');
    if (merged.weightKg != null) mentioned.add('weight');
    if (merged.medicines.isNotEmpty) mentioned.add('medicines');
    if (merged.nextVisitDate != null) mentioned.add('next_visit');
    if (merged.notes.isNotEmpty) mentioned.add('notes');

    final ward = base.ward ?? (present(asInt(j['ward'])) ? asInt(j['ward']) : null);
    VisitType? type = base.visitTypeHint;
    if (type == null && j['visit_type'] is String) {
      final t = VisitType.fromName(j['visit_type'] as String);
      if (t != VisitType.general) type = t;
    }
    return ExtractionResult(
      fields: merged,
      intent: mentioned.isNotEmpty && base.intent == VoiceIntent.unknown ? VoiceIntent.visitData : base.intent,
      language: base.language,
      canonicalText: base.canonicalText,
      visitTypeHint: type,
      ward: ward,
      husbandName: base.husbandName ?? (j['husband_name'] is String ? j['husband_name'] as String : null),
      noisy: base.noisy,
      bareNumbers: base.bareNumbers,
      partialBpSystolicOnly: merged.bpSystolic != null && merged.bpDiastolic == null,
      mentioned: mentioned,
      source: 'cloud_llm+local_rules',
    );
  }
}
