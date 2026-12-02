import 'package:flutter_test/flutter_test.dart';
import 'package:rca_sda_mobile/data/scripture_reference.dart';

void main() {
  for (final entry in {
    'fr': 'Ex 4:10-16; Lc 8:22-25; Jn 3:1-10; Ac 16:25-34; 1 Co 5:1-5; Lc 7:28',
    'sw':
        'Mdo. 4:10 - 16; Luka 8:22 — 25; Yohana 3:1-10; Matendo 16: 25 — 34; 1 Kor. 5:1-5; Luka 7:28',
  }.entries) {
    test('${entry.key} published abbreviated reading list stays in app', () {
      final rewritten = prepareScriptureHtml(
        '<a href="https://absg.adventist.org/">${entry.value}</a>',
      );
      final url = Uri.parse(scriptureAnchorLabels(rewritten).keys.single);
      expect(url.scheme, 'rcasda');
      final references = parseScriptureReferences(
        url.queryParameters['reference']!,
      );
      expect(references.map((p) => p.book), [
        entry.key == 'fr' ? 'EXO' : 'ACT',
        'LUK',
        'JHN',
        'ACT',
        '1CO',
        'LUK',
      ]);
      expect(references.map((p) => p.chapter), [4, 8, 3, 16, 5, 7]);
      expect(references.map((p) => p.firstVerse), [10, 22, 1, 25, 1, 28]);
      expect(references.map((p) => p.lastVerse), [16, 25, 10, 34, 5, 28]);
    });
  }
  test('French and Kiswahili numbered and shortened book names resolve', () {
    for (final entry in {
      'Jg': 'JDG',
      '2 Ch': '2CH',
      'Dt': 'DEU',
      'Mc': 'MRK',
      'Rm': 'ROM',
      'He': 'HEB',
      'Tt': 'TIT',
      'Jr': 'JER',
      '2 R': '2KI',
      'Ep': 'EPH',
      'Jl': 'JOL',
      '2 S': '2SA',
      'Yoh.': 'JHN',
      'Rum.': 'ROM',
      'Mt.': 'MAT',
      'Ebr.': 'HEB',
      'Yer.': 'JER',
      'Ufu.': 'REV',
      '1 Nyakati': '1CH',
      '2 Sam.': '2SA',
      'Efe.': 'EPH',
      '1 Kor.': '1CO',
    }.entries) {
      expect(
        parseScriptureReferences('${entry.key} 3:16').single.book,
        entry.value,
      );
    }
  });
  test('comma before a numbered book does not add an extra verse', () {
    final references = parseScriptureReferences(
      'Ac 6:1-7, 1 Co 5:1-5, 1 Co 7:10-16 et Tt 1:5',
    );
    expect(references.map((p) => p.book), ['ACT', '1CO', '1CO', 'TIT']);
    expect(references.map((p) => p.chapter), [6, 5, 7, 1]);
    expect(references.map((p) => p.lastVerse), [7, 5, 16, 5]);
  });
  test('Kiswahili conjunction before a numbered book is not Nahum', () {
    for (final label in [
      '1 Nyakati 29:29 na 2 Nyakati 9:29',
      '1 Mambo ya Nyakati 29:29 na 2 Mambo ya Nyakati 9:29',
    ]) {
      final references = parseScriptureReferences(label);
      expect(references.map((p) => p.book), ['1CH', '2CH']);
      expect(references.map((p) => p.chapter), [29, 9]);
      expect(references.map((p) => p.firstVerse), [29, 29]);
    }
  });
  test(
    'spaces and nonbreaking spaces preserve numbered books and verse ranges',
    () {
      final references = parseScriptureReferences(
        'Waamuzi 4:4-8; 2\u00a0Mambo ya Nyakati 20: 14 -17: Kutoka 12:1-3 na Kumbukumbu la Torati 1:9 — 16',
      );
      expect(references.map((p) => p.book), ['JDG', '2CH', 'EXO', 'DEU']);
      expect(references.map((p) => p.firstVerse), [4, 14, 1, 9]);
      expect(references.map((p) => p.lastVerse), [8, 17, 3, 16]);
    },
  );
  test('repeated publisher URLs preserve each anchor’s own passage', () {
    const source =
        '<a href="https://absg.adventist.org/">Exodus 2:11–15 and Exodus 3:1–3, 10–13</a><a href="https://absg.adventist.org/">Exod. 4:10–16</a>';
    final rewritten = prepareScriptureHtml(source);
    final labels = scriptureAnchorLabels(rewritten);
    expect(labels.length, 2);
    final passages = labels.keys
        .map(
          (url) => parseScriptureReferences(
            Uri.parse(url).queryParameters['reference']!,
          ),
        )
        .toList();
    expect(passages.first.map((p) => p.chapter), [2, 3, 3]);
    expect(passages.last.single.chapter, 4);
    expect(passages.last.single.firstVerse, 10);
  });
  for (final book in ['Exodus', 'Exode', 'Kuva', 'Kutoka']) {
    test('$book links retain disjoint verse ranges', () {
      final values = parseScriptureReferences('$book 3:1–3, 10–13');
      expect(values.map((v) => v.book), ['EXO', 'EXO']);
      expect(values.map((v) => v.firstVerse), [1, 10]);
      expect(values.map((v) => v.lastVerse), [3, 13]);
    });
  }
  test('numbered books do not also match the unnumbered gospel', () {
    final values = parseScriptureReferences('1 John 4:19 and John 3:16');
    expect(values.map((v) => v.book), ['1JN', 'JHN']);
  });
  test('cross-chapter references preserve their chapter boundaries', () {
    final values = parseScriptureReferences('Exodus 2:23–3:3');
    expect(values.map((v) => v.chapter), [2, 3]);
    expect(values.first.firstVerse, 23);
    expect(values.first.lastVerse, isNull);
    expect(values.last.firstVerse, 1);
    expect(values.last.lastVerse, 3);
  });
  test('non-scripture links remain ordinary links', () {
    expect(parseScriptureReferences('Read the official guide'), isEmpty);
  });
}
