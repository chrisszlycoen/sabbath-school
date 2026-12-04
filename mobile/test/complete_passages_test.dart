import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/scripture_reference.dart';
import 'package:rca_sda_mobile/data/scripture_passages.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final name in ['John', 'Jean', 'Yohana']) {
    test(
      '$name cross-chapter lookup and resolved text retain every verse',
      () async {
        final refs = parseLookupReferences('$name 3:35–4:2');
        expect(refs.map((r) => r.chapter), [3, 4]);
        final requests = <Uri>[];
        final api = ApiClient(
          'https://example.org',
          client: MockClient((request) async {
            requests.add(request.url);
            final chapter = request.url.queryParameters['chapter'];
            return http.Response(
              jsonEncode({
                'verses': [
                  for (final number
                      in chapter == '3' ? [34, 35, 36] : [1, 2, 3])
                    {'number': number, 'text': 'Published $chapter:$number'},
                ],
              }),
              200,
            );
          }),
        );
        final result = await readScripturePassages(api, 'en', 'test', [
          {'id': 'John', 'name': name, 'chapterCount': 21},
        ], refs);
        expect(result.map((p) => p['text']), [
          '35  Published 3:35\n36  Published 3:36',
          '1  Published 4:1\n2  Published 4:2',
        ]);
        expect(result.map((p) => p['firstVerse']), [35, 1]);
        expect(result.map((p) => p['lastVerse']), [36, 2]);
        expect(requests.length, 2);
        api.close();
      },
    );
  }
  test(
    'nonconsecutive groups reuse chapters without adding unselected verses',
    () async {
      var calls = 0;
      final api = ApiClient(
        'https://example.org',
        client: MockClient((_) async {
          calls++;
          return http.Response(
            jsonEncode({
              'verses': [
                for (var n = 1; n <= 10; n++) {'number': n, 'text': 'Verse $n'},
              ],
            }),
            200,
          );
        }),
      );
      final result = await readScripturePassages(api, 'rw', 'test', [
        {'id': 'John', 'name': 'Yohana', 'chapterCount': 21},
      ], parseLookupReferences('Yohana 3:1–2, 5, 8–9'));
      expect(result.map((p) => p['firstVerse']), [1, 5, 8]);
      expect(result.map((p) => p['lastVerse']), [2, 5, 9]);
      expect(result[1]['text'], '5  Verse 5');
      expect(calls, 1);
      api.close();
    },
  );
  test(
    'missing middle verses fail instead of returning incomplete passages',
    () async {
      final api = ApiClient(
        'https://example.org',
        client: MockClient(
          (_) async => http.Response(
            '{"verses":[{"number":1,"text":"One"},{"number":3,"text":"Three"}]}',
            200,
          ),
        ),
      );
      await expectLater(
        readScripturePassages(api, 'en', 'test', [
          {'id': 'John', 'name': 'John', 'chapterCount': 21},
        ], parseLookupReferences('John 3:1-3')),
        throwsA(isA<ApiFailure>()),
      );
      api.close();
    },
  );
  test(
    'book language, hymn rule, layout and complete notebook sources survive reload',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'fr'});
      final state = await AppState.load();
      for (final pair in {
        'en': 'en',
        'fr': 'en',
        'rw': 'rw',
        'sw': 'rw',
      }.entries) {
        await state.setLanguage(pair.key);
        expect(state.hymnLanguage, pair.value);
      }
      expect(state.publicationGrid, isTrue);
      await state.setPublicationGrid(false);
      const quote = 'Full verse one.\nFull verse two.';
      await state.saveNotebook({
        'id': 'test',
        'blocks': [
          {
            'quote': quote,
            'source': {
              'kind': 'verse',
              'translation': 'test',
              'book': 'John',
              'chapter': 3,
              'firstVerse': 16,
              'lastVerse': 17,
              'text': quote,
            },
          },
        ],
      });
      final restored = await AppState.load();
      expect(restored.language, 'sw');
      expect(restored.publicationGrid, isFalse);
      final block = records(restored.notebooks.single['blocks']).single;
      expect(block['quote'], quote);
      expect(block['source']['lastVerse'], 17);
      expect(block['source']['text'], quote);
      state.api.close();
      restored.api.close();
    },
  );
}
