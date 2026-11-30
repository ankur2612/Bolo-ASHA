import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/strings.dart';
import '../../data/models/beneficiary.dart';
import '../../data/models/enums.dart';
import '../../data/models/followup.dart';
import '../../data/models/visit.dart';
import '../../data/repositories/app_controller.dart';
import '../daily_planner/daily_planner.dart';
import '../visits/domain/clinical_rules.dart';
import 'demo_scenarios.dart';
import 'extraction/beneficiary_matcher.dart';
import 'extraction/extraction_result.dart';
import 'extraction/extraction_service.dart';
import 'extraction/rule_based_extractor.dart';
import 'speech/speech_service.dart';

enum VoicePhase { idle, recording, processing, asking, confirming, saved, error }

enum AskKind { none, beneficiary, disambiguation, husband, field, suspicious, correction, confirm, language }

@immutable
class VoiceState {
  const VoiceState({
    this.phase = VoicePhase.idle,
    this.ask = AskKind.none,
    this.askField,
    this.prompt = '',
    this.transcripts = const [],
    this.partial = '',
    this.beneficiary,
    this.candidates = const [],
    this.type,
    this.fields = const HealthFields(),
    this.skipped = const {},
    this.unusualConfirmed = const {},
    this.highlight = const {},
    this.noisy = false,
    this.transcriptionSource = 'none',
    this.extractionSource = 'local_rules',
    this.language,
    this.savedVisit,
    this.savedFollowup,
    this.recordingStartedAt,
    this.engineId = 'demo',
    this.engineNote,
    this.scenario,
    this.nameMentioned = false,
  });

  final VoicePhase phase;
  final AskKind ask;
  final String? askField;
  final String prompt;
  final List<String> transcripts;
  final String partial;
  final Beneficiary? beneficiary;
  final List<Beneficiary> candidates;
  final VisitType? type;
  final HealthFields fields;
  final Set<String> skipped;
  final Set<String> unusualConfirmed;
  final Set<String> highlight;
  final bool noisy;
  final String transcriptionSource;
  final String extractionSource;
  final String? language;
  final Visit? savedVisit;
  final Followup? savedFollowup;
  final DateTime? recordingStartedAt;
  final String engineId;
  final String? engineNote;
  final DemoScenario? scenario;
  final bool nameMentioned;

  bool get hasDraft => beneficiary != null || transcripts.isNotEmpty;
  bool get isDemoEngine => engineId == 'demo';

  VoiceState copyWith({
    VoicePhase? phase,
    AskKind? ask,
    String? askField,
    bool clearAskField = false,
    String? prompt,
    List<String>? transcripts,
    String? partial,
    Beneficiary? beneficiary,
    List<Beneficiary>? candidates,
    VisitType? type,
    HealthFields? fields,
    Set<String>? skipped,
    Set<String>? unusualConfirmed,
    Set<String>? highlight,
    bool? noisy,
    String? transcriptionSource,
    String? extractionSource,
    String? language,
    Visit? savedVisit,
    Followup? savedFollowup,
    DateTime? recordingStartedAt,
    String? engineId,
    String? engineNote,
    bool clearEngineNote = false,
    bool? nameMentioned,
  }) =>
      VoiceState(
        phase: phase ?? this.phase,
        ask: ask ?? this.ask,
        askField: clearAskField ? null : (askField ?? this.askField),
        prompt: prompt ?? this.prompt,
        transcripts: transcripts ?? this.transcripts,
        partial: partial ?? this.partial,
        beneficiary: beneficiary ?? this.beneficiary,
        candidates: candidates ?? this.candidates,
        type: type ?? this.type,
        fields: fields ?? this.fields,
        skipped: skipped ?? this.skipped,
        unusualConfirmed: unusualConfirmed ?? this.unusualConfirmed,
        highlight: highlight ?? this.highlight,
        noisy: noisy ?? this.noisy,
        transcriptionSource: transcriptionSource ?? this.transcriptionSource,
        extractionSource: extractionSource ?? this.extractionSource,
        language: language ?? this.language,
        savedVisit: savedVisit ?? this.savedVisit,
        savedFollowup: savedFollowup ?? this.savedFollowup,
        recordingStartedAt: recordingStartedAt ?? this.recordingStartedAt,
        engineId: engineId ?? this.engineId,
        engineNote: clearEngineNote ? null : (engineNote ?? this.engineNote),
        scenario: scenario,
        nameMentioned: nameMentioned ?? this.nameMentioned,
      );
}

final voiceControllerProvider = NotifierProvider<VoiceController, VoiceState>(VoiceController.new);

/// Speech engines are long-lived singletons.
final speechEnginesProvider = Provider<SpeechEngines>((ref) => SpeechEngines());

class SpeechEngines {
  late final wispr = WisprFlowSpeechService();
  late final whisper = WhisperSpeechService();
  late final device = DeviceSpeechService();
  late final demo = DemoSpeechService();
}

class VoiceController extends Notifier<VoiceState> {
  static const maxRecording = Duration(seconds: 90);
  final _extraction = ExtractionService();
  final _matcher = const BeneficiaryMatcher();
  final _rules = ClinicalRules.standard;
  SpeechRecognitionService? _active;
  Timer? _maxTimer;
  bool _forceDevice = false;

  @override
  VoiceState build() {
    ref.onDispose(() => _maxTimer?.cancel());
    return const VoiceState();
  }

  AppData get _app => ref.read(appControllerProvider);
  S get _s => S(_app.language);
  SpeechEngines get _engines => ref.read(speechEnginesProvider);

  // ------------------------------------------------------------ session ---
  void startSession({DemoScenario? scenario, bool askLanguage = false, Beneficiary? beneficiary}) {
    _maxTimer?.cancel();
    if (scenario != null) {
      _engines.demo.loadScript(scenario.utterances);
    } else {
      _engines.demo.clearScript();
    }
    state = VoiceState(
      scenario: scenario,
      ask: askLanguage ? AskKind.language : AskKind.none,
      prompt: askLanguage ? _s.t('languageQuestion') : _s.t('micHint'),
      engineId: _pickEngine(scenario != null).id,
      beneficiary: beneficiary,
      type: beneficiary == null ? null : VisitType.forCategory(beneficiary.category),
    );
    if (askLanguage) _say(state.prompt);
  }

  SpeechRecognitionService _pickEngine(bool scenario) {
    final app = _app;
    final e = _engines;
    if (scenario || app.engine == SpeechEngine.demo) return e.demo;
    if (_forceDevice) return e.device;
    switch (app.engine) {
      case SpeechEngine.wisprFlow:
        return app.online ? e.wispr : e.device;
      case SpeechEngine.whisper:
        return app.online ? e.whisper : e.device;
      case SpeechEngine.device:
        return e.device;
      case SpeechEngine.demo:
        return e.demo;
      case SpeechEngine.auto:
        if (!app.demoMode && app.online) return e.wispr;
        return e.device;
    }
  }

  Future<void> _say(String text) => ref.read(ttsProvider).speak(text, _app.language);

  void _prompt(String text, {VoicePhase? phase, AskKind? ask, String? field, bool clearField = false}) {
    state = state.copyWith(
      prompt: text,
      phase: phase,
      ask: ask,
      askField: field,
      clearAskField: clearField,
    );
    _say(text);
  }

  // ---------------------------------------------------------- recording ---
  Future<void> startListening() async {
    if (state.phase == VoicePhase.recording || state.phase == VoicePhase.processing) return;
    await ref.read(ttsProvider).stop();
    var engine = _pickEngine(state.scenario != null);
    if (engine is! DemoSpeechService && !await engine.isAvailable()) {
      // Device recogniser unavailable (e.g. desktop browser without Web
      // Speech): fall back to the clearly labelled DEMO typing adapter.
      engine = _engines.demo;
    }
    _active = engine;
    state = state.copyWith(
      phase: VoicePhase.recording,
      partial: '',
      recordingStartedAt: DateTime.now(),
      engineId: engine.id,
    );
    try {
      await engine.startRecording(
        language: _app.language,
        onPartial: (p) => state = state.copyWith(partial: p),
      );
      _maxTimer?.cancel();
      _maxTimer = Timer(maxRecording, stopListening);
    } on SpeechException catch (e) {
      _handleSpeechError(e);
    } catch (e) {
      _handleSpeechError(SpeechException('unavailable', '$e'));
    }
  }

  Future<void> stopListening() async {
    _maxTimer?.cancel();
    final engine = _active;
    if (engine == null || state.phase != VoicePhase.recording) return;
    state = state.copyWith(phase: VoicePhase.processing, prompt: _s.t('processing'));
    try {
      await engine.stopRecording();
      final r = await engine.transcribe();
      await handleTranscript(r.text, source: r.source, confidence: r.confidence);
    } on SpeechException catch (e) {
      _handleSpeechError(e);
    } catch (e) {
      _handleSpeechError(SpeechException('provider', '$e'));
    }
  }

  /// "Ruko"/Cancel button while recording, or cancelling the whole visit.
  Future<void> cancelRecording() async {
    _maxTimer?.cancel();
    await _active?.cancel();
    state = state.copyWith(phase: state.hasDraft ? VoicePhase.asking : VoicePhase.idle);
  }

  /// Discards the unsaved visit. Nothing is persisted.
  Future<void> cancelVisit() async {
    _maxTimer?.cancel();
    await _active?.cancel();
    _engines.demo.clearScript();
    state = VoiceState(engineId: state.engineId);
    _prompt(_s.t('cancelled'), phase: VoicePhase.idle, ask: AskKind.none);
  }

  void _handleSpeechError(SpeechException e) {
    debugPrint('speech error: $e');
    final phase = state.hasDraft ? VoicePhase.asking : VoicePhase.idle;
    switch (e.code) {
      case 'empty':
        _prompt(_s.t('silence'), phase: phase);
      case 'permission':
        _prompt(_s.t('micPermission'), phase: VoicePhase.error);
      default:
        // Network / provider failure: switch to the on-device recogniser.
        if (_active is WisprFlowSpeechService || _active is WhisperSpeechService) {
          _forceDevice = true;
          state = state.copyWith(engineNote: _s.t('engineFallback'));
          _prompt('${_s.t('engineFallback')} ${_s.t('noise')}', phase: phase);
        } else {
          _prompt(_s.t('noise'), phase: phase);
        }
    }
  }

  /// Typed input (demo / accessibility fallback) goes through the exact same
  /// pipeline as speech.
  Future<void> submitTyped(String text) async {
    if (text.trim().isEmpty) return;
    await ref.read(ttsProvider).stop();
    state = state.copyWith(phase: VoicePhase.processing, prompt: _s.t('processing'));
    await handleTranscript(text, source: 'typed');
  }

  // --------------------------------------------------------- core logic ---
  Future<void> handleTranscript(String text, {required String source, double? confidence}) async {
    final app = _app;
    final ex = await _extraction.extract(
      text,
      language: app.language.code,
      useCloud: app.cloudExtraction,
      online: app.online,
      contextType: state.type,
      confidence: confidence,
    );
    state = state.copyWith(
      transcripts: [...state.transcripts, text],
      transcriptionSource: source,
      extractionSource: ex.source,
      language: ex.language,
      partial: '',
    );

    // Global commands work at any point.
    if (ex.intent == VoiceIntent.cancel) return cancelVisit();
    if (ex.intent == VoiceIntent.languageSwitch) {
      return _prompt(_s.t('languageQuestion'), phase: VoicePhase.asking, ask: AskKind.language);
    }
    if (ex.intent == VoiceIntent.planQuery && state.beneficiary == null) {
      state = state.copyWith(transcripts: []);
      return _prompt(planSpeech(), phase: VoicePhase.idle, ask: AskKind.none);
    }

    switch (state.ask) {
      case AskKind.language:
        return _handleLanguage(text);
      case AskKind.suspicious:
        return _handleSuspicious(ex);
      case AskKind.field:
        return _handleFieldAnswer(ex);
      case AskKind.disambiguation:
      case AskKind.husband:
        return _handleWho(text, ex);
      case AskKind.correction:
        if (ex.hasAnyField || ex.bareNumbers.isNotEmpty) return _applyCorrection(ex);
        if (ex.intent == VoiceIntent.yes) return confirm(ConfirmationMethod.voice);
        return _prompt(_s.t('correctionAsk'));
      case AskKind.confirm:
        if (ex.hasAnyField) return _applyCorrection(ex);
        if (ex.intent == VoiceIntent.yes) return confirm(ConfirmationMethod.voice);
        if (ex.intent == VoiceIntent.no) {
          return _prompt(_s.t('correctionAsk'), phase: VoicePhase.asking, ask: AskKind.correction);
        }
        return _prompt('${_s.t('notUnderstood')} ${_s.t('isCorrect')}', phase: VoicePhase.confirming);
      case AskKind.beneficiary:
      case AskKind.none:
        break;
    }

    // New visit utterance (or answer to "who is the visit for?").
    if (!ex.hasAnyField && ex.ward == null && ex.noisy) {
      return _prompt(_s.t('noise'), phase: state.hasDraft ? VoicePhase.asking : VoicePhase.idle);
    }
    _mergeNew(ex);
    if (state.beneficiary == null) {
      final m = _matcher.match(text, app.myBeneficiaries,
          ward: ex.ward, husbandName: ex.husbandName, typeHint: ex.visitTypeHint ?? state.type);
      if (m.match != null) {
        _setBeneficiary(m.match!, ex.visitTypeHint);
      } else {
        state = state.copyWith(candidates: m.candidates, nameMentioned: m.nameMentioned || state.nameMentioned);
      }
    }
    if (state.beneficiary == null && !ex.hasAnyField && !state.nameMentioned) {
      if (ex.intent == VoiceIntent.unknown && state.transcripts.length == 1 && state.fields.medicines.isEmpty) {
        return _prompt(_s.t('notUnderstood'), phase: VoicePhase.idle);
      }
    }
    if (ex.noisy) state = state.copyWith(noisy: true);
    _next(prefix: ex.noisy ? _s.t('noisePartial') : null);
  }

  void _mergeNew(ExtractionResult ex) {
    var f = state.fields.merge(ex.fields);
    state = state.copyWith(fields: f, type: state.type ?? (state.beneficiary == null ? ex.visitTypeHint : null));
  }

  void _setBeneficiary(Beneficiary b, VisitType? hint) {
    var type = VisitType.forCategory(b.category);
    if (hint == VisitType.vaccination && b.category == BeneficiaryCategory.newborn) type = VisitType.vaccination;
    state = state.copyWith(beneficiary: b, candidates: const [], type: type);
  }

  Future<void> _handleLanguage(String text) async {
    final t = text.toLowerCase();
    AppLanguage? l;
    if (RegExp(r'kannad|ಕನ್ನಡ|कन्नड').hasMatch(t)) {
      l = AppLanguage.kn;
    } else if (RegExp(r'marath|मराठी|ಮರಾಠಿ').hasMatch(t)) {
      l = AppLanguage.mr;
    } else if (RegExp(r'hind|हिंदी|हिन्दी|ಹಿಂದಿ').hasMatch(t)) {
      l = AppLanguage.hi;
    }
    if (l == null) return _prompt(_s.t('languageQuestion'));
    await chooseLanguage(l);
  }

  Future<void> chooseLanguage(AppLanguage l) async {
    await ref.read(appControllerProvider.notifier).setLanguage(l);
    state = state.copyWith(transcripts: []);
    _prompt(S(l).t('languageSaved'), phase: VoicePhase.idle, ask: AskKind.none);
  }

  void _handleSuspicious(ExtractionResult ex) {
    final f = state.askField!;
    if (ex.hasAnyField) {
      // She restated the value — take the new one and re-validate.
      state = state.copyWith(fields: _override(state.fields, ex, onlyMentioned: true));
      return _next();
    }
    if (ex.intent == VoiceIntent.yes) {
      state = state.copyWith(unusualConfirmed: {...state.unusualConfirmed, f});
      return _next();
    }
    if (ex.intent == VoiceIntent.no) {
      state = state.copyWith(fields: _clearField(state.fields, f));
      return _askField(f);
    }
    _prompt(state.prompt);
  }

  void _handleFieldAnswer(ExtractionResult ex) {
    final f = state.askField!;
    if (ex.intent == VoiceIntent.skip) {
      state = state.copyWith(skipped: {...state.skipped, f == 'bp_dia' ? 'bp' : f});
      return _next();
    }
    var fields = state.fields.merge(ex.fields);
    final n = ex.bareNumbers;
    if (n.isNotEmpty) {
      switch (f) {
        case 'weight':
          fields = fields.weightKg == null ? fields.copyWith(weightKg: n.first.toDouble()) : fields;
        case 'pregnancy_month':
          fields = fields.pregnancyMonth == null ? fields.copyWith(pregnancyMonth: n.first.toInt()) : fields;
        case 'bp':
          if (n.length >= 2) {
            fields = fields.copyWith(bpSystolic: n[0].toInt(), bpDiastolic: n[1].toInt());
          } else if (fields.bpSystolic == null) {
            fields = fields.copyWith(bpSystolic: n.first.toInt());
          }
        case 'bp_dia':
          fields = fields.copyWith(bpDiastolic: n.first.toInt());
      }
    }
    if (fields == state.fields || _sameFields(fields, state.fields)) {
      return _prompt('${_s.t('notUnderstood')} ${state.prompt}');
    }
    state = state.copyWith(fields: fields, highlight: {f == 'bp_dia' ? 'bp' : f});
    _next();
  }

  bool _sameFields(HealthFields a, HealthFields b) =>
      a.pregnancyMonth == b.pregnancyMonth &&
      a.bpSystolic == b.bpSystolic &&
      a.bpDiastolic == b.bpDiastolic &&
      a.weightKg == b.weightKg &&
      listEquals(a.medicines, b.medicines) &&
      a.nextVisitDate == b.nextVisitDate &&
      a.notes == b.notes;

  void _handleWho(String text, ExtractionResult ex) {
    final app = _app;
    _mergeNew(ex);
    Beneficiary? pick;
    if (state.candidates.isNotEmpty) {
      pick = _matcher.choose(text, state.candidates,
          ward: ex.ward, husbandName: ex.husbandName, numbers: ex.bareNumbers);
    }
    if (pick == null) {
      final pool = state.candidates.isNotEmpty ? state.candidates : app.myBeneficiaries;
      final m = _matcher.match(text, pool, ward: ex.ward, husbandName: ex.husbandName, typeHint: state.type);
      pick = m.match;
      if (pick == null && ex.husbandName == null) {
        // Husband name said without "pati".
        final byH = pool.where((b) => BeneficiaryMatcher.husbandMatches(b, text)).toList();
        if (byH.length == 1) pick = byH.first;
      }
    }
    if (pick != null) {
      _setBeneficiary(pick, ex.visitTypeHint);
      return _next();
    }
    _prompt(state.ask == AskKind.disambiguation ? _disambiguationPrompt() : _s.t('husbandAsk'));
  }

  void _applyCorrection(ExtractionResult ex) {
    var fields = _override(state.fields, ex, onlyMentioned: true);
    final changed = <String>{...ex.mentioned};
    if (ex.mentioned.isEmpty && ex.bareNumbers.isNotEmpty && state.askField != null) {
      // e.g. "52" after "Kya badalna hai?" while a field is highlighted
      return _prompt(_s.t('correctionAsk'));
    }
    state = state.copyWith(fields: fields, highlight: changed, unusualConfirmed: state.unusualConfirmed.difference(changed));
    // Re-validate the corrected values, then read back ONLY what changed.
    final sus = _rules.suspiciousFields(state.fields, state.type ?? VisitType.general)
        .where((f) => !state.unusualConfirmed.contains(f))
        .toList();
    if (sus.isNotEmpty) return _askSuspicious(sus.first);
    final parts = _readbackParts(only: changed);
    _prompt('${parts.join('। ')}। ${_s.t('isCorrect')}', phase: VoicePhase.confirming, ask: AskKind.confirm, clearField: true);
  }

  /// Replace (not union) only the fields explicitly mentioned.
  HealthFields _override(HealthFields base, ExtractionResult ex, {required bool onlyMentioned}) {
    final e = ex.fields;
    final m = ex.mentioned;
    return HealthFields(
      pregnancyMonth: m.contains('pregnancy_month') ? e.pregnancyMonth : base.pregnancyMonth,
      bpSystolic: m.contains('bp') ? (e.bpSystolic ?? base.bpSystolic) : base.bpSystolic,
      bpDiastolic: m.contains('bp') ? (e.bpDiastolic ?? base.bpDiastolic) : base.bpDiastolic,
      weightKg: m.contains('weight') ? e.weightKg : base.weightKg,
      medicines: m.contains('medicines') ? e.medicines : base.medicines,
      nextVisitDate: m.contains('next_visit') ? e.nextVisitDate : base.nextVisitDate,
      notes: m.contains('notes') ? e.notes : base.notes,
    );
  }

  HealthFields _clearField(HealthFields f, String key) => HealthFields(
        pregnancyMonth: key == 'pregnancy_month' ? null : f.pregnancyMonth,
        bpSystolic: key == 'bp' ? null : f.bpSystolic,
        bpDiastolic: key == 'bp' ? null : f.bpDiastolic,
        weightKg: key == 'weight' ? null : f.weightKg,
        medicines: f.medicines,
        nextVisitDate: f.nextVisitDate,
        notes: f.notes,
      );

  /// Decides the single next question (one at a time), or reads back.
  void _next({String? prefix}) {
    String p(String s) => prefix == null ? s : '$prefix $s';
    if (state.beneficiary == null) {
      if (state.candidates.length > 1) {
        return _prompt(p(_disambiguationPrompt()), phase: VoicePhase.asking, ask: AskKind.disambiguation);
      }
      if (state.nameMentioned) {
        return _prompt(p(_s.t('notFound')), phase: VoicePhase.asking, ask: AskKind.husband);
      }
      return _prompt(p(_s.t('whoIsVisit')), phase: VoicePhase.asking, ask: AskKind.beneficiary);
    }
    final type = state.type ?? VisitType.forCategory(state.beneficiary!.category);
    final sus = _rules.suspiciousFields(state.fields, type).where((f) => !state.unusualConfirmed.contains(f)).toList();
    if (sus.isNotEmpty) return _askSuspicious(sus.first, prefix: prefix);
    final f = state.fields;
    if (f.bpSystolic != null && f.bpDiastolic == null && !state.skipped.contains('bp')) {
      return _askField('bp_dia', prefix: prefix);
    }
    for (final req in _rules.requiredFields(type)) {
      if (_rules.isMissing(req, f) && !state.skipped.contains(req)) return _askField(req, prefix: prefix);
    }
    final parts = _readbackParts();
    _prompt(p('${parts.join('। ')}। ${_s.t('isCorrect')}'),
        phase: VoicePhase.confirming, ask: AskKind.confirm, clearField: true);
  }

  void _askField(String field, {String? prefix}) {
    final key = field == 'bp_dia' ? 'ask_bpDiastolic' : 'ask_$field';
    final msg = _s.t(key);
    _prompt(prefix == null ? msg : '$prefix $msg', phase: VoicePhase.asking, ask: AskKind.field, field: field);
  }

  void _askSuspicious(String field, {String? prefix}) {
    final f = state.fields;
    final v = switch (field) {
      'bp' => '${f.bpSystolic ?? '?'} ${_s.lang == AppLanguage.kn ? 'ಬೈ' : 'बाय'} ${f.bpDiastolic ?? '?'}',
      'weight' => _num(f.weightKg),
      _ => '${f.pregnancyMonth}',
    };
    final msg = _s.t('sus_$field', {'v': v});
    _prompt(prefix == null ? msg : '$prefix $msg', phase: VoicePhase.asking, ask: AskKind.suspicious, field: field);
  }

  String _disambiguationPrompt() {
    final parts = state.candidates
        .take(3)
        .map((b) => _s.t('wardOf', {'w': b.ward, 'name': _s.name(b)}))
        .toList();
    return '${parts.join(_s.t('ambiguousJoin'))}?';
  }

  static String _num(num? n) => n == null ? '' : (n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(1));

  List<String> _readbackParts({Set<String>? only}) {
    final s = _s;
    final f = state.fields;
    final out = <String>[];
    bool want(String k) => only == null || only.contains(k);
    if (only == null && state.beneficiary != null) out.add(s.name(state.beneficiary!));
    if (want('pregnancy_month') && f.pregnancyMonth != null) out.add(s.t('rb_month', {'v': f.pregnancyMonth}));
    if (want('bp') && f.bpSystolic != null) {
      out.add(s.t('rb_bp', {'s': f.bpSystolic, 'd': f.bpDiastolic ?? '?'}));
    }
    if (want('weight') && f.weightKg != null) out.add(s.t('rb_weight', {'v': _num(f.weightKg)}));
    if (want('medicines') && f.medicines.isNotEmpty) {
      out.add(s.t('rb_meds', {'v': f.medicines.map(s.medicine).join(', ')}));
    }
    if (want('next_visit') && f.nextVisitDate != null) out.add(s.t('rb_next', {'v': s.date(f.nextVisitDate!)}));
    return out;
  }

  // ------------------------------------------------------ confirmation ---
  /// Explicit confirmation (voice "haan" or the green button). The ONLY
  /// path that persists a visit.
  Future<void> confirm(ConfirmationMethod method) async {
    final b = state.beneficiary;
    if (b == null || (state.ask != AskKind.confirm && state.ask != AskKind.correction)) return;
    if (method == ConfirmationMethod.tap && state.isDemoEngine) {
      // Judge tapped instead of "speaking" the scripted yes.
      _engines.demo.skipNextIf((u) => const RuleBasedExtractor().extract(u).intent == VoiceIntent.yes);
    }
    state = state.copyWith(phase: VoicePhase.processing);
    final out = await ref.read(appControllerProvider.notifier).saveConfirmedVisit(
          beneficiary: b,
          type: state.type ?? VisitType.forCategory(b.category),
          fields: state.fields,
          transcript: state.transcripts.join(' | '),
          method: method,
          extractionSource: state.extractionSource,
          transcriptionSource: state.transcriptionSource,
          unusualConfirmed: state.unusualConfirmed.toList(),
          language: state.language,
        );
    final app = _app;
    final msg = out.visit.isHighRisk
        ? '${_s.t('saved')} ${_s.t('highRiskSaved')}'
        : (app.online ? _s.t('saved') : _s.t('savedOffline'));
    state = state.copyWith(savedVisit: out.visit, savedFollowup: out.followup);
    _prompt(msg, phase: VoicePhase.saved, ask: AskKind.none, clearField: true);
  }

  /// Red "Nahi, badlein" button.
  void reject() {
    if (state.isDemoEngine) {
      _engines.demo.skipNextIf((u) => const RuleBasedExtractor().extract(u).intent == VoiceIntent.no &&
          !const RuleBasedExtractor().extract(u).hasAnyField);
    }
    _prompt(_s.t('correctionAsk'), phase: VoicePhase.asking, ask: AskKind.correction);
  }

  /// Tap-based answer to a suspicious-value question.
  void answerSuspicious(bool yes) {
    if (state.isDemoEngine) {
      _engines.demo.skipNextIf((u) {
        final i = const RuleBasedExtractor().extract(u).intent;
        return yes ? i == VoiceIntent.yes : i == VoiceIntent.no;
      });
    }
    final ex = ExtractionResult(
      fields: const HealthFields(),
      intent: yes ? VoiceIntent.yes : VoiceIntent.no,
      language: _app.language.code,
      canonicalText: '',
    );
    _handleSuspicious(ex);
  }

  /// Tap-based disambiguation.
  void chooseBeneficiary(Beneficiary b) {
    if (state.isDemoEngine) _engines.demo.skipNextIf((u) => u.toLowerCase().contains('ward'));
    _setBeneficiary(b, null);
    _next();
  }

  /// Keypad edit for one field (accessibility / no-mic fallback).
  void setFieldManually(String field, String value) {
    final nums = RegExp(r'\d+(?:\.\d+)?').allMatches(value).map((m) => num.parse(m[0]!)).toList();
    if (nums.isEmpty) return;
    var f = state.fields;
    switch (field) {
      case 'weight':
        f = HealthFields(
            pregnancyMonth: f.pregnancyMonth, bpSystolic: f.bpSystolic, bpDiastolic: f.bpDiastolic,
            weightKg: nums.first.toDouble(), medicines: f.medicines, nextVisitDate: f.nextVisitDate, notes: f.notes);
      case 'pregnancy_month':
        f = HealthFields(
            pregnancyMonth: nums.first.toInt(), bpSystolic: f.bpSystolic, bpDiastolic: f.bpDiastolic,
            weightKg: f.weightKg, medicines: f.medicines, nextVisitDate: f.nextVisitDate, notes: f.notes);
      case 'bp':
      case 'bp_dia':
        if (nums.length >= 2) {
          f = f.copyWith(bpSystolic: nums[0].toInt(), bpDiastolic: nums[1].toInt());
        } else if (field == 'bp_dia') {
          f = f.copyWith(bpDiastolic: nums[0].toInt());
        } else {
          return;
        }
      default:
        return;
    }
    final key = field == 'bp_dia' ? 'bp' : field;
    state = state.copyWith(
      fields: f,
      highlight: {key},
      unusualConfirmed: state.unusualConfirmed.difference({key}),
    );
    if (state.isDemoEngine) _engines.demo.skipNextIf((u) => RegExp(r'^\s*[\d ]+(kilo|by)?[\d ]*\s*$').hasMatch(u));
    _next();
  }

  void skipField() {
    final f = state.askField;
    if (f == null) return;
    state = state.copyWith(skipped: {...state.skipped, f == 'bp_dia' ? 'bp' : f});
    _next();
  }

  bool _autoplaying = false;
  bool get autoplaying => _autoplaying;

  /// DEMO: plays the whole scripted scenario hands-free (mic → speak → stop
  /// → read-back), pausing between turns so judges can follow along.
  Future<void> autoplay() async {
    if (_autoplaying) return;
    _autoplaying = true;
    try {
      while (_engines.demo.hasScripted && state.phase != VoicePhase.saved) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        await startListening();
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        await stopListening();
        await Future<void>.delayed(const Duration(milliseconds: 2200));
      }
    } finally {
      _autoplaying = false;
    }
  }

  /// Re-speak the current prompt or a single field.
  void speak(String text) => _say(text);
  void repeatPrompt() => _say(state.prompt);

  String fieldSpeech(String key) {
    final parts = _readbackParts(only: {key});
    return parts.isEmpty ? '${_s.t('f_$key')}: ${_s.t('missing')}' : parts.join('। ');
  }

  // ------------------------------------------------------------- plan -----
  String planSpeech() {
    final app = _app;
    final s = _s;
    final plan = const DailyPlanner().build(
      beneficiaries: app.myBeneficiaries,
      followups: app.myFollowups,
      visits: app.myVisits,
    );
    final name = s.localName(app.user?.nameLocal.split(' ').first ?? '');
    final pending = plan.pending;
    if (pending.isEmpty) return s.t('allDone');
    final first = pending.first;
    final out = StringBuffer(s.t('planIntro', {'name': name, 'n': pending.length}));
    out.write(' ');
    out.write(s.t('planFirst', {'name': s.name(first.beneficiary), 'reason': s.t('r_${first.reasons.first.name}')}));
    final rest = pending.skip(1).take(3).map((i) => s.name(i.beneficiary)).toList();
    if (rest.isNotEmpty) {
      out.write(' ');
      out.write(s.t('planThen', {'names': rest.join(', ')}));
    }
    return out.toString();
  }
}
