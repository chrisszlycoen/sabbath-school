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
import 'package:rca_sda_mobile/ui/page_motion.dart';

void main() {
  Future<AppState> load() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    return AppState.load();
  }

  testWidgets(
    'lesson sections swipe both ways, stop at ends and reset for new reading',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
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
        await tester.drag(
          find.byType(PageView).evaluate().isEmpty
              ? target
              : find.byType(PageView),
          Offset(x, 0),
        );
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
      expect(find.byType(PageView), findsNothing);
      expect(find.text('Reflection?', findRichText: true), findsOneWidget);
      expect(find.text('Last words.', findRichText: true), findsOneWidget);
      expect(find.text('2 / 3'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  for (final reduced in [false, true]) {
    testWidgets('pages follow the finger with reduced motion=$reduced', (
      tester,
    ) async {
      final pages = PageController();
      var current = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  child: StatefulBuilder(
                    builder: (context, update) => ReadingPages(
                      controller: pages,
                      page: current,
                      onPageChanged: (value) => update(() => current = value),
                      children: [
                        for (var i = 0; i < 2; i++)
                          SizedBox(
                            key: ValueKey('page-$i'),
                            height: 150.0 + i * 120,
                            child: Text('Page $i'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(PageView)).height, 150);
      final viewport = tester.getRect(find.byType(PageView));
      final gesture = await tester.startGesture(viewport.center);
      await gesture.moveBy(const Offset(-18, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-130, 0));
      await tester.pump();
      final first = tester.getRect(find.byKey(const ValueKey('page-0')));
      final next = tester.getRect(find.byKey(const ValueKey('page-1')));
      expect(first.left, lessThan(viewport.left));
      expect(next.left, greaterThan(viewport.left));
      expect(next.left, lessThan(viewport.right));
      final fades = find.descendant(
        of: find.byType(PageFade),
        matching: find.byType(Opacity),
      );
      if (reduced) {
        expect(
          tester.widgetList<Opacity>(fades).every((o) => o.opacity == 1),
          isTrue,
        );
      } else {
        expect(
          tester
              .widgetList<Opacity>(fades)
              .every((o) => o.opacity < 1 && o.opacity > .45),
          isTrue,
        );
      }
      await gesture.moveBy(const Offset(-100, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(current, 1);
      expect(tester.getSize(find.byType(PageView)).height, 270);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      pages.dispose();
    });
  }

  testWidgets('changing reduced motion preserves the reading page and height', (
    tester,
  ) async {
    final reduced = ValueNotifier(false);
    final pages = PageController(initialPage: 1);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: reduced,
          builder: (context, disabled, _) => MediaQuery(
            data: MediaQueryData(disableAnimations: disabled),
            child: Scaffold(
              body: ListView(
                children: [
                  ReadingPages(
                    controller: pages,
                    page: 1,
                    onPageChanged: (_) {},
                    children: const [
                      SizedBox(height: 140),
                      SizedBox(height: 280),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final value in [true, false, true]) {
      reduced.value = value;
      await tester.pumpAndSettle();
      expect(pages.positions.length, 1);
      expect(pages.page, 1);
      expect(tester.getSize(find.byType(PageView)).height, 280);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    pages.dispose();
    reduced.dispose();
  });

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
