import 'package:flutter_test/flutter_test.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/hymn_slides.dart';

Json verse(String text) => {'kind': 'verse', 'text': text};
Json chorus(String text) => {'kind': 'chorus', 'text': text};

void main() {
  for (final labels in [
    ['Ibice 1, 2, 3: first refrain', 'Igice 4: final refrain'],
    ['1, 2,3: first refrain', '4: final refrain'],
    ['Verses 1–3: first refrain', 'Verse 4: final refrain'],
  ]) {
    test('printed chorus scope is respected: ${labels.first}', () {
      final first = chorus(labels.first);
      final last = chorus(labels.last);
      final slides = hymnSlides([
        verse('One'),
        first,
        verse('Two'),
        verse('Three'),
        verse('Four'),
        last,
      ]);
      expect(slides.map((s) => s['text']), [
        'One',
        labels.first,
        'Two',
        labels.first,
        'Three',
        labels.first,
        'Four',
        labels.last,
      ]);
      expect(slides.where((s) => !isRefrain(s)).map((s) => s['verseNumber']), [
        1,
        2,
        3,
        4,
      ]);
      expect(slides.where((s) => identical(s, last)).length, 1);
    });
  }

  test(
    'a final chorus variant starts at its printed verse, as in Kinyarwanda 239',
    () {
      final slides = hymnSlides([
        verse('One'),
        chorus('Common refrain'),
        verse('Two'),
        verse('Three'),
        verse('Four'),
        verse('Five'),
        chorus('Final refrain'),
      ]);
      expect(slides.map((s) => s['text']), [
        'One',
        'Common refrain',
        'Two',
        'Common refrain',
        'Three',
        'Common refrain',
        'Four',
        'Common refrain',
        'Five',
        'Final refrain',
      ]);
    },
  );

  test(
    'different refrains directly following verses stay with those verses',
    () {
      final slides = hymnSlides([
        verse('One'),
        chorus('First refrain'),
        verse('Two'),
        chorus('Second refrain'),
      ]);
      expect(slides.map((s) => s['text']), [
        'One',
        'First refrain',
        'Two',
        'Second refrain',
      ]);
    },
  );

  test(
    'English 593 corrects imported block kinds without changing words or order',
    () {
      final source = [
        chorus('Verse one'),
        chorus('Refrain one'),
        chorus('Verse two'),
        verse('Refrain two'),
        verse('Verse three'),
        verse('Final refrain'),
      ];
      final slides = hymnSlides(
        source,
        collection: 'sda-hymnal-en',
        hymnNumber: 593,
      );
      expect(slides.map((s) => s['text']), source.map((s) => s['text']));
      expect(slides.map(isRefrain), [false, true, false, true, false, true]);
      expect(slides.where((s) => !isRefrain(s)).map((s) => s['verseNumber']), [
        1,
        2,
        3,
      ]);
      expect(
        source.first['kind'],
        'chorus',
      ); // Original content is never mutated.
    },
  );

  test(
    'an ambiguous leading group retains source order instead of guessed repetition',
    () {
      final source = [chorus('A'), chorus('B'), verse('One'), verse('Two')];
      expect(hymnSlides(source).map((s) => s['text']), [
        'A',
        'B',
        'One',
        'Two',
      ]);
    },
  );

  test(
    'single shared refrains and readings retain their existing sequence',
    () {
      expect(
        hymnSlides([
          verse('One'),
          chorus('Shared'),
          verse('Two'),
        ]).map((s) => s['text']),
        ['One', 'Shared', 'Two', 'Shared'],
      );
      expect(
        hymnSlides([
          verse('First reading block'),
          verse('Second reading block'),
        ]).map((s) => s['text']),
        ['First reading block', 'Second reading block'],
      );
    },
  );
}
