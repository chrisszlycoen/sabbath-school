import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/publications.dart';

void main() {
  final book = <String, dynamic>{
    'id': 'kugana-yesu',
    'title': 'Kugana Yesu',
    'languageCode': 'rw',
    'pageCount': 10,
    'sourceSha256': 'fresh-edition',
    'contents': [
      {'title': 'Umutwe 1 — Urukundo Imana Ifitiy’ Abantu', 'page': 2},
      {'title': 'Umutwe 2 — Kwihana ........ 5', 'page': 8, 'pageLabel': '5'},
      {'title': 'Invalid destination', 'page': 20},
    ],
  };

  test(
    'contents retains the actual destination separately from the printed label',
    () {
      final chapters = publicationContents(book);
      expect(chapters.length, 2);
      expect(chapters.last['page'], 8);
      expect(chapters.last['pageLabel'], '5');
      expect(publicationChapterTitle(chapters.last), 'Umutwe 2 — Kwihana');
    },
  );

  for (final language in ['rw', 'en', 'fr', 'sw']) {
    testWidgets(
      '$language: swipe, chapter jump, page boundaries and saved position',
      (tester) async {
        SharedPreferences.setMockInitialValues({'language': language});
        final state = (await tester.runAsync(AppState.load))!;
        state.api.close();
        final pages = <int>[];
        state.api = ApiClient(
          'https://example.org',
          client: MockClient((request) async {
            final resource = request.url.queryParameters['resource'];
            if (resource == 'book') {
              return http.Response(
                jsonEncode({'book': book}),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            final page = int.parse(request.url.queryParameters['page']!);
            pages.add(page);
            return http.Response(
              jsonEncode({
                'book': book,
                'page': {
                  'number': page,
                  'paragraphs': ['Original published wording on page $page.'],
                  'image': false,
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: PublicationReader(
              state: state,
              bookId: 'kugana-yesu',
              initialPage: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Original published wording on page 1.',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(find.byTooltip(state.t('Contents')), findsOneWidget);
        await tester.drag(
          find.text(
            'Original published wording on page 1.',
            findRichText: true,
          ),
          const Offset(-250, 0),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Original published wording on page 2.',
            findRichText: true,
          ),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip(state.t('Contents')));
        await tester.pumpAndSettle();
        expect(find.text('Invalid destination'), findsNothing);
        await tester.enterText(find.byType(TextField), 'Kwihana');
        await tester.pumpAndSettle();
        expect(
          find.text('Umutwe 1 — Urukundo Imana Ifitiy’ Abantu'),
          findsNothing,
        );
        await tester.tap(find.text('Umutwe 2 — Kwihana'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Original published wording on page 8.',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Original published wording on page 5.',
            findRichText: true,
          ),
          findsNothing,
        );
        expect(state.storage.getInt(publicationProgressKey(book)), 8);
        await tester.drag(
          find.text(
            'Original published wording on page 8.',
            findRichText: true,
          ),
          const Offset(250, 0),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Original published wording on page 7.',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(pages.every((p) => p >= 1 && p <= 10), isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  testWidgets('details show complete long chapter titles without overflowing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'rw'});
    final state = (await tester.runAsync(AppState.load))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: PublicationContentsList(
              state: state,
              book: {
                ...book,
                'contents': [
                  {
                    'title':
                        'Igice cya 1 — ${List.filled(8, 'Umutwe muremure').join(' ')}',
                    'page': 2,
                  },
                ],
              },
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Umutwe muremure'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });

  testWidgets(
    'scanned pages show originals, swipe and keep zoomed panning on the same page',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'rw'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      final edition = {...book, 'format': 'scan'};
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          final page =
              int.tryParse(request.url.queryParameters['page'] ?? '') ?? 1;
          return http.Response(
            jsonEncode({
              'book': edition,
              if (request.url.queryParameters['resource'] == 'page')
                'page': {
                  'number': page,
                  'image': true,
                  'paragraphs': [
                    'Unreviewed recognized text must stay hidden.',
                  ],
                },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PublicationReader(state: state, bookId: 'scan'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Unreviewed recognized', findRichText: true),
        findsNothing,
      );
      var original = tester.widget<OriginalPublicationPage>(
        find.byType(OriginalPublicationPage),
      );
      expect(original.page, 1);
      await tester.drag(find.byType(InteractiveViewer), const Offset(-200, 0));
      await tester.pumpAndSettle();
      original = tester.widget<OriginalPublicationPage>(
        find.byType(OriginalPublicationPage),
      );
      expect(original.page, 2);
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      viewer.transformationController!.value = Matrix4.diagonal3Values(2, 2, 1);
      viewer.onInteractionUpdate!(ScaleUpdateDetails());
      await tester.drag(find.byType(InteractiveViewer), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OriginalPublicationPage>(
              find.byType(OriginalPublicationPage),
            )
            .page,
        2,
      );
      await tester.tap(find.byTooltip(state.t('Contents')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Umutwe 2 — Kwihana'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OriginalPublicationPage>(
              find.byType(OriginalPublicationPage),
            )
            .page,
        8,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  testWidgets('printed contents pages display readable links to actual pages', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'rw'});
    final state = (await tester.runAsync(AppState.load))!;
    state.api.close();
    final edition = {
      ...book,
      'contentsPages': [2],
      'contents': [
        {'title': 'Igice cya 1 — Urukundo', 'page': 4, 'tocPage': 2},
        {'title': 'Igice cya 2 — Kwizera', 'page': 8, 'tocPage': 2},
      ],
    };
    state.api = ApiClient(
      'https://example.org',
      client: MockClient((request) async {
        final page =
            int.tryParse(request.url.queryParameters['page'] ?? '') ?? 2;
        return http.Response(
          jsonEncode({
            'book': edition,
            if (request.url.queryParameters['resource'] == 'page')
              'page': {
                'number': page,
                'paragraphs': [
                  page == 2
                      ? 'Unformatted dot leaders .... 1 .... 5'
                      : 'Published page $page',
                ],
                'image': false,
              },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PublicationReader(
          state: state,
          bookId: 'kugana-yesu',
          initialPage: 2,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Unformatted dot leaders .... 1 .... 5', findRichText: true),
      findsNothing,
    );
    expect(find.text('Igice cya 2 — Kwizera'), findsOneWidget);
    await tester.tap(find.text('Igice cya 2 — Kwizera'));
    await tester.pumpAndSettle();
    expect(find.text('Published page 8', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });
}
