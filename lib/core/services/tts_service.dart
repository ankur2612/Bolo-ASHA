import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../data/models/enums.dart';

/// Slow, clear, preferably female text-to-speech in hi-IN / kn-IN / mr-IN.
class TtsService {
  FlutterTts? _ttsInstance;
  FlutterTts get _tts => _ttsInstance ??= FlutterTts(); // lazy: no plugin work until first use
  AppLanguage? _configured;
  bool muted = false;
  bool _available = true;

  Future<void> _configure(AppLanguage lang) async {
    if (_configured == lang) return;
    try {
      await _tts.awaitSpeakCompletion(true);
      final ok = await _tts.isLanguageAvailable(lang.ttsLocale);
      // Marathi voices are missing on some phones: Hindi voice reads
      // Devanagari Marathi text acceptably.
      final locale = (ok == true || lang != AppLanguage.mr) ? lang.ttsLocale : 'hi-IN';
      await _tts.setLanguage(locale);
      await _tts.setSpeechRate(kIsWeb ? 0.85 : 0.42); // slightly slower than normal
      await _tts.setPitch(1.05);
      await _pickFemaleVoice(locale);
      _configured = lang;
    } catch (e) {
      debugPrint('TTS configure failed: $e');
      _available = false;
    }
  }

  Future<void> _pickFemaleVoice(String locale) async {
    try {
      final voices = await _tts.getVoices;
      if (voices is! List) return;
      final lc = locale.toLowerCase();
      final matching = voices
          .whereType<Map>()
          .where((v) => '${v['locale']}'.toLowerCase().replaceAll('_', '-') == lc)
          .toList();
      if (matching.isEmpty) return;
      Map? female = matching.cast<Map?>().firstWhere(
            (v) => '${v!['gender'] ?? ''}'.toLowerCase() == 'female' ||
                '${v['name']}'.toLowerCase().contains('female'),
            orElse: () => null,
          );
      // Google's hi-IN voices "-hia-"/"-hic-" are female on most devices.
      female ??= matching.cast<Map?>().firstWhere(
            (v) => RegExp(r'x-(hia|hic|kna|mra)').hasMatch('${v!['name']}'),
            orElse: () => null,
          );
      if (female != null) {
        await _tts.setVoice({'name': '${female['name']}', 'locale': '${female['locale']}'});
      }
    } catch (_) {}
  }

  Future<void> speak(String text, AppLanguage lang) async {
    if (muted || text.trim().isEmpty) return;
    await _configure(lang);
    if (!_available) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak failed: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
