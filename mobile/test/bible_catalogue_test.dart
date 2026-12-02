import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/readers.dart';

void main() {
  Future<AppState> load(String language, List<Json> Function() editions) async {
    SharedPreferences.setMockInitialValues({'language': language});
    final state = await AppState.load();
    state.api.close();
    state.api = ApiClient(
      'https://example.org/rcasda',
      client: MockClient(
        (request) async => http.Response(
          jsonEncode(
            request.url.queryParameters['resource'] == 'books'
                ? {'books': []}
                : {'translations': editions()},
          ),
          200,
        ),
      ),
    );
    return state;
  }

  Future<void> open(WidgetTester tester, AppState state) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(state.api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BiblePage(state: state)),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final language in languageNames.keys) {
    testWidgets('$language: an empty catalogue explains how to continue', (
      tester,
    ) async {
      final state = (await tester.runAsync(() => load(language, () => [])))!;
      await open(tester, state);
      expect(
        find.text(
          state.t(
            'No Bible edition is available in this language yet. Choose another language or refresh.',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(state.t('Try again')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('unavailable editions do not appear as selectable Bible choices', (
    tester,
  ) async {
    final state = (await tester.runAsync(
      () => load(
        'en',
        () => [
          {
            'id': 'kin',
            'name': 'Bibiliya Yera',
            'languageCode': 'en',
            'verseCount': 0,
            'verificationStatus': 'UNAVAILABLE',
            'availabilityNote': 'The supplied text is being loaded.',
          },
        ],
      ),
    ))!;
    await open(tester, state);
    expect(find.text('Bibiliya Yera'), findsNothing);
    expect(find.byType(BooksPage), findsNothing);
    expect(
      find.text(
        'No Bible edition is available in this language yet. Choose another language or refresh.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'refresh fetches restored editions before the catalogue cache expires',
    (tester) async {
      var requests = 0;
      final state = (await tester.runAsync(
        () => load('en', () {
          requests++;
          return requests == 1
              ? []
              : [
                  {
                    'id': 'kjv',
                    'name': 'King James Version',
                    'language': 'English',
                    'languageCode': 'en',
                    'verseCount': 31102,
                    'bookCount': 66,
                    'verificationStatus': 'VERIFIED',
                  },
                ];
        }),
      ))!;
      await open(tester, state);
      expect(requests, 1);
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      expect(requests, 2);
      expect(find.text('King James Version'), findsOneWidget);
      expect(
        find.text(
          'No Bible edition is available in this language yet. Choose another language or refresh.',
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
