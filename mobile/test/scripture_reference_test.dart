import 'package:flutter_test/flutter_test.dart';
import 'package:rca_sda_mobile/data/scripture_reference.dart';

void main() {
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
