import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/bible_selection.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/lesson_reading.dart';
import 'package:rca_sda_mobile/ui/readers.dart';

void main() {
  Future<AppState> load() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    return AppState.load();
  }

  testWidgets(
    'lesson sections swipe both ways, stop at ends and reset for new reading',
    (tester) async {
      final state = (await tester.runAsync(load))!;
      const html =
          '<p>First words.</p><p>More first words.</p><blockquote>Reflection?</blockquote><p>Last words.</p>';
      Widget reading(String content) => MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [LessonReading(state: state, html: content)],
          ),
        ),
      );
      await tester.pumpWidget(reading(html));
      await tester.pumpAndSettle();
      final target = find.byType(LessonReading);
      Future<void> swipe(double x) async {
        await tester.drag(target, Offset(x, 0));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      expect(find.text('1 / 3'), findsOneWidget);
      await swipe(300);
      expect(find.text('1 / 3'), findsOneWidget);
      await swipe(-300);
      expect(
        find.text('2 / 3'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join('|'),
      );
      expect(find.text('Reflection?', findRichText: true), findsOneWidget);
      await swipe(-300);
      expect(find.text('3 / 3'), findsOneWidget);
      await swipe(-300);
      expect(find.text('3 / 3'), findsOneWidget);
      await swipe(300);
      expect(find.text('2 / 3'), findsOneWidget);
      await tester.pumpWidget(reading('<p>A different day.</p>'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
      await tester.pumpWidget(reading(html));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilterChip));
      await tester.pumpAndSettle();
      await swipe(-300);
      expect(find.text('Reflection?', findRichText: true), findsOneWidget);
      expect(find.text('Last words.', findRichText: true), findsOneWidget);
      expect(find.text('2 / 3'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  final translations = <Json>[
    for (final item in {
      'web': 'en',
      'kjv': 'en',
      'supplied-en': 'en',
      'supplied-fr': 'fr',
      'supplied-sw': 'sw',
      'bysb': 'rw',
    }.entries)
      {
        'id': item.key,
        'name': item.key,
        'languageCode': item.value,
        'verseCount': 31102,
        'bookCount': 66,
        'verificationStatus': 'VERIFIED',
      },
  ];
  test(
    'one complete Bible is selected per language without crossing languages',
    () {
      for (final item in {
        'en': 'kjv',
        'fr': 'supplied-fr',
        'sw': 'supplied-sw',
        'rw': 'bysb',
      }.entries) {
        expect(
          bibleForLanguage({'translations': translations}, item.key)?['id'],
          item.value,
        );
      }
      expect(
        bibleForLanguage({
          'translations': translations
              .where((e) => e['languageCode'] != 'fr')
              .toList(),
        }, 'fr'),
        isNull,
      );
      expect(
        bibleForLanguage({
          'translations': [
            {'id': 'supplied-rw-nt', 'languageCode': 'rw', 'verseCount': 5000},
            {'id': 'helloao-kin_ruf', 'languageCode': 'rw', 'verseCount': 5000},
            {
              'id': 'bysb',
              'languageCode': 'rw',
              'verseCount': 0,
              'verificationStatus': 'UNAVAILABLE',
            },
          ],
        }, 'rw'),
        isNull,
      );
    },
  );

  testWidgets('Bible opens books directly and follows the app language', (
    tester,
  ) async {
    final state = (await tester.runAsync(load))!;
    final requested = <String>[];
    state.api.close();
    state.api = ApiClient(
      'https://example.org',
      client: MockClient((request) async {
        final books = request.url.queryParameters['resource'] == 'books';
        final edition = request.url.queryParameters['translation'];
        if (books) requested.add(edition!);
        return http.Response(
          jsonEncode(
            books
                ? {
                    'books': [
                      {
                        'id': 'GEN',
                        'name': 'Genesis $edition',
                        'testament': 'OT',
                        'chapterCount': 50,
                      },
                    ],
                  }
                : {'translations': translations},
          ),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BiblePage(state: state)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Genesis kjv'), findsOneWidget);
    expect(requested, ['kjv']);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('web'), findsNothing);
    expect(find.text('supplied-en'), findsNothing);
    await state.setLanguage('fr');
    await tester.pumpAndSettle();
    expect(find.text('Genesis supplied-fr'), findsOneWidget);
    expect(requested, ['kjv', 'supplied-fr']);
    await tester.tap(find.text('Genesis supplied-fr'));
    await tester.pumpAndSettle();
    expect(find.text('50'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });
}
