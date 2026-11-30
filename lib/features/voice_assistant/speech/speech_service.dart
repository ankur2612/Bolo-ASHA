import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/constants/app_config.dart';
import '../../../data/firebase/firebase_bootstrap.dart';
import '../../../data/models/enums.dart';
import 'audio_bytes.dart';

class TranscriptionResult {
  const TranscriptionResult({
    required this.text,
    required this.source,
    this.confidence,
    this.language,
    this.isDemo = false,
  });
  final String text;
  final String source;
  final double? confidence;
  final String? language;
  final bool isDemo;
}

class SpeechException implements Exception {
  SpeechException(this.code, [this.detail]);

  /// permission | unavailable | network | provider | empty
  final String code;
  final String? detail;
  @override
  String toString() => 'SpeechException($code${detail == null ? '' : ': $detail'})';
}

enum SpeechEngine {
  /// Wispr Flow when online + backend configured, else on-device, else demo.
  auto,
  wisprFlow,
  whisper,
  device,
  demo;

  static SpeechEngine fromName(String? n) =>
      SpeechEngine.values.firstWhere((e) => e.name == n, orElse: () => SpeechEngine.auto);
}

/// Provider-agnostic speech recognition contract. Swapping Wispr Flow,
/// Whisper, Bhashini or Sarvam means adding one adapter — the voice flow
/// never changes.
abstract class SpeechRecognitionService {
  String get id;
  bool get isSimulated => false;

  /// Live input level 0..1 for the pulse animation (may be empty).
  Stream<double> get levels => const Stream.empty();

  Future<bool> isAvailable();
  Future<void> startRecording({required AppLanguage language, void Function(String)? onPartial});
  Future<void> stopRecording();
  Future<TranscriptionResult> transcribe();
  Future<void> cancel();
}

// ============================================================================
// Recorder base: captures audio with the `record` plugin.
// ============================================================================
abstract class _RecorderBase extends SpeechRecognitionService {
  late final AudioRecorder _rec = AudioRecorder();
  String? _path;
  AppLanguage _lang = AppLanguage.hi;
  final _levelCtrl = StreamController<double>.broadcast();
  StreamSubscription<Amplitude>? _ampSub;

  RecordConfig get config;
  String get ext;

  @override
  Stream<double> get levels => _levelCtrl.stream;

  @override
  Future<void> startRecording({required AppLanguage language, void Function(String)? onPartial}) async {
    _lang = language;
    if (!await _rec.hasPermission()) throw SpeechException('permission');
    _path = await tempRecordingPath(ext);
    await _rec.start(config, path: _path!);
    _ampSub = _rec.onAmplitudeChanged(const Duration(milliseconds: 120)).listen((a) {
      // dBFS (-60..0) -> 0..1
      final v = ((a.current + 60) / 60).clamp(0.0, 1.0);
      _levelCtrl.add(v);
    });
  }

  @override
  Future<void> stopRecording() async {
    await _ampSub?.cancel();
    _ampSub = null;
    final p = await _rec.stop();
    if (p != null) _path = p;
  }

  @override
  Future<void> cancel() async {
    await _ampSub?.cancel();
    _ampSub = null;
    try {
      await _rec.cancel();
    } catch (_) {}
    await deleteRecording(_path);
    _path = null;
  }

  Future<Uint8List> takeAudio() async {
    final p = _path;
    if (p == null) throw SpeechException('empty');
    _path = null;
    final bytes = await readAndDeleteRecording(p);
    if (bytes.length < 2000) throw SpeechException('empty');
    return bytes;
  }

  AppLanguage get language => _lang;
}

// ============================================================================
// Wispr Flow — documented REST API (https://api-docs.wisprflow.ai).
//
//  * The org API key lives ONLY in Cloud Functions (secret WISPR_FLOW_API_KEY).
//  * The app asks our callable `wisprClientToken` for a short-lived client JWT
//    (Wispr's /generate_access_token), then calls Wispr's recommended client
//    endpoint POST /api/v1/dash/client_api with `Authorization: Bearer <JWT>`.
//  * Body: base64 16 kHz WAV `audio`, `language` list (ISO 639-1), `context`.
//  * Wispr's docs do not list hi/kn/mr explicitly — on any provider error the
//    controller falls back to the on-device recogniser.
// ============================================================================
class WisprFlowSpeechService extends _RecorderBase {
  static const _clientEndpoint = 'https://platform-api.wisprflow.ai/api/v1/dash/client_api';

  String? _token;
  DateTime _tokenExpiry = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  String get id => 'wispr_flow';

  @override
  String get ext => 'wav';

  /// Wispr requires 16 kHz PCM WAV. Mono 16-bit ≈ 32 KB/s; recordings are
  /// capped at 90 s by the UI (Wispr limit: 25 MB / 6 min).
  @override
  RecordConfig get config => const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        noiseSuppress: true,
        autoGain: true,
      );

  @override
  Future<bool> isAvailable() async => FirebaseBootstrap.isReady;

  Future<String> _clientToken() async {
    if (_token != null && DateTime.now().isBefore(_tokenExpiry)) return _token!;
    final fn = FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion)
        .httpsCallable('wisprClientToken');
    final res = await fn.call<Map<String, dynamic>>({});
    final data = Map<String, dynamic>.from(res.data);
    _token = data['access_token'] as String?;
    final ttl = (data['expires_in'] as num?)?.toInt() ?? 300;
    _tokenExpiry = DateTime.now().add(Duration(seconds: ttl - 30));
    if (_token == null) throw SpeechException('provider', 'no client token');
    return _token!;
  }

  @override
  Future<TranscriptionResult> transcribe() async {
    final audio = await takeAudio();
    final token = await _clientToken();
    final body = jsonEncode({
      'audio': base64Encode(audio),
      'language': [language.code],
      // `properties` is marked deprecated in prose but still required by the
      // published OpenAPI schema, so we send both.
      'properties': {'language': language.code, 'app_type': 'other'},
      'context': {
        'app': {'type': 'other'},
        // Domain vocabulary only — no beneficiary names or health data.
        'dictionary_context': const [
          'ASHA', 'ANM', 'BP', 'garbhvati', 'vajan', 'kilo', 'iron', 'calcium', 'ORS',
          'TB', 'DOTS', 'tareekh', 'mahine', 'ward', 'tika',
        ],
      },
    });
    final http.Response res;
    try {
      res = await http
          .post(Uri.parse(_clientEndpoint),
              headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
              body: body)
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw SpeechException('network', 'timeout');
    } catch (e) {
      throw SpeechException('network', '$e');
    }
    if (res.statusCode == 401) {
      _token = null; // force refresh next time
    }
    if (res.statusCode != 200) {
      throw SpeechException('provider', 'wispr ${res.statusCode}');
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final text = (j['text'] as String? ?? '').trim();
    if (text.isEmpty) throw SpeechException('empty');
    return TranscriptionResult(
      text: text,
      source: 'wispr_flow',
      language: j['detected_language'] as String?,
    );
  }
}

// ============================================================================
// Whisper-compatible adapter (OpenAI Whisper or any self-hosted server with
// the same API) — always proxied through our `transcribe` Cloud Function so
// no provider key ever ships in the app. Audio is AAC-compressed.
// ============================================================================
class WhisperSpeechService extends _RecorderBase {
  @override
  String get id => 'whisper';

  @override
  String get ext => 'm4a';

  @override
  RecordConfig get config => RecordConfig(
        encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
        sampleRate: 16000,
        numChannels: 1,
        bitRate: 32000,
        noiseSuppress: true,
        autoGain: true,
      );

  @override
  Future<bool> isAvailable() async => FirebaseBootstrap.isReady;

  @override
  Future<TranscriptionResult> transcribe() async {
    final audio = await takeAudio();
    try {
      final fn = FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion)
          .httpsCallable('transcribe', options: HttpsCallableOptions(timeout: const Duration(seconds: 40)));
      final res = await fn.call<Map<String, dynamic>>({
        'audioBase64': base64Encode(audio),
        'mimeType': kIsWeb ? 'audio/webm' : 'audio/mp4',
        'language': language.code,
      });
      final data = Map<String, dynamic>.from(res.data);
      final text = (data['text'] as String? ?? '').trim();
      if (text.isEmpty) throw SpeechException('empty');
      return TranscriptionResult(
          text: text, source: 'whisper', language: data['language'] as String?);
    } on FirebaseFunctionsException catch (e) {
      throw SpeechException(e.code == 'unavailable' ? 'network' : 'provider', e.message);
    }
  }
}

// ============================================================================
// On-device recogniser (Android SpeechRecognizer / browser Web Speech API).
// Works offline on Android when the Hindi/Kannada/Marathi offline language
// pack is installed. This is the offline fallback adapter.
// ============================================================================
class DeviceSpeechService extends SpeechRecognitionService {
  late final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  String _text = '';
  double? _conf;
  String? _error;
  final _levelCtrl = StreamController<double>.broadcast();
  Completer<void>? _done;

  @override
  String get id => 'device';

  @override
  Stream<double> get levels => _levelCtrl.stream;

  @override
  Future<bool> isAvailable() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onError: (SpeechRecognitionError e) {
          _error = e.errorMsg;
          if (_done != null && !_done!.isCompleted) _done!.complete();
        },
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && _done != null && !_done!.isCompleted) {
            _done!.complete();
          }
        },
      );
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<void> startRecording({required AppLanguage language, void Function(String)? onPartial}) async {
    if (!await isAvailable()) throw SpeechException('unavailable');
    _text = '';
    _conf = null;
    _error = null;
    _done = Completer<void>();
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        _text = r.recognizedWords;
        if (r.hasConfidenceRating) _conf = r.confidence;
        onPartial?.call(_text);
        if (r.finalResult && _done != null && !_done!.isCompleted) _done!.complete();
      },
      onSoundLevelChange: (l) => _levelCtrl.add(((l + 2) / 12).clamp(0.0, 1.0)),
      listenOptions: SpeechListenOptions(
        localeId: language.sttLocale,
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 90),
        pauseFor: const Duration(seconds: 6),
      ),
    );
  }

  @override
  Future<void> stopRecording() async {
    await _stt.stop();
    // Wait briefly for the final result.
    await (_done?.future ?? Future.value()).timeout(const Duration(seconds: 3), onTimeout: () {});
  }

  @override
  Future<TranscriptionResult> transcribe() async {
    if (_text.trim().isEmpty) {
      throw SpeechException(_error != null && _error!.contains('network') ? 'network' : 'empty', _error);
    }
    return TranscriptionResult(text: _text.trim(), source: 'device', confidence: _conf);
  }

  @override
  Future<void> cancel() async {
    await _stt.cancel();
    _text = '';
  }
}

// ============================================================================
// DEMO adapter — no microphone, no network. Returns scripted utterances (demo
// scenarios) or text the judge typed. Always labelled DEMO in the UI.
// ============================================================================
class DemoSpeechService extends SpeechRecognitionService {
  final List<String> _queue = [];
  String? _typed;
  String? _current;

  @override
  String get id => 'demo';

  @override
  bool get isSimulated => true;

  void loadScript(List<String> utterances) {
    _queue
      ..clear()
      ..addAll(utterances);
  }

  void clearScript() => _queue.clear();

  bool get hasScripted => _queue.isNotEmpty;
  String? get peekNext => _queue.isEmpty ? null : _queue.first;

  /// Provide what the judge typed in the "type instead of speaking" box.
  void provideTyped(String text) => _typed = text;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> startRecording({required AppLanguage language, void Function(String)? onPartial}) async {
    _current = null;
  }

  @override
  Future<void> stopRecording() async {
    if (_typed != null) {
      _current = _typed;
      _typed = null;
    } else if (_queue.isNotEmpty) {
      _current = _queue.removeAt(0);
    } else {
      _current = '';
    }
  }

  /// Drops the next scripted utterance (used when the judge taps a button
  /// instead of "speaking" the scripted reply).
  void skipNextIf(bool Function(String) test) {
    if (_queue.isNotEmpty && test(_queue.first)) _queue.removeAt(0);
  }

  @override
  Future<TranscriptionResult> transcribe() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final t = (_current ?? '').trim();
    if (t.isEmpty) throw SpeechException('empty');
    return TranscriptionResult(text: t, source: 'demo', isDemo: true, confidence: 0.9);
  }

  @override
  Future<void> cancel() async {
    _current = null;
  }
}
