import '../../../data/models/enums.dart';
import '../../../data/models/visit.dart';
import 'extraction_result.dart';
import 'lexicon.dart';
import 'text_normalizer.dart';

/// Offline, deterministic extractor for common ASHA visit phrases.
///
/// It never invents values: a field is set only when the transcript contains
/// an explicit number tied to an explicit keyword (or, for answers to a
/// specific question, a bare number the controller maps to that question).
class RuleBasedExtractor {
  const RuleBasedExtractor();

  static final _num = RegExp(r'^\d+(\.\d+)?$');

  ExtractionResult extract(
    String transcript, {
    double? confidence,
    DateTime? now,
    String fallbackLanguage = 'hi',
    VisitType? contextType,
  }) {
    now ??= DateTime.now();
    final language = detectLanguage(transcript, fallbackLanguage);
    final noisyMarkers = RegExp(r'\.\.\.|…|\[(inaudible|unclear|noise)\]|\?\?|\(unclear\)')
        .allMatches(transcript.toLowerCase())
        .length;
    final basic = TextNormalizer.basic(transcript);
    var toks = _mergePhrases(TextNormalizer.tokens(basic));
    toks = toks.map((t) => Lexicon.canonical[t] ?? t).toList();
    toks = _convertNumbers(toks);
    final text = toks.join(' ');
    final padded = ' $text ';

    final mentioned = <String>{};
    final usedNumbers = <num>[];
    int? ward;
    int? month;
    int? sys;
    int? dia;
    double? weight;
    DateTime? nextDate;
    var partialBp = false;

    // ---- ward ----
    final wardM = RegExp(r'(?:^| )ward (?:no |number |nambar |नंबर )?(\d{1,2})(?= |$)')
        .firstMatch(text);
    if (wardM != null) {
      ward = int.parse(wardM[1]!);
      usedNumbers.add(ward);
    }

    // ---- BP ----
    final bpM = RegExp(
            r'(?:^| )bp((?: [^\d| ][^ ]*){0,2}) (\d{2,3})(?: (?:by|par|पर|ba|and|aur|और) (\d{2,3}))?(?= |$)')
        .firstMatch(text);
    if (bpM != null) {
      sys = int.parse(bpM[2]!);
      usedNumbers.add(sys);
      if (bpM[3] != null) {
        dia = int.parse(bpM[3]!);
        usedNumbers.add(dia);
      } else {
        partialBp = true;
      }
      mentioned.add('bp');
    } else {
      final pair = RegExp(r'(?:^| )(\d{2,3}) by (\d{2,3})(?= |$)').firstMatch(text);
      if (pair != null) {
        final a = int.parse(pair[1]!), b = int.parse(pair[2]!);
        if (a >= 50 && a <= 320 && b >= 30 && b <= 200) {
          sys = a;
          dia = b;
          usedNumbers..add(a)..add(b);
          mentioned.add('bp');
        }
      }
    }

    // ---- weight ----
    final wM = RegExp(r'(?:^| )vajan((?: [^\d| ][^ ]*){0,2}) (\d{1,3}(?:\.\d+)?)(?= |$)')
            .firstMatch(text) ??
        RegExp(r'(?:^| )()(\d{1,3}(?:\.\d+)?) kilo(?= |$)').firstMatch(text);
    if (wM != null) {
      weight = double.parse(wM[2]!);
      usedNumbers.add(weight);
      mentioned.add('weight');
    }

    // ---- pregnancy month ----
    final mM = RegExp(r'(?:^| )(\d{1,2}) mahine(?= |$)').firstMatch(text);
    if (mM != null) {
      month = int.parse(mM[1]!);
      usedNumbers.add(month);
      mentioned.add('pregnancy_month');
    }

    // ---- next visit date ----
    final dM = RegExp(r'(?:^| )(\d{1,2}) tareekh(?= |$)').firstMatch(text) ??
        RegExp(r'(?:^| )tareekh (\d{1,2})(?= |$)').firstMatch(text);
    if (dM != null) {
      final day = int.parse(dM[1]!);
      usedNumbers.add(day);
      nextDate = _nextDayOfMonth(now, day);
      if (nextDate != null) mentioned.add('next_visit');
    } else if (toks.contains('agla')) {
      nextDate = _relativeDate(toks, now, usedNumbers);
      if (nextDate != null) mentioned.add('next_visit');
    }

    // ---- visit type hint ----
    VisitType? typeHint;
    if (toks.contains('garbhvati') || month != null) {
      typeHint = VisitType.pregnancy;
    } else if (toks.contains('shishu')) {
      typeHint = VisitType.newborn;
    } else if (toks.contains('tb')) {
      typeHint = VisitType.tb;
    } else if (toks.contains('tika')) {
      typeHint = VisitType.vaccination;
    }

    // ---- medicines / vaccines ----
    final meds = <String>[];
    Lexicon.medicineKeywords.forEach((name, kws) {
      final folded = kws.map(Lexicon.fold).toSet();
      for (var i = 0; i < toks.length; i++) {
        if (folded.contains(toks[i]) && !_negatedAfter(toks, i)) {
          if (!meds.contains(name)) meds.add(name);
          break;
        }
      }
    });
    final effectiveType = typeHint ?? contextType;
    final mentionsTbMeds = toks.contains('tb') || effectiveType == VisitType.tb;
    if (mentionsTbMeds && meds.isEmpty) {
      final gi = toks.indexOf('goli');
      if (gi >= 0 && !_negatedAfter(toks, gi)) meds.add('TB medicines (DOTS)');
    }
    final vaccines = <String>[];
    Lexicon.vaccineKeywords.forEach((name, kws) {
      final folded = kws.map(Lexicon.fold).toSet();
      if (toks.any(folded.contains)) vaccines.add(name);
    });
    if (vaccines.isNotEmpty) {
      meds.add('Vaccines: ${vaccines.join(', ')}');
      typeHint ??= VisitType.vaccination;
    }
    if (meds.isNotEmpty) mentioned.add('medicines');

    // ---- notes (symptoms mentioned; recorded, never interpreted) ----
    final symptoms = <String>[];
    Lexicon.noteKeywords.forEach((name, kws) {
      final folded = kws.map(Lexicon.fold).toSet();
      if (toks.any(folded.contains)) symptoms.add(name);
    });
    final notes = symptoms.isEmpty ? '' : 'Mentioned: ${symptoms.join(', ')}';
    if (notes.isNotEmpty) mentioned.add('notes');

    // ---- husband / parent name ----
    final husband = _husband(toks);

    // ---- bare numbers ----
    final allNums = toks.where(_num.hasMatch).map(num.parse).toList();
    for (final u in usedNumbers) {
      final idx = allNums.indexWhere((n) => n == u);
      if (idx >= 0) allNums.removeAt(idx);
    }

    // ---- intent ----
    final hasFields = mentioned.isNotEmpty;
    bool phrase(List<String> ps) =>
        ps.any((p) => ' $basic '.contains(' ${Lexicon.fold(p)} '));
    VoiceIntent intent;
    final nahiIdx = toks.indexOf('nahi');
    if (phrase(Lexicon.languageSwitchPhrases)) {
      intent = VoiceIntent.languageSwitch;
    } else if (phrase(Lexicon.planQueryPhrases)) {
      intent = VoiceIntent.planQuery;
    } else if (toks.contains('ruko') && !hasFields) {
      intent = VoiceIntent.cancel;
    } else if (phrase(Lexicon.skipPhrases) && !hasFields) {
      intent = VoiceIntent.skip;
    } else if (nahiIdx >= 0 && (nahiIdx <= 1 || !hasFields)) {
      intent = VoiceIntent.no;
    } else if (toks.contains('haan') && nahiIdx < 0) {
      intent = VoiceIntent.yes;
    } else if (hasFields) {
      intent = VoiceIntent.visitData;
    } else {
      intent = VoiceIntent.unknown;
    }

    final noisy = noisyMarkers > 0 || (confidence != null && confidence > 0 && confidence < 0.5);

    return ExtractionResult(
      fields: HealthFields(
        pregnancyMonth: month,
        bpSystolic: sys,
        bpDiastolic: dia,
        weightKg: weight,
        medicines: meds,
        nextVisitDate: nextDate,
        notes: notes,
      ),
      intent: intent,
      language: language,
      canonicalText: padded.trim(),
      visitTypeHint: typeHint,
      ward: ward,
      husbandName: husband,
      noisy: noisy,
      bareNumbers: allNums,
      partialBpSystolicOnly: partialBp,
      mentioned: mentioned,
    );
  }

  // --------------------------------------------------------------------------

  static String detectLanguage(String raw, String fallback) {
    if (RegExp(r'[ಀ-೿]').hasMatch(raw)) return 'kn';
    final lower = raw.toLowerCase();
    bool anyWord(List<String> ws) =>
        ws.any((w) => RegExp('(^|[^\\p{L}])${RegExp.escape(w)}(\$|[^\\p{L}])', unicode: true)
            .hasMatch(lower));
    if (RegExp(r'[ऀ-ॿ]').hasMatch(raw)) {
      if (anyWord(['आहे', 'नाही', 'दिल्या', 'गरोदर', 'महिन्याची', 'झाले', 'केले', 'आणि',
        'तारखेला', 'होय', 'बरोबर', 'नको', 'गोळ्या'])) {
        return 'mr';
      }
      return fallback == 'mr' ? 'mr' : 'hi';
    }
    if (anyWord(['ahe', 'aahe', 'dilya', 'garodar', 'mahinyachi', 'zale', 'tarkhela', 'nako',
      'hoy', 'barobar'])) {
      return 'mr';
    }
    if (anyWord(['tingalu', 'ide', 'kottide', 'matre', 'houdu', 'illa', 'garbhini', 'tooka',
      'ondu', 'eradu'])) {
      return 'kn';
    }
    return fallback;
  }

  List<String> _mergePhrases(List<String> t) {
    final out = <String>[];
    for (var i = 0; i < t.length; i++) {
      final a = t[i];
      final b = i + 1 < t.length ? t[i + 1] : '';
      if ((a == 'b' && b == 'p') || (a == 'बी' && b == 'पी') || (a == 'blood' && b == 'pressure')) {
        out.add('bp');
        i++;
      } else if ((a == 'टी' && b == 'बी') || (a == 't' && b == 'b')) {
        out.add('tb');
        i++;
      } else if (a == 'kilo' && b == 'gram') {
        out.add('kilo');
        i++;
      } else if (a == 'blood' || a == 'ब्लड') {
        // "blood pressure" variants where pressure maps to bp anyway
        continue;
      } else {
        out.add(a);
      }
    }
    return out;
  }

  bool _isNumWord(List<String> t, int i) {
    final w = t[i];
    if (!Lexicon.numberWords.containsKey(w)) return false;
    if (!Lexicon.ambiguousNumberWords.contains(w)) return true;
    final prev = i > 0 ? t[i - 1] : '';
    final next = i + 1 < t.length ? t[i + 1] : '';
    return Lexicon.numericContextTokens.contains(prev) ||
        Lexicon.numericContextTokens.contains(next);
  }

  List<String> _convertNumbers(List<String> t) {
    // Pass 1: runs of number words -> digit strings.
    final p1 = <String>[];
    var i = 0;
    while (i < t.length) {
      if (_isNumWord(t, i)) {
        final run = <num>[];
        while (i < t.length && _isNumWord(t, i)) {
          run.add(Lexicon.numberWords[t[i]]!);
          i++;
        }
        p1.addAll(_combine(run).map(_fmt));
      } else {
        p1.add(t[i]);
        i++;
      }
    }
    // Pass 2: halves, "dedh sau", decimals.
    final out = <String>[];
    for (var j = 0; j < p1.length; j++) {
      final a = p1[j];
      final b = j + 1 < p1.length ? p1[j + 1] : '';
      final c = j + 2 < p1.length ? p1[j + 2] : '';
      if (Lexicon.halfWords.map(Lexicon.fold).contains(a) && _num.hasMatch(b)) {
        out.add(_fmt(num.parse(b) + 0.5));
        j++;
      } else if ((a == 'dedh' || a == 'डेढ') && b == '100') {
        out.add('150');
        j++;
      } else if ((a == 'dhai' || a == 'ढाई') && b == '100') {
        out.add('250');
        j++;
      } else if (_num.hasMatch(a) && Lexicon.decimalWords.contains(b) && RegExp(r'^\d+$').hasMatch(c)) {
        out.add('$a.$c');
        j += 2;
      } else {
        out.add(a);
      }
    }
    return out;
  }

  /// Combines a run of spoken number values:
  ///   [50, 2] -> 52, [1, 30] -> 130 ("one thirty"), [1, 100, 30] -> 130.
  static List<num> _combine(List<num> run) {
    final out = <num>[];
    num result = 0, cur = 0;
    var started = false;
    for (final v in run) {
      if (v == 100) {
        cur = (cur == 0 ? 1 : cur) * 100;
        result += cur;
        cur = 0;
        started = true;
        continue;
      }
      if (!started && cur == 0) {
        cur = v;
        started = true;
      } else if (cur > 0 && cur < 10 && v >= 10 && v < 100 && result == 0) {
        cur = cur * 100 + v; // "one thirty"
      } else if (cur >= 20 && cur % 10 == 0 && v < 10 && v > 0) {
        cur += v; // "fifty two"
      } else if (cur >= 100 && cur % 100 >= 20 && cur % 10 == 0 && v < 10 && v > 0) {
        cur += v; // "one thirty two"
      } else if (cur == 0 && result > 0) {
        cur = v; // after "sau": "ek sau tees"
      } else {
        out.add(result + cur);
        result = 0;
        cur = v;
      }
    }
    if (started) out.add(result + cur);
    return out;
  }

  static String _fmt(num n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);

  bool _negatedAfter(List<String> t, int i) {
    for (var k = i + 1; k < t.length && k <= i + 4; k++) {
      if (t[k] == TextNormalizer.segmentBreak) return false;
      if (t[k] == 'nahi') return true;
    }
    return false;
  }

  static DateTime? _nextDayOfMonth(DateTime now, int day) {
    if (day < 1 || day > 31) return null;
    var y = now.year, m = now.month;
    if (day <= now.day) {
      m += 1;
      if (m > 12) {
        m = 1;
        y += 1;
      }
    }
    final lastDay = DateTime(y, m + 1, 0).day;
    if (day > lastDay) return null;
    return DateTime(y, m, day);
  }

  static DateTime? _relativeDate(List<String> t, DateTime now, List<num> used) {
    final today = DateTime(now.year, now.month, now.day);
    if (t.contains('kal') || t.contains('कल') || t.contains('naale') || t.contains('नाळे')) {
      return today.add(const Duration(days: 1));
    }
    if (t.contains('parson') || t.contains('परसों') || t.contains('परसो')) {
      return today.add(const Duration(days: 2));
    }
    const dayWords = {'din', 'दिन', 'divas', 'दिवस', 'दिवसांनी', 'दिनो', 'dina'};
    const weekWords = {'hafte', 'hafta', 'हफ्ते', 'हफ्ता', 'saptah', 'सप्ताह', 'aathavdyat', 'आठवड्यात', 'vaara', 'वार'};
    for (var i = 0; i < t.length; i++) {
      final isDay = dayWords.contains(t[i]);
      final isWeek = weekWords.contains(t[i]);
      if (!isDay && !isWeek) continue;
      var n = 1;
      if (i > 0 && _num.hasMatch(t[i - 1])) {
        n = num.parse(t[i - 1]).toInt();
        used.add(n);
      } else if (isDay) {
        continue;
      }
      return today.add(Duration(days: isWeek ? 7 * n : n));
    }
    return null;
  }

  static const _husbandFillers = {
    'ka', 'ki', 'ke', 'naam', 'nam', 'name', 'hai', 'है', 'का', 'की', 'के', 'नाम', 'नाव', 'hesaru',
    'हेसरु', 'chya', 'cha', 'che', 'ji', 'जी', 'is', 'shri', 'श्री', 'mr', 'aahe', 'आहे', 'tha', 'था',
  };

  static String? _husband(List<String> t) {
    final i = t.indexOf('pati');
    if (i < 0) return null;
    final parts = <String>[];
    for (var k = i + 1; k < t.length && parts.length < 2; k++) {
      final w = t[k];
      if (w == TextNormalizer.segmentBreak) {
        if (parts.isNotEmpty) break;
        continue;
      }
      if (_husbandFillers.contains(w)) continue;
      if (_num.hasMatch(w) || Lexicon.canonical.containsValue(w)) break;
      parts.add(w);
    }
    return parts.isEmpty ? null : parts.join(' ');
  }
}
