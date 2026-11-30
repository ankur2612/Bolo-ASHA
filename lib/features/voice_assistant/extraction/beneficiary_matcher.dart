import '../../../data/models/beneficiary.dart';
import '../../../data/models/enums.dart';
import 'text_normalizer.dart';

class MatchResult {
  const MatchResult({this.match, this.candidates = const [], this.nameMentioned = false});

  /// Exactly one beneficiary identified.
  final Beneficiary? match;

  /// More than one plausible beneficiary (ask the ASHA to choose).
  final List<Beneficiary> candidates;
  final bool nameMentioned;

  bool get ambiguous => match == null && candidates.length > 1;
  bool get notFound => match == null && candidates.isEmpty;
}

/// Matches a transcript against the ASHA's own (cached) beneficiaries.
/// Works with romanised names (phonetic key) and Devanagari / Kannada
/// script names (folded script comparison). Runs fully offline.
class BeneficiaryMatcher {
  const BeneficiaryMatcher();

  static const _stopNames = {
    'devi', 'kumari', 'ka', 'ki', 'shishu', 'देवी', 'कुमारी', 'का', 'शिशु', 'baby', 'of',
  };

  MatchResult match(
    String transcript,
    List<Beneficiary> all, {
    int? ward,
    String? husbandName,
    VisitType? typeHint,
  }) {
    final text = TextNormalizer.basic(transcript);
    final toks = TextNormalizer.tokens(text).where((t) => t != '|').toList();
    final latinKeys = toks.map(TextNormalizer.phoneticKey).where((k) => k.length >= 3).toSet();
    final scriptToks = toks.map(TextNormalizer.foldDevanagari).toSet();

    final scored = <Beneficiary, int>{};
    for (final b in all) {
      final s = _nameScore(b, latinKeys, scriptToks);
      if (s > 0) scored[b] = s;
    }
    if (scored.isEmpty) return const MatchResult();
    final best = scored.values.reduce((a, b) => a > b ? a : b);
    var cands = scored.entries.where((e) => e.value == best).map((e) => e.key).toList();

    List<Beneficiary> narrow(List<Beneficiary> c, bool Function(Beneficiary) f) {
      final n = c.where(f).toList();
      return n.isEmpty ? c : n;
    }

    if (ward != null) cands = narrow(cands, (b) => b.ward == ward);
    if (husbandName != null && husbandName.isNotEmpty) {
      cands = narrow(cands, (b) => husbandMatches(b, husbandName));
    }
    if (typeHint != null && cands.length > 1) {
      final cat = switch (typeHint) {
        VisitType.pregnancy => BeneficiaryCategory.pregnancy,
        VisitType.newborn || VisitType.vaccination => BeneficiaryCategory.newborn,
        VisitType.tb => BeneficiaryCategory.tb,
        VisitType.general => null,
      };
      if (cat != null) cands = narrow(cands, (b) => b.category == cat);
    }
    if (cands.length == 1) {
      return MatchResult(match: cands.first, candidates: cands, nameMentioned: true);
    }
    return MatchResult(candidates: cands, nameMentioned: true);
  }

  /// Resolves an answer to "Ward 4 ki Sunita Devi ya ward 7 ki?" among
  /// existing candidates, by ward number, husband name or position.
  Beneficiary? choose(String answer, List<Beneficiary> candidates,
      {int? ward, String? husbandName, List<num> numbers = const []}) {
    if (ward != null) {
      final w = candidates.where((b) => b.ward == ward).toList();
      if (w.length == 1) return w.first;
    }
    if (husbandName != null) {
      final h = candidates.where((b) => husbandMatches(b, husbandName)).toList();
      if (h.length == 1) return h.first;
    }
    for (final n in numbers) {
      final w = candidates.where((b) => b.ward == n).toList();
      if (w.length == 1) return w.first;
    }
    // Husband name mentioned without the word "pati".
    final text = TextNormalizer.basic(answer);
    final keys = TextNormalizer.tokens(text).map(TextNormalizer.phoneticKey).toSet();
    final scriptToks = TextNormalizer.tokens(text).map(TextNormalizer.foldDevanagari).toSet();
    final byHusband = candidates.where((b) {
      final first = b.husbandName.split(RegExp(r'[ /]')).first;
      final firstL = b.husbandNameLocal.split(RegExp(r'[ /]')).first;
      return keys.contains(TextNormalizer.phoneticKey(first)) ||
          scriptToks.contains(TextNormalizer.foldDevanagari(firstL));
    }).toList();
    if (byHusband.length == 1) return byHusband.first;
    return null;
  }

  static bool husbandMatches(Beneficiary b, String spoken) {
    final s = TextNormalizer.basic(spoken);
    final spokenKeys = TextNormalizer.tokens(s).map(TextNormalizer.phoneticKey).toSet();
    final spokenScript = TextNormalizer.tokens(s).map(TextNormalizer.foldDevanagari).toSet();
    final hk = b.husbandName
        .toLowerCase()
        .split(RegExp(r'[ /]+'))
        .where((p) => p.length >= 3)
        .map(TextNormalizer.phoneticKey);
    final hs = b.husbandNameLocal
        .split(RegExp(r'[ /]+'))
        .where((p) => p.isNotEmpty)
        .map(TextNormalizer.foldDevanagari);
    return hk.any(spokenKeys.contains) || hs.any(spokenScript.contains);
  }

  int _nameScore(Beneficiary b, Set<String> latinKeys, Set<String> scriptToks) {
    final latinParts =
        b.name.toLowerCase().split(RegExp(r'\s+')).where((p) => !_stopNames.contains(p)).toList();
    final scriptParts = b.nameLocal
        .split(RegExp(r'\s+'))
        .map(TextNormalizer.foldDevanagari)
        .where((p) => !_stopNames.contains(p))
        .toList();
    if (latinParts.isEmpty) return 0;
    final firstKey = TextNormalizer.phoneticKey(latinParts.first);
    var score = 0;
    if (latinKeys.contains(firstKey)) {
      score = 3;
    } else if (firstKey.length >= 4 &&
        latinKeys.any((k) => (k.length - firstKey.length).abs() <= 1 &&
            TextNormalizer.editDistance(k, firstKey) <= 1)) {
      score = 2;
    } else if (scriptParts.isNotEmpty && scriptToks.contains(scriptParts.first)) {
      score = 3;
    }
    if (score == 0) return 0;
    // Surname / second-name bonus.
    final surname = b.name.toLowerCase().split(RegExp(r'\s+'));
    if (surname.length > 1) {
      final sk = TextNormalizer.phoneticKey(surname[1]);
      final ss = b.nameLocal.split(RegExp(r'\s+'));
      if (latinKeys.contains(sk) ||
          (ss.length > 1 && scriptToks.contains(TextNormalizer.foldDevanagari(ss[1])))) {
        score += 1;
      }
    }
    return score;
  }
}
