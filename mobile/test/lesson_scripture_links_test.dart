import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/readers.dart';
import 'package:rca_sda_mobile/ui/study.dart';
import 'package:rca_sda_mobile/ui/scripture_preview.dart';
import 'package:rca_sda_mobile/data/scripture_reference.dart';

void main() {
  for (final fixture in [
    (
      language: 'fr',
      label: 'Mc 16:15',
      choice: null,
      book: 'Mark',
      chapter: 16,
      first: 15,
      last: 15,
    ),
    (
      language: 'fr',
      label: 'Jg 4:4-8, 2 Ch 20:14-17, Ex 12:1-3 et Dt 1:9-16',
      choice: '2 Ch 20:14–17',
      book: '2Chr',
      chapter: 20,
      first: 14,
      last: 17,
    ),
    (
      language: 'sw',
      label: 'Rum. 3:24',
      choice: null,
      book: 'Rom',
      chapter: 3,
      first: 24,
      last: 24,
    ),
    (
      language: 'sw',
      label: '1 Nyakati 29:29 na 2 Nyakati 9:29',
      choice: '2 Nyakati 9:29',
      book: '2Chr',
      chapter: 9,
      first: 29,
      last: 29,
    ),
    (
      language: 'sw',
      label: 'Matendo 6:1-7; 1 Kor. 5:1-5; 1 Kor. 7:10-16 na Tito 1:5',
      choice: '1 Kor 5:1–5',
      book: '1Cor',
      chapter: 5,
      first: 1,
      last: 5,
    ),
  ]) {
    testWidgets('${fixture.language} rendered lesson link: ${fixture.label}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': fixture.language});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      final requests = <Uri>[];
      final edition = {
        'id': 'supplied-${fixture.language}',
        'languageCode': fixture.language,
        'name': 'Published edition',
        'verseCount': 31000,
        'verificationStatus': 'VERIFIED',
      };
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          requests.add(request.url);
          final resource = request.url.queryParameters['resource'];
          final data = request.url.path.endsWith('/current')
              ? {
                  'quarter': {'id': '2026-04'},
                  'lesson': {'id': '10', 'title': 'Published lesson'},
                  'todayDayId': '05',
                  'days': [
                    {'id': '05', 'label': 'Day 5'},
                  ],
                }
              : request.url.path.endsWith('/day')
              ? {
                  'title': 'Published day',
                  // Shared publisher URLs are exactly how the live feed links verses.
                  'contentHtml':
                      '<p><a href="https://absg.adventist.org/">${fixture.label}</a></p>',
                }
              : resource == 'catalog'
              ? {
                  'translations': [edition],
                }
              : resource == 'books'
              ? {
                  'books': [
                    for (final ref in parseScriptureReferences(fixture.label))
                      {
                        'id': scriptureDatabaseIds[ref.book],
                        'name': 'Published ${ref.book}',
                        'chapterCount': 150,
                      },
                  ],
                }
              : {
                  'translation': edition,
                  'bookName': 'Published book',
                  'chapterCount': 30,
                  'verses': [
                    for (var number = 1; number <= 30; number++)
                      {'number': number, 'text': 'Published verse $number.'},
                  ],
                };
          return http.Response(jsonEncode(data), 200);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StudyPage(state: state)),
        ),
      );
      await tester.pumpAndSettle();
      final link = find.text(fixture.label, findRichText: true);
      await tester.scrollUntilVisible(
        link,
        200,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.tapAt(tester.getTopLeft(link) + const Offset(12, 12));
      await tester.pumpAndSettle();
      final references = parseScriptureReferences(fixture.label);
      if (fixture.choice != null) {
        expect(find.byType(BibleReader), findsNothing);
        expect(find.byType(ScripturePreview), findsOneWidget);
        final chapters = requests
            .where((url) => url.queryParameters['resource'] == 'chapter')
            .toList();
        expect(
          chapters.length,
          references.map((r) => '${r.book}:${r.chapter}').toSet().length,
        );
        for (final ref in references) {
          expect(
            chapters.any(
              (url) =>
                  url.queryParameters['book'] ==
                      scriptureDatabaseIds[ref.book] &&
                  url.queryParameters['chapter'] == '${ref.chapter}',
            ),
            isTrue,
          );
        }
      } else {
        final reader = tester.widget<BibleReader>(find.byType(BibleReader));
        expect(reader.translation, edition['id']);
        expect(reader.book, fixture.book);
        expect(reader.chapter, fixture.chapter);
        expect(reader.firstVerse, fixture.first);
        expect(reader.lastVerse, fixture.last);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    });
  }
}
