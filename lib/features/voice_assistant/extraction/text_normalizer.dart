/// Script + vocabulary normalisation shared by the extractor and the
/// beneficiary matcher.
///
/// Pipeline: Kannada script -> Devanagari (the Unicode Indic blocks are
/// ISCII-aligned, so a fixed offset maps most code points), native digits ->
/// ASCII, punctuation -> segment breaks ("|"), then every known keyword in
/// any of the three languages / scripts is mapped to ONE canonical Latin token.
class TextNormalizer {
  TextNormalizer._();

  static const segmentBreak = '|';

  /// Kannada (U+0C80–U+0CFF) -> Devanagari (U+0900–U+097F).
  static String kannadaToDevanagari(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0C80 && r <= 0x0CFF) {
        b.writeCharCode(r - 0x380);
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  /// Devanagari -> Kannada (used to display/speak names in Kannada).
  static String devanagariToKannada(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0901 && r <= 0x096F && r != 0x093C) {
        b.writeCharCode(r + 0x380);
      } else if (r == 0x093C) {
        // nukta has no Kannada equivalent; drop it
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  static String digitsToAscii(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0966 && r <= 0x096F) {
        b.writeCharCode(0x30 + r - 0x0966);
      } else if (r >= 0x0CE6 && r <= 0x0CEF) {
        b.writeCharCode(0x30 + r - 0x0CE6);
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  /// Folds Devanagari spelling variation: long/short vowels, nasal marks,
  /// nukta, visarga. Used for keyword and name comparison only.
  static String foldDevanagari(String s) => s
      .replaceAll('़', '') // nukta
      .replaceAll('ी', 'ि') // ी -> ि
      .replaceAll('ू', 'ु') // ू -> ु
      .replaceAll('ँ', '') // chandrabindu
      .replaceAll('ं', '') // anusvara
      .replaceAll('ः', '') // visarga
      .replaceAll('ॆ', 'े') // short e (from Kannada) -> e
      .replaceAll('ॊ', 'ो') // short o -> o
      .replaceAll('ई', 'इ') // ई -> इ
      .replaceAll('ऊ', 'उ'); // ऊ -> उ

  /// Phonetic key for romanised names: "Suneetha" == "Sunita".
  static String phoneticKey(String s) {
    var t = s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    const pairs = [
      ['ee', 'i'], ['ii', 'i'], ['oo', 'u'], ['uu', 'u'], ['aa', 'a'],
      ['th', 't'], ['dh', 'd'], ['bh', 'b'], ['kh', 'k'], ['gh', 'g'],
      ['ph', 'p'], ['sh', 's'], ['chh', 'c'], ['ch', 'c'], ['w', 'v'],
      ['z', 'j'], ['q', 'k'], ['x', 'ks'], ['ou', 'u'], ['au', 'o'],
    ];
    for (final p in pairs) {
      t = t.replaceAll(p[0], p[1]);
    }
    t = t.replaceAll(RegExp(r'h'), '');
    t = t.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
    if (t.length > 3 && (t.endsWith('a') || t.endsWith('y'))) {
      t = t.substring(0, t.length - 1);
    }
    return t;
  }

  static int editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost]
            .reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  /// Script-level cleanup; keeps names intact (no keyword mapping).
  static String basic(String raw) {
    var s = kannadaToDevanagari(raw);
    s = digitsToAscii(s).toLowerCase();
    s = foldDevanagari(s);
    // Ellipses, commas, sentence ends and dandas are segment breaks so that
    // "ward... chhe mahine" never becomes "ward 6".
    s = s.replaceAll(RegExp(r'(\.\s*){2,}|…'), ' | ');
    s = s.replaceAll(RegExp(r'(?<!\d)\.|\.(?!\d)'), ' | ');
    s = s.replaceAll(RegExp(r'[,;!?।॥\n]'), ' | ');
    s = s.replaceAll('/', ' by ');
    s = s.replaceAll(RegExp(r'''[-_"'()\[\]{}:*]'''), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  static List<String> tokens(String s) =>
      s.split(' ').where((t) => t.isNotEmpty).toList();
}
