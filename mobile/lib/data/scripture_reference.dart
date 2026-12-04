class ScripturePassage {
  const ScripturePassage(
    this.book,
    this.bookName,
    this.chapter,
    this.firstVerse,
    this.lastVerse,
  );
  final String book, bookName;
  final int chapter;
  final int? firstVerse, lastVerse;
  String get label =>
      '$bookName $chapter${firstVerse == null ? '' : ':$firstVerse${lastVerse != null && lastVerse != firstVerse ? '–$lastVerse' : ''}'}';
}

// The supplied Bibles use OSIS IDs; provider feeds use USFM IDs.
const scriptureDatabaseIds = <String, String>{
  'GEN': 'Gen',
  'EXO': 'Exod',
  'LEV': 'Lev',
  'NUM': 'Num',
  'DEU': 'Deut',
  'JOS': 'Josh',
  'JDG': 'Judg',
  'RUT': 'Ruth',
  '1SA': '1Sam',
  '2SA': '2Sam',
  '1KI': '1Kgs',
  '2KI': '2Kgs',
  '1CH': '1Chr',
  '2CH': '2Chr',
  'EZR': 'Ezra',
  'NEH': 'Neh',
  'EST': 'Esth',
  'JOB': 'Job',
  'PSA': 'Ps',
  'PRO': 'Prov',
  'ECC': 'Eccl',
  'SNG': 'Song',
  'ISA': 'Isa',
  'JER': 'Jer',
  'LAM': 'Lam',
  'EZK': 'Ezek',
  'DAN': 'Dan',
  'HOS': 'Hos',
  'JOL': 'Joel',
  'AMO': 'Amos',
  'OBA': 'Obad',
  'JON': 'Jonah',
  'MIC': 'Mic',
  'NAM': 'Nah',
  'HAB': 'Hab',
  'ZEP': 'Zeph',
  'HAG': 'Hag',
  'ZEC': 'Zech',
  'MAL': 'Mal',
  'MAT': 'Matt',
  'MRK': 'Mark',
  'LUK': 'Luke',
  'JHN': 'John',
  'ACT': 'Acts',
  'ROM': 'Rom',
  '1CO': '1Cor',
  '2CO': '2Cor',
  'GAL': 'Gal',
  'EPH': 'Eph',
  'PHP': 'Phil',
  'COL': 'Col',
  '1TH': '1Thess',
  '2TH': '2Thess',
  '1TI': '1Tim',
  '2TI': '2Tim',
  'TIT': 'Titus',
  'PHM': 'Phlm',
  'HEB': 'Heb',
  'JAS': 'Jas',
  '1PE': '1Pet',
  '2PE': '2Pet',
  '1JN': '1John',
  '2JN': '2John',
  '3JN': '3John',
  'JUD': 'Jude',
  'REV': 'Rev',
};

// USFM IDs with traditional names used in the four supported lesson feeds.
const scriptureBooks = <String, List<String>>{
  'GEN': ['Genesis', 'Genèse', 'Itangiriro', 'Mwanzo'],
  'EXO': ['Exodus', 'Exode', 'Kuva', 'Kutoka', 'Exod', 'Ex', 'Kut', 'Kuv'],
  'LEV': ['Leviticus', 'Lévitique', 'Abalewi', 'Mambo ya Walawi'],
  'NUM': ['Numbers', 'Nombres', 'Kubara', 'Hesabu'],
  'DEU': [
    'Deuteronomy',
    'Deutéronome',
    'Gutegeka kwa Kabiri',
    'Kumbukumbu la Torati',
  ],
  'JOS': ['Joshua', 'Josué', 'Yosuwa'],
  'JDG': ['Judges', 'Juges', 'Abacamanza', 'Waamuzi'],
  'RUT': ['Ruth', 'Rusi'],
  '1SA': ['1 Samuel', '1 Samweli'],
  '2SA': ['2 Samuel', '2 Samweli'],
  '1KI': ['1 Kings', '1 Rois', '1 Abami', '1 Wafalme'],
  '2KI': ['2 Kings', '2 Rois', '2 Abami', '2 Wafalme'],
  '1CH': ['1 Chronicles', '1 Chroniques', '1 Ngoma', '1 Mambo ya Nyakati'],
  '2CH': ['2 Chronicles', '2 Chroniques', '2 Ngoma', '2 Mambo ya Nyakati'],
  'EZR': ['Ezra', 'Esdras'],
  'NEH': ['Nehemiah', 'Néhémie', 'Nehemiya'],
  'EST': ['Esther', 'Esiteri', 'Esta'],
  'JOB': ['Job', 'Yobu', 'Ayubu'],
  'PSA': ['Psalms', 'Psalm', 'Psaumes', 'Zaburi'],
  'PRO': ['Proverbs', 'Proverbes', 'Imigani', 'Mithali'],
  'ECC': ['Ecclesiastes', 'Ecclésiaste', 'Umubwiriza', 'Mhubiri'],
  'SNG': [
    'Song of Solomon',
    'Song of Songs',
    'Cantique des Cantiques',
    'Indirimbo',
    'Wimbo Ulio Bora',
  ],
  'ISA': ['Isaiah', 'Ésaïe', 'Esaïe', 'Yesaya', 'Isaya'],
  'JER': ['Jeremiah', 'Jérémie', 'Yeremiya'],
  'LAM': ['Lamentations', 'Amaganya', 'Maombolezo'],
  'EZK': ['Ezekiel', 'Ézéchiel', 'Ezekiyeli', 'Ezekieli'],
  'DAN': ['Daniel', 'Daniyeli', 'Danyeli'],
  'HOS': ['Hosea', 'Osée', 'Hoseya'],
  'JOL': ['Joel', 'Joël', 'Yoweli', 'Yoeli'],
  'AMO': ['Amos', 'Amosi'],
  'OBA': ['Obadiah', 'Abdias', 'Obadiya', 'Obadia'],
  'JON': ['Jonah', 'Jonas', 'Yona'],
  'MIC': ['Micah', 'Michée', 'Mika'],
  'NAM': ['Nahum', 'Nahumu'],
  'HAB': ['Habakkuk', 'Habacuc', 'Habakuki'],
  'ZEP': ['Zephaniah', 'Sophonie', 'Zefaniya', 'Sefania'],
  'HAG': ['Haggai', 'Aggée', 'Hagayi', 'Hagai'],
  'ZEC': ['Zechariah', 'Zacharie', 'Zekariya', 'Zekaria'],
  'MAL': ['Malachi', 'Malachie', 'Malaki'],
  'MAT': ['Matthew', 'Matthieu', 'Matayo', 'Mathayo'],
  'MRK': ['Mark', 'Marc', 'Mariko', 'Marko'],
  'LUK': ['Luke', 'Luc', 'Luka'],
  'JHN': ['John', 'Jean', 'Yohana'],
  'ACT': ['Acts', 'Actes', 'Ibyakozwe', 'Matendo'],
  'ROM': ['Romans', 'Romains', 'Abaroma', 'Warumi'],
  '1CO': ['1 Corinthians', '1 Corinthiens', '1 Abakorinto', '1 Wakorintho'],
  '2CO': ['2 Corinthians', '2 Corinthiens', '2 Abakorinto', '2 Wakorintho'],
  'GAL': ['Galatians', 'Galates', 'Abagalatiya', 'Wagalatia'],
  'EPH': ['Ephesians', 'Éphésiens', 'Ephésiens', 'Abefeso', 'Waefeso'],
  'PHP': ['Philippians', 'Philippiens', 'Abafilipi', 'Wafilipi'],
  'COL': ['Colossians', 'Colossiens', 'Abakolosayi', 'Wakolosai'],
  '1TH': [
    '1 Thessalonians',
    '1 Thessaloniciens',
    '1 Abatesalonike',
    '1 Wathesalonike',
  ],
  '2TH': [
    '2 Thessalonians',
    '2 Thessaloniciens',
    '2 Abatesalonike',
    '2 Wathesalonike',
  ],
  '1TI': ['1 Timothy', '1 Timothée', '1 Timoteyo', '1 Timotheo'],
  '2TI': ['2 Timothy', '2 Timothée', '2 Timoteyo', '2 Timotheo'],
  'TIT': ['Titus', 'Tite', 'Tito'],
  'PHM': ['Philemon', 'Philémon', 'Filemoni'],
  'HEB': ['Hebrews', 'Hébreux', 'Abaheburayo', 'Waebrania'],
  'JAS': ['James', 'Jacques', 'Yakobo'],
  '1PE': ['1 Peter', '1 Pierre', '1 Petero', '1 Petro'],
  '2PE': ['2 Peter', '2 Pierre', '2 Petero', '2 Petro'],
  '1JN': ['1 John', '1 Jean', '1 Yohana'],
  '2JN': ['2 John', '2 Jean', '2 Yohana'],
  '3JN': ['3 John', '3 Jean', '3 Yohana'],
  'JUD': ['Jude', 'Yuda'],
  'REV': ['Revelation', 'Revelations', 'Apocalypse', 'Ibyahishuwe', 'Ufunuo'],
};

// Abbreviations used by the published French and Kiswahili lesson feeds.
// Keep aliases separate from full names, which are also used to match API books.
const scriptureBookAbbreviations = <String, List<String>>{
  'GEN': ['Gn', 'Gen', 'Mwa'],
  'EXO': ['Kut'],
  'LEV': ['Lv', 'Le', 'Wal', 'Law'],
  'NUM': ['Nb', 'Hes'],
  'DEU': ['Dt', 'Kum', 'Kumb'],
  'JOS': ['Jos', 'Yos'],
  'JDG': ['Jg', 'Amu'],
  'RUT': ['Rt', 'Rut'],
  '1SA': ['1 S', '1 Sa', '1 Sam'],
  '2SA': ['2 S', '2 Sa', '2 Sam'],
  '1KI': ['1 R', '1 Waf'],
  '2KI': ['2 R', '2 Waf'],
  '1CH': ['1 Ch', '1 Chr', '1 Nyakati', '1 Nya'],
  '2CH': ['2 Ch', '2 Chr', '2 Nyakati', '2 Nya'],
  'EZR': ['Esd', 'Ezr'],
  'NEH': ['Ne', 'Neh'],
  'EST': ['Est'],
  'PSA': ['Ps', 'Zab'],
  'PRO': ['Pr', 'Mith', 'Mit'],
  'ECC': ['Qo', 'Ec', 'Mhu'],
  'SNG': ['Ct', 'Wim'],
  'ISA': ['Es', 'Is', 'Isa'],
  'JER': ['Jr', 'Jer', 'Yer'],
  'LAM': ['Lm', 'Lam', 'Omb'],
  'EZK': ['Ez', 'Eze', 'Ezek'],
  'DAN': ['Dn', 'Dan'],
  'HOS': ['Os', 'Hos'],
  'JOL': ['Jl', 'Yoe'],
  'AMO': ['Am', 'Amo'],
  'OBA': ['Ab', 'Ob'],
  'JON': ['Jon', 'Yon'],
  'MIC': ['Mi', 'Mic'],
  // “na” is also the Kiswahili conjunction before numbered books.
  'NAM': ['Nah'],
  'HAB': ['Ha', 'Hab'],
  'ZEP': ['So', 'Sef'],
  'HAG': ['Ag', 'Hag'],
  'ZEC': ['Za', 'Zek'],
  'MAL': ['Ml', 'Mal'],
  'MAT': ['Mt', 'Mat'],
  'MRK': ['Mc', 'Mk'],
  'LUK': ['Lc', 'Lk'],
  'JHN': ['Jn', 'Yoh'],
  'ACT': ['Ac', 'Act', 'Mdo'],
  'ROM': ['Rm', 'Rom', 'Rum'],
  '1CO': ['1 Co', '1 Cor', '1 Kor'],
  '2CO': ['2 Co', '2 Cor', '2 Kor'],
  'GAL': ['Ga', 'Gal'],
  'EPH': ['Ep', 'Eph', 'Efe'],
  'PHP': ['Ph', 'Phil', 'Flp'],
  'COL': ['Col', 'Kol'],
  '1TH': ['1 Th', '1 The', '1 Thes', '1 Wath'],
  '2TH': ['2 Th', '2 The', '2 Thes', '2 Wath'],
  '1TI': ['1 Tm', '1 Tim'],
  '2TI': ['2 Tm', '2 Tim'],
  'TIT': ['Tt', 'Tit'],
  'PHM': ['Phm', 'Flm'],
  'HEB': ['He', 'Heb', 'Ebr'],
  'JAS': ['Jc', 'Yak'],
  '1PE': ['1 P', '1 Pi', '1 Pet', '1 Petro'],
  '2PE': ['2 P', '2 Pi', '2 Pet', '2 Petro'],
  '1JN': ['1 Jn', '1 Yoh'],
  '2JN': ['2 Jn', '2 Yoh'],
  '3JN': ['3 Jn', '3 Yoh'],
  'JUD': ['Jd', 'Yud'],
  'REV': ['Ap', 'Ufu'],
};

// Compile once: lesson rendering and link taps parse many references in a row.
final _scriptureBookAliases = <String, String>{
  for (final book in scriptureBooks.entries)
    for (final name in {
      ...book.value,
      ...?scriptureBookAbbreviations[book.key],
      book.key,
      scriptureDatabaseIds[book.key]!,
    })
      name.toLowerCase(): book.key,
};
final _scripturePattern = () {
  final names = _scriptureBookAliases.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final books = names
      .map((name) => RegExp.escape(name).replaceAll(' ', r'\s+'))
      .join('|');
  return RegExp(
    '(^|[\\s(;,])($books)\\.?\\s+(\\d{1,3})(?:\\s*:\\s*(\\d{1,3})(?:\\s*[-–—]\\s*(?:(\\d{1,3})\\s*:\\s*)?(\\d{1,3}))?)?',
    caseSensitive: false,
  );
}();

List<ScripturePassage> parseScriptureReferences(String value) {
  final input = value
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&#160;', ' ')
      .replaceAll('\u00a0', ' ')
      .replaceAll('\u202f', ' ')
      .replaceAll(RegExp('<[^>]+>'), ' ')
      .trim();
  final result = <ScripturePassage>[];
  for (final m in _scripturePattern.allMatches(input)) {
    final name = m[2]!;
    final book =
        _scriptureBookAliases[name.toLowerCase().replaceAll(
          RegExp(r'\s+'),
          ' ',
        )]!;
    final chapter = int.parse(m[3]!);
    final first = int.tryParse(m[4] ?? '');
    final endChapter = int.tryParse(m[5] ?? '') ?? chapter;
    final last = int.tryParse(m[6] ?? '') ?? first;
    if (chapter < 1 ||
        endChapter < chapter ||
        endChapter > 200 ||
        (first != null && first < 1) ||
        (last != null && last < 1) ||
        (endChapter == chapter &&
            first != null &&
            last != null &&
            last < first)) {
      continue;
    }
    for (var c = chapter; c <= endChapter; c++) {
      result.add(
        ScripturePassage(
          book,
          name,
          c,
          c == chapter ? first : 1,
          c == endChapter ? last : null,
        ),
      );
    }
    // Disjoint verse groups share the preceding book and chapter.
    var tail = input.substring(m.end);
    while (first != null) {
      final extra = RegExp(
        r'^\s*,\s*(\d{1,3})(?:\s*[-–—]\s*(\d{1,3}))?(?=\s*(?:$|[,;.)]|(?:and|et|na)\b))',
      ).firstMatch(tail);
      if (extra == null) break;
      result.add(
        ScripturePassage(
          book,
          name,
          endChapter,
          int.parse(extra[1]!),
          int.parse(extra[2] ?? extra[1]!),
        ),
      );
      tail = tail.substring(extra.end);
    }
  }
  return result;
}

Map<String, String> scriptureAnchorLabels(String html) => {
  for (final match in RegExp(
    r'<a\s[^>]*href="([^"]+)"[^>]*>([\s\S]*?)</a>',
    caseSensitive: false,
  ).allMatches(html))
    match[1]!.replaceAll('&amp;', '&'): match[2]!,
};

String _prepareScriptureAnchors(String html) => html.replaceAllMapped(
  RegExp(r'<a\s[^>]*href="[^"]*"[^>]*>([\s\S]*?)</a>', caseSensitive: false),
  (match) {
    final label = match[1]!;
    if (parseScriptureReferences(label).isEmpty) return match[0]!;
    final reference = label
        .replaceAll(RegExp('<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .trim();
    return '<a href="rcasda://bible?reference=${Uri.encodeComponent(reference)}">$label</a>';
  },
);

List<({int start, int end, String label})> scriptureTextMatches(String text) {
  final matches = <({int start, int end, String label})>[];
  for (final match in _scripturePattern.allMatches(text)) {
    final start = match.start + match[1]!.length;
    var end = match.end;
    if (match[4] != null) {
      while (true) {
        final extra = RegExp(
          r'^\s*,\s*\d{1,3}(?:\s*[-–—]\s*\d{1,3})?(?=\s*(?:$|[,;.)]|(?:and|et|na)\b))',
        ).firstMatch(text.substring(end));
        if (extra == null) break;
        end += extra.end;
      }
    }
    final label = text.substring(start, end);
    if (parseScriptureReferences(label).isNotEmpty) {
      matches.add((start: start, end: end, label: label));
    }
  }
  return matches;
}

String prepareScriptureHtml(String html) {
  final anchors = _prepareScriptureAnchors(html);
  // Match complete anchors before ordinary text nodes to avoid nested links.
  return anchors.replaceAllMapped(
    RegExp(r'<a\b[^>]*>[\s\S]*?</a>|<[^>]+>|[^<]+', caseSensitive: false),
    (node) {
      final text = node[0]!;
      if (text.startsWith('<')) return text;
      final matches = scriptureTextMatches(text);
      var output = '', offset = 0;
      for (final match in matches) {
        output += text.substring(offset, match.start);
        output +=
            '<a href="rcasda://bible?reference=${Uri.encodeComponent(match.label)}">${match.label}</a>';
        offset = match.end;
      }
      return output + text.substring(offset);
    },
  );
}

/// Strict, complete input validation for manually entered lookup references.
/// Lesson links use the tolerant parser above because they may contain prose.
List<ScripturePassage> parseLookupReferences(String input) {
  final value = input.trim();
  final match = _scripturePattern.firstMatch(value);
  if (match == null || match.start != 0 || match[1] != '') {
    throw const FormatException('Invalid reference');
  }
  final suffix = value.substring(match.end);
  if (suffix.isNotEmpty &&
      (match[4] == null ||
          !RegExp(
            r'^(\s*,\s*\d{1,3}(?:\s*[-–—]\s*\d{1,3})?)*\s*$',
          ).hasMatch(suffix))) {
    throw const FormatException('Invalid reference');
  }
  final result = parseScriptureReferences(value);
  if (result.isEmpty ||
      result.any(
        (r) =>
            (r.firstVerse != null && r.firstVerse! < 1) ||
            (r.lastVerse != null &&
                r.firstVerse != null &&
                r.lastVerse! < r.firstVerse!),
      )) {
    throw const FormatException('Invalid verse range');
  }
  return result;
}
