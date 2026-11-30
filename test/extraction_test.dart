import 'package:bolo_asha/data/mock_data/seed_data.dart';
import 'package:bolo_asha/data/models/enums.dart';
import 'package:bolo_asha/features/voice_assistant/extraction/beneficiary_matcher.dart';
import 'package:bolo_asha/features/voice_assistant/extraction/extraction_result.dart';
import 'package:bolo_asha/features/voice_assistant/extraction/rule_based_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ex = RuleBasedExtractor();
  final now = DateTime(2026, 11, 30, 10);
  final seed = SeedData.build(now);
  const matcher = BeneficiaryMatcher();

  test('full romanised Hindi visit', () {
    final r = ex.extract(
        'Sunita Devi, ward 4, chhe mahine ki garbhvati, BP 130 by 90, vajan 52 kilo, '
        'iron goli de di, agla checkup 12 tareekh.',
        now: now);
    expect(r.ward, 4);
    expect(r.fields.pregnancyMonth, 6);
    expect(r.fields.bpSystolic, 130);
    expect(r.fields.bpDiastolic, 90);
    expect(r.fields.weightKg, 52);
    expect(r.fields.medicines, ['iron tablets']);
    expect(r.fields.nextVisitDate, DateTime(2026, 12, 12));
    expect(r.visitTypeHint, VisitType.pregnancy);
    expect(r.intent, VoiceIntent.visitData);
    final m = matcher.match('Sunita Devi', seed.beneficiaries,
        ward: r.ward, typeHint: r.visitTypeHint);
    expect(m.match?.id, 'BEN001');
  });

  test('noisy recording keeps segments apart and parses spoken numbers', () {
    final r = ex.extract('Sunita Devi ward... chhe mahine... BP one thirty... vajan fifty two...',
        now: now);
    expect(r.noisy, isTrue);
    expect(r.ward, isNull, reason: '"ward... chhe" must not become ward 6');
    expect(r.fields.pregnancyMonth, 6);
    expect(r.fields.bpSystolic, 130);
    expect(r.fields.bpDiastolic, isNull);
    expect(r.partialBpSystolicOnly, isTrue);
    expect(r.fields.weightKg, 52);
  });

  test('high risk Rekha', () {
    final r = ex.extract('Rekha Devi, nau mahine ki garbhvati, BP 150 by 100.', now: now);
    expect(r.fields.pregnancyMonth, 9);
    expect(r.fields.bpSystolic, 150);
    expect(r.fields.bpDiastolic, 100);
    expect(r.fields.weightKg, isNull, reason: 'never invent missing values');
  });

  test('correction utterance updates only BP', () {
    final r = ex.extract('Nahi, BP 120 by 80', now: now);
    expect(r.intent, VoiceIntent.no);
    expect(r.mentioned, {'bp'});
    expect(r.fields.bpSystolic, 120);
    expect(r.fields.bpDiastolic, 80);
  });

  test('intents', () {
    expect(ex.extract('haan sahi hai').intent, VoiceIntent.yes);
    expect(ex.extract('nahi').intent, VoiceIntent.no);
    expect(ex.extract('ruko').intent, VoiceIntent.cancel);
    expect(ex.extract('cancel').intent, VoiceIntent.cancel);
    expect(ex.extract('Namaste, aaj mujhe kiske ghar jaana hai?').intent, VoiceIntent.planQuery);
    expect(ex.extract('bhasha badlo').intent, VoiceIntent.languageSwitch);
    expect(ex.extract('pata nahi').intent, VoiceIntent.skip);
  });

  test('Devanagari Hindi', () {
    final r = ex.extract('रेखा देवी, नौ महीने की गर्भवती, बीपी 150/100, वजन ४८ किलो', now: now);
    expect(r.fields.pregnancyMonth, 9);
    expect(r.fields.bpSystolic, 150);
    expect(r.fields.bpDiastolic, 100);
    expect(r.fields.weightKg, 48);
    expect(r.language, 'hi');
    final m = matcher.match('रेखा देवी', seed.beneficiaries);
    expect(m.match?.id, 'BEN002');
  });

  test('Marathi', () {
    final r = ex.extract('रेखा देवी सहा महिन्याची गरोदर आहे, वजन 50 किलो, बीपी 120 बाय 80', now: now);
    expect(r.language, 'mr');
    expect(r.fields.pregnancyMonth, 6);
    expect(r.fields.weightKg, 50);
    expect(r.fields.bpSystolic, 120);
  });

  test('Kannada script', () {
    final r = ex.extract('ರೇಖಾ ದೇವಿ ಆರು ತಿಂಗಳು ಗರ್ಭಿಣಿ ತೂಕ 52 ಕಿಲೋ ಬಿಪಿ 120 ಬೈ 80', now: now);
    expect(r.language, 'kn');
    expect(r.fields.pregnancyMonth, 6);
    expect(r.fields.weightKg, 52);
    expect(r.fields.bpSystolic, 120);
    expect(r.fields.bpDiastolic, 80);
    final m = matcher.match('ರೇಖಾ ದೇವಿ', seed.beneficiaries);
    expect(m.match?.id, 'BEN002');
  });

  test('ambiguous Sunita Devi without context', () {
    final m = matcher.match('Sunita Devi vajan 50 kilo', seed.beneficiaries);
    expect(m.ambiguous, isTrue);
    expect(m.candidates.map((b) => b.ward).toSet(), {4, 7});
    final pick = matcher.choose('ward 7 wali', m.candidates, ward: 7);
    expect(pick?.id, 'BEN016');
    final byHusband = matcher.choose('Mohan Lal', m.candidates);
    expect(byHusband?.id, 'BEN016');
  });

  test('negated medicine is not recorded', () {
    final r = ex.extract('iron goli nahi di, calcium di', now: now);
    expect(r.fields.medicines, ['calcium tablets']);
  });

  test('Hindi number words and half', () {
    expect(ex.extract('vajan saadhe bavan kilo').fields.weightKg, 52.5);
    expect(ex.extract('bp ek sau tees by nabbe').fields.bpSystolic, 130);
    expect(ex.extract('bp ek sau tees by nabbe').fields.bpDiastolic, 90);
    expect(ex.extract('vajan 52 point 5').fields.weightKg, 52.5);
  });

  test('misheard phonetic name', () {
    final m = matcher.match('Suneeta devi chhe mahine', seed.beneficiaries,
        typeHint: VisitType.pregnancy);
    expect(m.match?.id, 'BEN001');
  });
}
