import 'package:bolo_asha/core/services/tts_service.dart';
import 'package:bolo_asha/data/local_storage/local_store.dart';
import 'package:bolo_asha/data/models/enums.dart';
import 'package:bolo_asha/data/repositories/app_controller.dart';
import 'package:bolo_asha/features/voice_assistant/demo_scenarios.dart';
import 'package:bolo_asha/features/voice_assistant/speech/speech_service.dart';
import 'package:bolo_asha/features/voice_assistant/voice_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class SilentTts extends TtsService {
  final spoken = <String>[];
  @override
  Future<void> speak(String text, AppLanguage lang) async => spoken.add(text);
  @override
  Future<void> stop() async {}
}

Future<(ProviderContainer, SilentTts)> boot() async {
  final store = MemoryStore();
  final tts = SilentTts();
  final c = ProviderContainer(overrides: [
    storeProvider.overrideWithValue(store),
    ttsProvider.overrideWithValue(tts),
  ]);
  await c.read(appControllerProvider.notifier).init(watchConnectivity: false);
  await c.read(appControllerProvider.notifier).setEngine(SpeechEngine.demo);
  return (c, tts);
}

/// Simulates pressing the mic, "speaking" the next scripted line, stopping.
Future<void> say(ProviderContainer c) async {
  final v = c.read(voiceControllerProvider.notifier);
  await v.startListening();
  await v.stopListening();
}

DemoScenario scenario(String id) => demoScenarios.firstWhere((s) => s.id == id);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());

  test('Scenario 1: normal visit → confirm → saved, not high risk', () async {
    final (c, _) = await boot();
    final before = c.read(appControllerProvider).visits.length;
    c.read(voiceControllerProvider.notifier).startSession(scenario: scenario('normal'));
    await say(c);
    var s = c.read(voiceControllerProvider);
    expect(s.ask, AskKind.confirm, reason: s.prompt);
    expect(s.beneficiary?.id, 'BEN001');
    expect(s.fields.bpSystolic, 120);
    expect(s.fields.weightKg, 52);
    expect(c.read(appControllerProvider).visits.length, before, reason: 'nothing saved before confirmation');
    await say(c); // "Haan, sahi hai."
    s = c.read(voiceControllerProvider);
    expect(s.phase, VoicePhase.saved);
    expect(s.savedVisit!.isHighRisk, isFalse);
    expect(s.savedVisit!.confirmationMethod, ConfirmationMethod.voice);
    final app = c.read(appControllerProvider);
    expect(app.visits.length, before + 1);
    // demo mode: record stays on device, labelled demoLocal (never "synced")
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final saved = c.read(appControllerProvider).visits.firstWhere((v) => v.id == s.savedVisit!.id);
    expect(saved.syncStatus, SyncStatus.demoLocal);
  });

  test('Scenario 2: noisy → keeps partial values → asks diastolic → correction → confirm', () async {
    final (c, tts) = await boot();
    c.read(voiceControllerProvider.notifier).startSession(scenario: scenario('noisy'));
    await say(c);
    var s = c.read(voiceControllerProvider);
    expect(s.noisy, isTrue);
    expect(s.beneficiary?.id, 'BEN001');
    expect(s.ask, AskKind.field);
    expect(s.askField, 'bp_dia');
    expect(tts.spoken.last, contains('आवाज़'));
    await say(c); // "80"
    s = c.read(voiceControllerProvider);
    expect(s.fields.bpDiastolic, 80);
    expect(s.ask, AskKind.confirm);
    await say(c); // "Nahi, vajan 54 kilo."
    s = c.read(voiceControllerProvider);
    expect(s.fields.weightKg, 54);
    expect(s.fields.bpSystolic, 130, reason: 'correction changes only weight');
    expect(s.highlight, {'weight'});
    expect(tts.spoken.last, startsWith('वजन 54 किलो'), reason: 'reads back only the corrected field');
    await say(c); // "Haan"
    expect(c.read(voiceControllerProvider).phase, VoicePhase.saved);
  });

  test('Scenario 3: high risk → follow-up + alert created', () async {
    final (c, tts) = await boot();
    c.read(voiceControllerProvider.notifier).startSession(scenario: scenario('high_risk'));
    await say(c);
    var s = c.read(voiceControllerProvider);
    expect(s.beneficiary?.id, 'BEN002');
    expect(s.askField, 'weight');
    expect(tts.spoken.last, 'वजन नहीं बताया। कितना था?');
    await say(c); // "48 kilo"
    await say(c); // "Haan"
    s = c.read(voiceControllerProvider);
    expect(s.phase, VoicePhase.saved);
    expect(s.savedVisit!.isHighRisk, isTrue);
    expect(s.savedFollowup, isNotNull);
    expect(s.savedFollowup!.status, FollowupStatus.awaitingReview);
    final app = c.read(appControllerProvider);
    expect(app.alerts.where((a) => a.followupId == s.savedFollowup!.id), hasLength(1));
    expect(tts.spoken.last, contains('ANM'));
    expect(tts.spoken.last, isNot(contains('भेज दिया')), reason: 'never claims ANM was contacted');
  });

  test('Scenario 4: ambiguous name → ward answer → TB', () async {
    final (c, tts) = await boot();
    c.read(voiceControllerProvider.notifier).startSession(scenario: scenario('ambiguous'));
    await say(c);
    var s = c.read(voiceControllerProvider);
    expect(s.ask, AskKind.disambiguation);
    expect(tts.spoken.last, 'वार्ड 4 की सुनीता देवी या वार्ड 7 की सुनीता देवी?');
    await say(c); // "Ward 7 wali."
    s = c.read(voiceControllerProvider);
    expect(s.beneficiary?.id, 'BEN016');
    expect(s.type, VisitType.tb);
    expect(s.askField, 'medicines');
    await say(c); // "TB ki dawai de di."
    s = c.read(voiceControllerProvider);
    expect(s.fields.medicines, ['TB medicines (DOTS)']);
    await say(c);
    expect(c.read(voiceControllerProvider).phase, VoicePhase.saved);
  });

  test('Scenario 5: impossible BP → "Kya yeh sahi hai?" → re-ask', () async {
    final (c, tts) = await boot();
    c.read(voiceControllerProvider.notifier).startSession(scenario: scenario('impossible'));
    await say(c);
    var s = c.read(voiceControllerProvider);
    expect(s.ask, AskKind.suspicious);
    expect(tts.spoken.last, contains('310'));
    expect(tts.spoken.last, contains('क्या यह सही है'));
    await say(c); // "Nahi."
    s = c.read(voiceControllerProvider);
    expect(s.askField, 'bp');
    expect(s.fields.bpSystolic, isNull, reason: 'never auto-corrects; asks again');
    await say(c); // "110 by 70"
    s = c.read(voiceControllerProvider);
    expect(s.fields.bpSystolic, 110);
    expect(s.ask, AskKind.confirm);
    await say(c);
    expect(c.read(voiceControllerProvider).phase, VoicePhase.saved);
  });

  test('Cancel discards the unsaved visit', () async {
    final (c, _) = await boot();
    final before = c.read(appControllerProvider).visits.length;
    final v = c.read(voiceControllerProvider.notifier);
    v.startSession();
    await v.submitTyped('Rekha Devi BP 150 by 100');
    await v.submitTyped('ruko');
    expect(c.read(voiceControllerProvider).beneficiary, isNull);
    expect(c.read(appControllerProvider).visits.length, before);
  });

  test('Plan query reads the daily plan, Rekha first', () async {
    final (c, tts) = await boot();
    final v = c.read(voiceControllerProvider.notifier);
    v.startSession();
    await v.submitTyped('Namaste, aaj mujhe kiske ghar jaana hai?');
    expect(tts.spoken.last, contains('पहले रेखा देवी के घर जाइए'));
  });

  test('Offline save stays pending, then syncs (demo) when back online', () async {
    final (c, _) = await boot();
    final app = c.read(appControllerProvider.notifier);
    await app.setSimulateOffline(true);
    final b = c.read(appControllerProvider).beneficiary('BEN004')!;
    final out = await app.markVisitDone(b);
    var saved = c.read(appControllerProvider).visits.firstWhere((v) => v.id == out.visit.id);
    expect(saved.syncStatus, SyncStatus.pending);
    expect(c.read(appControllerProvider).pendingSync, greaterThan(0));
    await app.setSimulateOffline(false);
    saved = c.read(appControllerProvider).visits.firstWhere((v) => v.id == out.visit.id);
    expect(saved.syncStatus, SyncStatus.demoLocal);
    expect(c.read(appControllerProvider).pendingSync, 0);
  });

  test('Kannada and Marathi language switch by voice', () async {
    final (c, tts) = await boot();
    final v = c.read(voiceControllerProvider.notifier);
    v.startSession(askLanguage: true);
    await v.submitTyped('ಕನ್ನಡ');
    expect(c.read(appControllerProvider).language, AppLanguage.kn);
    expect(tts.spoken.last, contains('ಕನ್ನಡ'));
    await v.submitTyped('bhasha badlo');
    expect(c.read(voiceControllerProvider).ask, AskKind.language);
    await v.submitTyped('Marathi');
    expect(c.read(appControllerProvider).language, AppLanguage.mr);
  });
}
