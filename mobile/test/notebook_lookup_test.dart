import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/scripture_reference.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/notebook.dart';
import 'package:rca_sda_mobile/ui/verse_lookup.dart';

void main() {
  for (final language in ['rw', 'en', 'fr', 'sw']) {
    testWidgets('$language passage lookup stays readable with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({'language': language});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      state.api = ApiClient(
        'https://example.org',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'verses': [
                {'number': 1, 'text': 'Published verse fixture'},
              ],
            }),
            200,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: VerseLookup(
            state: state,
            edition: const {'id': 'test'},
            books: const [
              {'id': 'Gen', 'name': 'Genesis', 'chapterCount': 50},
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(state.t('Verse group')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    });
  }

  TestWidgetsFlutterBinding.ensureInitialized();
  test('manual lookup rejects partial, reversed and invalid references', () {
    expect(
      parseLookupReferences('Yohana 3:16–18, 20').map((p) => p.firstVerse),
      [16, 20],
    );
    expect(parseLookupReferences('1 Abakorinto 13').single.chapter, 13);
    for (final input in [
      'John 3:18-16',
      'John 3:0',
      'John 3:16 oops',
      'Unknown 3:16',
      'John 3:16; garbage',
    ]) {
      expect(
        () => parseLookupReferences(input),
        throwsFormatException,
        reason: input,
      );
    }
  });
  test(
    'notebook dates, formatting and verse text survive restart and history expiry',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = await AppState.load();
      final note = {
        'id': 'n1',
        'title': '',
        'createdAt': '2026-12-02T09:00:00Z',
        'blocks': [
          {
            'heading': 'John 3:16',
            'quote': 'Published text fixture',
            'body': 'My sermon notes',
            'color': 2,
            'bold': true,
          },
        ],
      };
      await state.saveNotebook(note);
      await state.clearHistory();
      final reloaded = await AppState.load();
      expect(reloaded.notebooks.single, note);
      await reloaded.saveNotebook({...note, 'title': 'Hope'});
      expect(reloaded.notebooks.single['createdAt'], note['createdAt']);
      expect(reloaded.notebooks.single['title'], 'Hope');
      await reloaded.deleteNotebook('n1');
      expect((await AppState.load()).notebooks, isEmpty);
    },
  );
  testWidgets(
    'editor saves grouped verses, personal notes and default date title',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('Open notebook'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => NotebookEditor(
                      state: state,
                      passages: const [
                        {'label': 'John 3:16', 'text': 'Published fixture'},
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open notebook'));
      await tester.pumpAndSettle();
      expect(find.text('John 3:16'), findsOneWidget);
      expect(find.text('Published fixture'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Grace and hope');
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();
      expect(state.notebooks, hasLength(1));
      expect(state.notebooks.single['title'], '');
      expect(
        records(state.notebooks.single['blocks']).single['body'],
        'Grace and hope',
      );
      expect(find.text('Open notebook'), findsOneWidget);
    },
  );
  testWidgets(
    'batch lookup loads all passages, deduplicates chapters and saves only by choice',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      final requests = <String>[];
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          requests.add(
            '${request.url.queryParameters['book']}:${request.url.queryParameters['chapter']}',
          );
          return http.Response(
            jsonEncode({
              'verses': [
                for (var n = 1; n <= 20; n++)
                  {'number': n, 'text': 'Published verse $n'},
              ],
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: VerseLookup(
            state: state,
            edition: const {'id': 'test'},
            books: const [
              {'id': 'John', 'name': 'John', 'chapterCount': 21},
              {'id': 'Ps', 'name': 'Psalms', 'chapterCount': 150},
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verse group'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        'John 3:16–18, 20; Psalms 23:1–6',
      );
      await tester.ensureVisible(find.text('Search verse group'));
      await tester.tap(find.text('Search verse group'));
      await tester.pumpAndSettle();
      expect(requests.where((r) => r == 'John:3'), hasLength(1));
      expect(find.text('Save all to notebook'), findsOneWidget);
      expect(state.notebooks, isEmpty);
      await tester.ensureVisible(find.text('Save all to notebook'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save all to notebook'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New notebook entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();
      expect(records(state.notebooks.single['blocks']), hasLength(3));
      expect(
        records(state.notebooks.single['blocks']).map((b) => b['heading']),
        ['John 3:16–18', 'John 3:20', 'Psalms 23:1–6'],
      );
      state.api.close();
    },
  );
}
