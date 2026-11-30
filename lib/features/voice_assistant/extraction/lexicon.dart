import 'text_normalizer.dart';

/// Multilingual keyword lexicon (Hindi, Marathi, Kannada; romanised and
/// native script). Every surface form maps to one canonical Latin token.
/// Kannada-script entries are transliterated to Devanagari on load so they
/// match the normalised transcript.
class Lexicon {
  Lexicon._();

  static final Map<String, String> canonical = _build({
    'vajan': [
      'vajan', 'wajan', 'vazan', 'wazan', 'vajn', 'weight', 'vajana',
      'वजन', 'वज़न', 'तूक', 'ತೂಕ', 'toka', 'tooka', 'tuka',
    ],
    'kilo': ['kilo', 'kg', 'kgs', 'kilogram', 'kilograms', 'kilu', 'किलो', 'केजी', 'ಕಿಲೋ', 'ಕೆಜಿ'],
    'bp': ['bp', 'बीपी', 'बिपि', 'ಬಿಪಿ', 'pressure', 'प्रेशर', 'प्रेसर', 'ರಕ್ತದೊತ್ತಡ', 'रक्तचाप'],
    'by': ['by', 'bai', 'bye', 'upon', 'over', 'बाय', 'बटा', 'ಬೈ', 'batta', 'bata'],
    'mahine': [
      'mahine', 'mahina', 'maheene', 'maheena', 'mahinay', 'mahinon', 'mahino', 'month',
      'months', 'mahinyachi', 'mahinyanchi', 'mahinyachya', 'mahinyan', 'tingalu', 'tingala',
      'thingalu', 'maas', 'महीने', 'महीना', 'महिने', 'महिना', 'महिन्याची', 'महिन्यांची',
      'महिन्याच्या', 'ತಿಂಗಳು', 'ತಿಂಗಳ', 'माह',
    ],
    'garbhvati': [
      'garbhvati', 'garbhwati', 'garbhavati', 'garbhawati', 'pregnant', 'pregnancy',
      'garbhini', 'garodar', 'गर्भवती', 'गरोदर', 'गर्भिणी', 'ಗರ್ಭಿಣಿ', 'प्रेग्नेंट',
    ],
    'shishu': [
      'shishu', 'navjaat', 'navjat', 'baccha', 'bachcha', 'bachha', 'bacha', 'baby',
      'newborn', 'bal', 'baal', 'mula', 'baala', 'शिशु', 'नवजात', 'बच्चा', 'बच्चे', 'बाळ',
      'ಮಗು', 'ಶಿಶು',
    ],
    'tb': ['tb', 'टीबी', 'ಟಿಬಿ', 'dots', 'tuberculosis', 'kshay', 'क्षय'],
    'tika': [
      'tika', 'teeka', 'tikakaran', 'vaccine', 'vaccination', 'injection', 'teeke',
      'टीका', 'टीके', 'टीकाकरण', 'लस', 'lasikaran', 'लसीकरण', 'ಲಸಿಕೆ',
    ],
    'ward': ['ward', 'vard', 'wad', 'vaard', 'वार्ड', 'वॉर्ड', 'ವಾರ್ಡ್', 'ವಾರ್ಡು'],
    'tareekh': [
      'tareekh', 'tarikh', 'tareek', 'tarik', 'tarakh', 'date', 'tarikhla', 'taarikh',
      'तारीख', 'तारिख', 'तारखेला', 'तारीखला', 'ದಿನಾಂಕ', 'ತಾರೀಖು', 'tarkhela',
    ],
    'agla': [
      'agla', 'agli', 'agle', 'next', 'pudhchi', 'pudhil', 'mundina', 'अगला', 'अगली', 'अगले',
      'पुढची', 'पुढील', 'पुढचा', 'ಮುಂದಿನ',
    ],
    'pati': [
      'pati', 'husband', 'navra', 'gharwala', 'ganda', 'yajaman', 'पति', 'नवरा', 'घरवाला',
      'ಗಂಡ', 'ಪತಿ', 'यजमान',
    ],
    'nahi': [
      'nahi', 'nahin', 'nai', 'no', 'nope', 'galat', 'naahi', 'nako', 'illa', 'alla',
      'नहीं', 'नही', 'नाही', 'नको', 'गलत', 'ಇಲ್ಲ', 'ಅಲ್ಲ', 'ತಪ್ಪು',
    ],
    'haan': [
      'haan', 'han', 'ha', 'haa', 'hanji', 'haanji', 'yes', 'yeah', 'sahi', 'theek', 'thik',
      'ok', 'okay', 'correct', 'bilkul', 'ho', 'hoy', 'barobar', 'houdu', 'howdu', 'sari',
      'हाँ', 'हां', 'हा', 'जी', 'सही', 'ठीक', 'बिल्कुल', 'हो', 'होय', 'बरोबर', 'ಹೌದು', 'ಸರಿ',
    ],
    'ruko': [
      'ruko', 'ruk', 'cancel', 'radd', 'raddh', 'stop', 'thamba', 'thamb', 'nilisi',
      'nillisi', 'beda', 'रुको', 'रुकिए', 'रद्द', 'कैंसल', 'थांबा', 'ಬೇಡ', 'ನಿಲ್ಲಿಸಿ', 'ರದ್ದು',
    ],
    'goli': ['goli', 'goliyan', 'tablet', 'tablets', 'dawai', 'dawa', 'dava', 'medicine',
      'गोली', 'गोलियां', 'दवाई', 'दवा', 'गोळ्या', 'गोळी', 'औषध', 'ಮಾತ್ರೆ', 'ಔಷಧಿ', 'matre'],
  });

  static Map<String, String> _build(Map<String, List<String>> src) {
    final out = <String, String>{};
    src.forEach((canon, forms) {
      for (final f in forms) {
        final key = TextNormalizer.foldDevanagari(
            TextNormalizer.kannadaToDevanagari(f).toLowerCase());
        out[key] = canon;
      }
    });
    return out;
  }

  /// Number words. Values >= 100 only for "sau"/"hundred".
  static final Map<String, num> numberWords = _buildNumbers();

  static Map<String, num> _buildNumbers() {
    final m = <String, num>{};
    void add(List<String> forms, num v) {
      for (final f in forms) {
        m[TextNormalizer.foldDevanagari(TextNormalizer.kannadaToDevanagari(f).toLowerCase())] = v;
      }
    }

    // English
    const en = [
      'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten',
      'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen',
      'eighteen', 'nineteen',
    ];
    for (var i = 0; i < en.length; i++) {
      add([en[i]], i);
    }
    const enTens = ['twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
    for (var i = 0; i < enTens.length; i++) {
      add([enTens[i]], (i + 2) * 10);
    }
    add(['hundred'], 100);

    // Hindi 1..100 (romanised, common spellings) + Devanagari for frequent ones.
    const hi = <int, List<String>>{
      1: ['ek', 'एक'], 2: ['do', 'दो'], 3: ['teen', 'tin', 'तीन'], 4: ['char', 'chaar', 'चार'],
      5: ['paanch', 'panch', 'पांच', 'पाँच'],
      6: ['chhe', 'chhah', 'chheh', 'che', 'cheh', 'chhai', 'chah', 'छह', 'छे', 'छः', 'छै'],
      7: ['saat', 'sat', 'सात'], 8: ['aath', 'aat', 'आठ'], 9: ['nau', 'nao', 'नौ'],
      10: ['das', 'dus', 'दस'], 11: ['gyarah', 'gyara', 'ग्यारह'], 12: ['barah', 'bara', 'बारह'],
      13: ['terah', 'tera', 'तेरह'], 14: ['chaudah', 'chauda', 'चौदह'],
      15: ['pandrah', 'pandra', 'पंद्रह'], 16: ['solah', 'sola', 'सोलह'],
      17: ['satrah', 'satra', 'सत्रह'], 18: ['atharah', 'athara', 'अठारह'],
      19: ['unnis', 'unees', 'उन्नीस'], 20: ['bees', 'bis', 'बीस'], 21: ['ikkis', 'इक्कीस'],
      22: ['bais', 'बाईस'], 23: ['teis', 'tees', 'तेईस'], 24: ['chaubis', 'चौबीस'],
      25: ['pachchis', 'pachis', 'पच्चीस'], 26: ['chhabbis', 'छब्बीस'], 27: ['sattais', 'सत्ताईस'],
      28: ['atthais', 'अट्ठाईस'], 29: ['untis', 'उनतीस'], 30: ['tees', 'tis', 'तीस'],
      31: ['iktis', 'इकतीस'], 32: ['battis', 'बत्तीस'], 33: ['taintis', 'तैंतीस'],
      34: ['chauntis', 'चौंतीस'], 35: ['paintis', 'पैंतीस'], 36: ['chhattis', 'छत्तीस'],
      37: ['saintis', 'सैंतीस'], 38: ['adtis', 'artis', 'अड़तीस'], 39: ['untalis', 'उनतालीस'],
      40: ['chalis', 'chaalis', 'चालीस'], 41: ['iktalis', 'इकतालीस'], 42: ['bayalis', 'बयालीस'],
      43: ['taintalis', 'तैंतालीस'], 44: ['chavalis', 'chauvalis', 'चवालीस'],
      45: ['paintalis', 'पैंतालीस'], 46: ['chhiyalis', 'छियालीस'], 47: ['saintalis', 'सैंतालीस'],
      48: ['adtalis', 'artalis', 'अड़तालीस'], 49: ['unchas', 'उनचास'],
      50: ['pachas', 'pachaas', 'पचास'], 51: ['ikyavan', 'ikyawan', 'इक्यावन'],
      52: ['bavan', 'baavan', 'bawan', 'बावन'], 53: ['tirpan', 'tirepan', 'तिरपन'],
      54: ['chauvan', 'chauwan', 'चौवन'], 55: ['pachpan', 'पचपन'], 56: ['chhappan', 'छप्पन'],
      57: ['sattavan', 'सत्तावन'], 58: ['atthavan', 'अट्ठावन'], 59: ['unsath', 'उनसठ'],
      60: ['saath', 'साठ'], 61: ['iksath', 'इकसठ'], 62: ['basath', 'बासठ'], 63: ['tirsath', 'तिरसठ'],
      64: ['chausath', 'चौंसठ'], 65: ['painsath', 'पैंसठ'], 66: ['chhiyasath', 'छियासठ'],
      67: ['sadsath', 'सड़सठ'], 68: ['adsath', 'अड़सठ'], 69: ['unhattar', 'उनहत्तर'],
      70: ['sattar', 'सत्तर'], 71: ['ikhattar', 'इकहत्तर'], 72: ['bahattar', 'बहत्तर'],
      73: ['tihattar', 'तिहत्तर'], 74: ['chauhattar', 'चौहत्तर'], 75: ['pachhattar', 'पचहत्तर'],
      76: ['chhihattar', 'छिहत्तर'], 77: ['satattar', 'सतहत्तर'], 78: ['athattar', 'अठहत्तर'],
      79: ['unasi', 'उन्यासी'], 80: ['assi', 'अस्सी'], 81: ['ikyasi', 'इक्यासी'],
      82: ['bayasi', 'बयासी'], 83: ['tirasi', 'तिरासी'], 84: ['chaurasi', 'चौरासी'],
      85: ['pachasi', 'पचासी'], 86: ['chhiyasi', 'छियासी'], 87: ['sattasi', 'सत्तासी'],
      88: ['athasi', 'अट्ठासी'], 89: ['navasi', 'नवासी'], 90: ['nabbe', 'nabbe', 'नब्बे'],
      91: ['ikyanve', 'इक्यानवे'], 92: ['banve', 'बानवे'], 93: ['tiranve', 'तिरानवे'],
      94: ['chauranve', 'चौरानवे'], 95: ['pachanve', 'पचानवे'], 96: ['chhiyanve', 'छियानवे'],
      97: ['sattanve', 'सत्तानवे'], 98: ['atthanve', 'अट्ठानवे'], 99: ['ninyanve', 'निन्यानवे'],
      100: ['sau', 'सौ', 'shambhar', 'शंभर', 'nooru', 'ನೂರು'],
    };
    hi.forEach((v, forms) => add(forms, v));
    // Marathi
    add(['don', 'दोन'], 2);
    add(['saha', 'सहा'], 6);
    add(['daha', 'दहा'], 10);
    add(['vees', 'वीस'], 20);
    add(['pannas', 'पन्नास'], 50);
    add(['ainshi', 'ऐंशी'], 80);
    add(['navvad', 'नव्वद'], 90);
    // Kannada (romanised + script)
    add(['ondu', 'ಒಂದು'], 1);
    add(['eradu', 'ಎರಡು'], 2);
    add(['mooru', 'ಮೂರು'], 3);
    add(['naalku', 'nalku', 'ನಾಲ್ಕು'], 4);
    add(['aidu', 'ಐದು'], 5);
    add(['aaru', 'ಆರು'], 6);
    add(['elu', 'yelu', 'ಏಳು'], 7);
    add(['entu', 'yentu', 'ಎಂಟು'], 8);
    add(['ombattu', 'ಒಂಬತ್ತು'], 9);
    add(['hattu', 'ಹತ್ತು'], 10);
    add(['ippattu', 'ಇಪ್ಪತ್ತು'], 20);
    add(['moovattu', 'ಮೂವತ್ತು'], 30);
    add(['nalavattu', 'ನಲವತ್ತು'], 40);
    add(['aivattu', 'ಐವತ್ತು'], 50);
    add(['aravattu', 'ಅರವತ್ತು'], 60);
    add(['eppattu', 'ಎಪ್ಪತ್ತು'], 70);
    add(['embattu', 'ಎಂಬತ್ತು'], 80);
    add(['tombattu', 'ತೊಂಬತ್ತು'], 90);
    // Ordinals (used for pregnancy month: "nauve mahine")
    add(['pehla', 'pehle', 'pahla'], 1);
    add(['doosra', 'dusra', 'doosre', 'dusre'], 2);
    add(['teesra', 'tisra', 'teesre'], 3);
    add(['chautha', 'chauthe'], 4);
    add(['paanchva', 'paanchve', 'panchva', 'panchve'], 5);
    add(['chhatha', 'chhathe', 'chhatva', 'chhatve', 'छठा', 'छठे'], 6);
    add(['saatva', 'saatve', 'satva', 'satve', 'सातवां', 'सातवें', 'सातवा'], 7);
    add(['aathva', 'aathve', 'athva', 'athve', 'आठवां', 'आठवें', 'आठवा'], 8);
    add(['nauva', 'nauve', 'navva', 'navve', 'navam', 'नौवां', 'नौवें', 'नववा', 'नवव्या'], 9);
    // "tees" is both 23-variant and 30: prefer 30.
    m['tees'] = 30;
    return m;
  }

  /// Words that are numbers only in a numeric context ("de do" = "give").
  static const ambiguousNumberWords = {'do', 'saath', 'sat', 'tin', 'bis'};

  static const numericContextTokens = {
    'mahine', 'kilo', 'tareekh', 'by', 'bp', 'vajan', 'ward', 'din', 'hafte', 'sau', 'hundred',
  };

  static const decimalWords = {'point', 'dashamlav', 'दशमलव'};
  static const halfWords = {'saadhe', 'sadhe', 'saade', 'साढ़े', 'साढे', 'साडे'};

  static const planQueryPhrases = [
    'kiske ghar', 'kis ke ghar', 'kahan jaana', 'kaha jana', 'kahan jana', 'aaj ka plan',
    'kaun kaun', 'kiske yahan', 'aaj kahan', 'किसके घर', 'किस के घर', 'कहां जाना', 'कहाँ जाना',
    'आज का प्लान', 'कुणाच्या घरी', 'कोणाच्या घरी', 'kunachya ghari', 'yaara mane', 'ಯಾರ ಮನೆ',
    'ಇಂದು ಎಲ್ಲಿ', 'daily plan', 'today plan',
  ];

  static const languageSwitchPhrases = [
    'bhasha badlo', 'bhasha badal', 'bhasha badlein', 'language change', 'change language',
    'भाषा बदलो', 'भाषा बदलें', 'भाषा बदला', 'ಭಾಷೆ ಬದಲಿಸಿ', 'ಭಾಷೆ ಬದಲಾಯಿಸಿ', 'bhashe badalisi',
  ];

  static const skipPhrases = [
    'pata nahi', 'nahi pata', 'maloom nahi', 'nahi liya', 'nahi kiya', 'nahi mapa', 'skip',
    'chhod do', 'chhodo', 'baad mein', 'पता नहीं', 'नहीं पता', 'मालूम नहीं', 'नहीं लिया',
    'माहीत नाही', 'माहिती नाही', 'ಗೊತ್ತಿಲ್ಲ', 'gottilla', 'mahit nahi',
  ];

  static const medicineKeywords = <String, List<String>>{
    'iron tablets': ['iron', 'ifa', 'aayran', 'ayran', 'आयरन', 'आइरन', 'लोह', 'ಕಬ್ಬಿಣ', 'kabbina', 'ifa'],
    'calcium tablets': ['calcium', 'kalshiyam', 'कैल्शियम', 'कॅल्शियम', 'ಕ್ಯಾಲ್ಸಿಯಂ'],
    'folic acid': ['folic', 'फोलिक', 'ಫೋಲಿಕ್'],
    'ORS': ['ors', 'ओआरएस'],
    'zinc': ['zinc', 'जिंक', 'ಜಿಂಕ್'],
    'albendazole': ['albendazole', 'अल्बेंडाजोल', 'kide'],
    'paracetamol': ['paracetamol', 'पैरासिटामोल', 'crocin'],
    'Td injection': ['td', 'tt'],
  };

  static const vaccineKeywords = <String, List<String>>{
    'BCG': ['bcg'],
    'OPV': ['opv', 'polio', 'पोलियो'],
    'Pentavalent': ['penta', 'pentavalent'],
    'Rotavirus': ['rota', 'rotavirus'],
    'Measles-Rubella': ['mr', 'measles', 'khasra', 'खसरा'],
    'Hepatitis B': ['hepatitis', 'hep'],
  };

  static const noteKeywords = <String, List<String>>{
    'fever': ['bukhar', 'bukhaar', 'बुखार', 'taap', 'ताप', 'jwara', 'ಜ್ವರ', 'fever'],
    'swelling': ['sujan', 'soojan', 'सूजन', 'सूज', 'ಊತ', 'swelling'],
    'headache': ['sardard', 'सिरदर्द', 'headache', 'ತಲೆನೋವು'],
    'bleeding': ['bleeding', 'रक्तस्राव', 'ರಕ್ತಸ್ರಾವ'],
    'vomiting': ['ulti', 'उल्टी', 'vomiting', 'ವಾಂತಿ'],
    'cough': ['khansi', 'खांसी', 'खोकला', 'cough', 'ಕೆಮ್ಮು'],
    'blurred vision': ['dhundla', 'धुंधला'],
    'not feeding well': ['doodh nahi', 'दूध नहीं'],
  };

  static String fold(String s) =>
      TextNormalizer.foldDevanagari(TextNormalizer.kannadaToDevanagari(s).toLowerCase());
}
