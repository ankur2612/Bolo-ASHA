/// Scripted DEMO conversations. Each entry is what the ASHA "says" at each
/// turn; the demo speech adapter returns them in order when the mic is used.
class DemoScenario {
  const DemoScenario(this.id, this.titleKey, this.utterances, this.expectation);
  final String id;
  final String titleKey;
  final List<String> utterances;
  final String expectation;
}

const demoScenarios = <DemoScenario>[
  DemoScenario(
    'normal',
    'scenario1',
    [
      // BP 120/80 keeps this a NORMAL visit: under the standard "140 OR 90"
      // rule a diastolic of 90 is already flagged for ANM review.
      'Sunita Devi, chhe mahine ki garbhvati, BP 120 by 80, vajan 52 kilo, iron goli de di, agla checkup 12 tareekh.',
      'Haan, sahi hai.',
    ],
    'Transcription → extraction → read-back → confirmation → local save → dashboard',
  ),
  DemoScenario(
    'noisy',
    'scenario2',
    [
      'Sunita Devi ward... chhe mahine... BP one thirty... vajan fifty two...',
      '80',
      'Nahi, vajan 54 kilo.',
      'Haan, sahi hai.',
    ],
    'Noise warning → partial values kept → missing-field question → correction → confirmation',
  ),
  DemoScenario(
    'high_risk',
    'scenario3',
    [
      'Rekha Devi, nau mahine ki garbhvati, BP 150 by 100.',
      '48 kilo',
      'Haan, sahi hai.',
    ],
    'High-risk flag → ANM review task → dashboard alert → follow-up status',
  ),
  DemoScenario(
    'ambiguous',
    'scenario4',
    [
      'Sunita Devi, vajan 49 kilo.',
      'Ward 7 wali.',
      'TB ki dawai de di.',
      'Haan, sahi hai.',
    ],
    'Two matching names → "Ward 4 ki ya ward 7 ki?" → TB follow-up',
  ),
  DemoScenario(
    'impossible',
    'scenario5',
    [
      'Anita Devi, chaar mahine ki garbhvati, BP 310 by 80, vajan 47 kilo.',
      'Nahi.',
      '110 by 70',
      'Haan, sahi hai.',
    ],
    'Impossible value → "BP 310? Kya yeh sahi hai?" → re-ask → confirmation',
  ),
];
