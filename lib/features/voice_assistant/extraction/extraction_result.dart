import '../../../data/models/enums.dart';
import '../../../data/models/visit.dart';

enum VoiceIntent { visitData, yes, no, cancel, planQuery, languageSwitch, skip, unknown }

class ExtractionResult {
  const ExtractionResult({
    required this.fields,
    required this.intent,
    required this.language,
    required this.canonicalText,
    this.visitTypeHint,
    this.ward,
    this.husbandName,
    this.noisy = false,
    this.bareNumbers = const [],
    this.partialBpSystolicOnly = false,
    this.mentioned = const {},
    this.source = 'local_rules',
  });

  final HealthFields fields;
  final VoiceIntent intent;

  /// Detected language code (hi / mr / kn).
  final String language;

  /// Normalised transcript with canonical keyword tokens (names untouched).
  final String canonicalText;
  final VisitType? visitTypeHint;
  final int? ward;
  final String? husbandName;

  /// Transcript showed signs of a poor recording (gaps / low confidence).
  final bool noisy;

  /// Numbers not attached to any keyword ("52" as an answer to a question).
  final List<num> bareNumbers;
  final bool partialBpSystolicOnly;

  /// Field keys explicitly present in this utterance.
  final Set<String> mentioned;
  final String source;

  bool get hasAnyField => mentioned.isNotEmpty;
}
