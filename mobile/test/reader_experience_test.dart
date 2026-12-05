import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/parser.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/app.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/bible_selection.dart';
import 'package:rca_sda_mobile/data/memory_verse.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/common.dart';
import 'package:rca_sda_mobile/ui/hymn_audio.dart';
import 'package:rca_sda_mobile/ui/library.dart';
import 'package:rca_sda_mobile/ui/readers.dart';
import 'package:rca_sda_mobile/ui/sources.dart';

const editions = [
  {
    'id': 'supplied-en',
    'name': 'English JSON',
    'languageCode': 'en',
    'verseCount': 31100,
    'bookCount': 66,
  },
  {
    'id': 'web',
    'name': 'World English Bible',
    'languageCode': 'en',
    'verseCount': 31100,
    'bookCount': 66,
  },
  {
    'id': 'kjv',
    'name': 'King James Version',
    'languageCode': 'en',
    'verseCount': 31102,
    'bookCount': 66,
  },
  {
    'id': 'kin',
    'name': 'Bibiliya Yera PDF',
    'languageCode': 'rw',
    'verseCount': 31141,
    'bookCount': 66,
  },
  {
    'id': 'bysb',
    'name': 'Bibiliya Yera · XML',
    'languageCode': 'rw',
    'verseCount': 31167,
    'bookCount': 66,
  },
  {
    'id': 'supplied-fr',
    'name': 'La Sainte Bible (JSON)',
    'languageCode': 'fr',
    'verseCount': 31100,
    'bookCount': 66,
  },
  {
    'id': 'supplied-sw',
    'name': 'Biblia.json',
    'languageCode': 'sw',
    'verseCount': 31100,
    'bookCount': 66,
  },
];

Future<AppState> load(String language, {List<Uri>? requests}) async {
  SharedPreferences.setMockInitialValues({
    // Layout tests start after the welcome; its timing has dedicated tests.
    'sabbathWelcome': '2026-12-04T16:00:00Z',
    'language': language,
    'sourceNoticeSeen:v1': true,
    'bibleEdition:$language': 'web',
  });
  final state = await AppState.load();
  state.api.close();
  state.server = 'https://example.org/rcasda';
  state.api = ApiClient(
    'https://example.org/rcasda',
    client: MockClient((request) async {
      requests?.add(request.url);
      final q = request.url.queryParameters;
      final edition =
          editions.where((e) => e['id'] == q['translation']).firstOrNull ??
          editions[2];
      final data = switch (q['resource']) {
        'catalog' => {'translations': editions, 'collections': [], 'plans': []},
        'books' => {
          'translation': edition,
          'books': [
            {
              'id': 'John',
              'name': 'John',
              'testament': 'NT',
              'chapterCount': 21,
            },
          ],
        },
        'hymn' => {
          'hymn': {
            'title': 'Hymn fixture',
            'stanzas': [
              {'kind': 'verse', 'text': 'Published lyric fixture'},
            ],
            'audioUrl': q['collection'] == 'sda-hymnal-en'
                ? '/api/hymn-audio/v1?number=${q['number']}'
                : null,
            'collection': {
              'hymnCount': 500,
              'verificationStatus': 'PENDING',
              'copyright': 'Source notice fixture',
            },
          },
        },
        'plan' => {
          'translation': edition,
          'plan': {'items': []},
        },
        'chapter' => {
          'translation': edition,
          'bookName': 'John',
          'chapterCount': 21,
          'verses': [
            {'number': 16, 'text': 'Saved passage fixture'},
          ],
        },
        'verse' => {'verse': null},
        _ => {'begins': '2026-12-04T16:00:00Z', 'ends': '2026-12-05T16:00:00Z'},
      };
      return http.Response(
        jsonEncode(data),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final language in languageNames.keys) {
    testWidgets(
      '$language opens one Bible directly, without format labels or edition choices',
      (tester) async {
        final requests = <Uri>[];
        final state = (await tester.runAsync(
          () => load(language, requests: requests),
        ))!;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: BiblePage(state: state)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('John'), findsOneWidget);
        expect(find.byType(ChoiceChip), findsNothing);
        expect(find.byType(SourceNote), findsNothing);
        expect(
          find.textContaining(
            RegExp(r'\b(?:XML|JSON|PDF)\b', caseSensitive: false),
          ),
          findsNothing,
        );
        final books = requests.singleWhere(
          (r) => r.queryParameters['resource'] == 'books',
        );
        expect(
          books.queryParameters['translation'],
          {
            'rw': 'bysb',
            'en': 'kjv',
            'fr': 'supplied-fr',
            'sw': 'supplied-sw',
          }[language],
        );
        await state.setLanguage(language == 'en' ? 'rw' : 'en');
        await tester.pumpAndSettle();
        expect(
          requests.last.queryParameters['translation'],
          language == 'en' ? 'bysb' : 'kjv',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  test(
    'Bible selection never crosses languages or restores an old foreign edition',
    () {
      expect(bibleForLanguage({'translations': editions}, 'en')!['id'], 'kjv');
      expect(
        bibleForLanguage({
          'translations': [editions[2]],
        }, 'rw'),
        isNull,
      );
      for (final title in [
        'Bibiliya Yera · XML',
        'La Sainte Bible (JSON)',
        'Biblia.json',
        'Bibiliya Yera - PDF',
      ]) {
        expect(
          cleanBibleName(title),
          isNot(matches(RegExp(r'\b(xml|json|pdf)\b', caseSensitive: false))),
        );
      }
    },
  );

  testWidgets('reading plans request the Bible in the current language', (
    tester,
  ) async {
    final requests = <Uri>[];
    final state = (await tester.runAsync(
      () => load('fr', requests: requests),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: PlanReader(state: state, slug: 'test', title: 'Plan'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      requests
          .singleWhere((r) => r.queryParameters['resource'] == 'plan')
          .queryParameters['translation'],
      'supplied-fr',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });

  testWidgets('saved Bible locations reopen in the active app language', (
    tester,
  ) async {
    final requests = <Uri>[];
    final state = (await tester.runAsync(
      () => load('fr', requests: requests),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openSaved(context, state, {
                'kind': 'verse',
                'translation': 'kjv',
                'book': 'John',
                'chapter': 3,
                'verse': 16,
                'bookName': 'John',
              }),
              child: const Text('Saved'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(
      requests
          .singleWhere((r) => r.queryParameters['resource'] == 'chapter')
          .queryParameters['translation'],
      'supplied-fr',
    );
    expect(find.byType(SourceNote), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });

  testWidgets(
    'Kinyarwanda and English lyrics use the correct shared recording, never equal-number guesses',
    (tester) async {
      final state = (await tester.runAsync(() => load('rw')))!;
      expect(state.hymnRecordings, hasLength(224));
      for (final pair in {
        1: 368,
        52: 334,
        143: 64,
        161: 456,
        197: 208,
        499: 249,
      }.entries) {
        expect(state.hymnRecording('sda-hymnal-rw', pair.key), pair.value);
      }
      expect(state.hymnRecording('sda-hymnal-rw', 2), isNull);
      expect(state.hymnRecording('sda-hymnal-en', 696), isNull);
      for (final item in [
        ('sda-hymnal-rw', 1, 368),
        ('sda-hymnal-en', 368, 368),
        ('sda-hymnal-rw', 2, null),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: HymnReader(
              key: ValueKey(item),
              state: state,
              collection: item.$1,
              hymnNumber: item.$2,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (item.$3 == null) {
          expect(find.byType(HymnAudio), findsNothing);
        } else {
          final audio = tester.widget<HymnAudio>(find.byType(HymnAudio));
          expect(
            audio.playback.url,
            'https://example.org/rcasda/api/hymn-audio/v1?number=${item.$3}',
          );
        }
        expect(find.byType(SourceNote), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      state.api.close();
      state.dispose();
    },
  );

  testWidgets(
    'speed can be chosen before playback and survives an app restart',
    (tester) async {
      final state = (await tester.runAsync(() => load('en')))!;
      final playback = HymnPlayback(
        'https://example.org/hymn.mp3',
        onSpeedChanged: state.setPlaybackSpeed,
      );
      addTearDown(playback.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HymnAudio(state: state, playback: playback),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Playback speed'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is CheckedPopupMenuItem<double> && w.value == .75,
        ),
      );
      await tester.pumpAndSettle();
      expect(state.playbackSpeed, .75);
      expect(find.text('0.75×'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      final restored = (await tester.runAsync(
        () => AppState.load(preferences: state.storage),
      ))!;
      expect(restored.playbackSpeed, .75);
      await restored.setPlaybackSpeed(9);
      expect(restored.playbackSpeed, .75);
      state.api.close();
      restored.api.close();
      state.dispose();
      restored.dispose();
    },
  );

  for (final language in languageNames.keys) {
    testWidgets(
      '$language starts without a licensing popup and source details remain in Privacy',
      (tester) async {
        final state = (await tester.runAsync(() => load(language)))!;
        await state.storage.remove('sourceNoticeSeen:v1');
        await tester.pumpWidget(RcaApp(state: state));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byIcon(Icons.privacy_tip_outlined),
          250,
          scrollable: find.byType(Scrollable).last,
        );
        await Scrollable.ensureVisible(
          tester.element(find.byIcon(Icons.privacy_tip_outlined)),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.privacy_tip_outlined));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.byType(ExpansionTile), 250);
        await Scrollable.ensureVisible(
          tester.element(find.byType(ExpansionTile)),
          alignment: .1,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ExpansionTile));
        await tester.pumpAndSettle();
        final sources = find.byWidgetPredicate(
          (widget) =>
              widget is ListTile &&
              widget.trailing is Icon &&
              widget.title is Text &&
              (widget.title as Text).data == state.t('Sources & licensing'),
        );
        await tester.scrollUntilVisible(sources, 200);
        await Scrollable.ensureVisible(tester.element(sources), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(sources);
        await tester.pumpAndSettle();
        expect(find.byType(SourcesPage), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  for (final label in [
    'ICYOKWIBUKWA',
    'ICYO KWIBUKWA',
    'Memory Text',
    'Memory Verse',
    'Verset à mémoriser',
    'Texte à retenir',
    'Fungu la Kukariri',
  ]) {
    test(
      '$label emphasizes the whole quoted passage while preserving words and links',
      () {
        final html =
            '<h3>$label:</h3><blockquote><p><em>Published memory verse fixture <a href="rcasda://bible?reference=John%203:16">John 3:16</a></em></p></blockquote><p>Normal lesson text.</p>';
        final result = emphasizeMemoryVerse(html);
        final parsed = parseFragment(result);
        expect(parsed.text, parseFragment(html).text);
        expect(
          parsed.querySelector('blockquote')!.attributes['style'],
          contains('font-weight:700'),
        );
        expect(
          parsed.querySelector('a')!.attributes['href'],
          'rcasda://bible?reference=John%203:16',
        );
        expect(parsed.querySelectorAll('p').last.attributes['style'], isNull);
        expect(emphasizeMemoryVerse(result), result);
      },
    );
  }

  testWidgets(
    'the memory verse renders in bold and regular lesson paragraphs keep normal weight',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HtmlWidget(
              emphasizeMemoryVerse(
                '<p>ICYOKWIBUKWA: <em>Memory verse fixture.</em></p><p>Regular lesson fixture.</p>',
              ),
              textStyle: const TextStyle(fontSize: 20),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final weights = <String, FontWeight?>{};
      void visit(InlineSpan span, TextStyle inherited) {
        if (span is! TextSpan) return;
        final style = inherited.merge(span.style);
        if (span.text?.contains('Memory verse fixture.') == true) {
          weights['memory'] = style.fontWeight;
        }
        if (span.text?.contains('Regular lesson fixture.') == true) {
          weights['regular'] = style.fontWeight;
        }
        for (final child in span.children ?? <InlineSpan>[]) {
          visit(child, style);
        }
      }

      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        visit(rich.text, const TextStyle());
      }
      expect(weights['memory'], FontWeight.w700);
      expect(weights['regular'], isNot(FontWeight.w700));
    },
  );
}
