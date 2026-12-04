import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/app.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppState> load({String language = 'rw'}) async {
    SharedPreferences.setMockInitialValues({
      'language': language,
      'sourceNoticeSeen:v1': true,
    });
    final state = await AppState.load();
    state.api.close();
    state.api = ApiClient(
      'https://example.org/rcasda',
      client: MockClient((request) async {
        final resource = request.url.queryParameters['resource'];
        final data = resource == 'verse'
            ? {'verse': null}
            : {'translations': [], 'collections': [], 'plans': []};
        return http.Response(
          jsonEncode(data),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    return state;
  }

  test(
    'server URLs retain the VPS path prefix and encode search terms',
    () async {
      Uri? received;
      final api = ApiClient(
        'https://example.org/rcasda',
        client: MockClient((request) async {
          received = request.url;
          return http.Response('{}', 200);
        }),
      );
      await api.read('hymns', 'rw', {'q': 'Imana & amahoro'});
      expect(received!.path, '/rcasda/api/mobile/v1');
      expect(received!.queryParameters['q'], 'Imana & amahoro');
      expect(ApiClient.validServer('http://example.org'), isFalse);
      expect(
        ApiClient.validServer('https://name:password@example.org'),
        isFalse,
      );
      expect(ApiClient.validServer('https://example.org/rcasda'), isTrue);
      api.close();
    },
  );

  test(
    'catalogues share requests, refresh new content, and retry failed requests',
    () async {
      var now = DateTime(2026, 11, 29);
      var calls = 0;
      var fail = false;
      final api = ApiClient(
        'https://example.org/rcasda',
        now: () => now,
        client: MockClient((request) async {
          calls++;
          return http.Response(
            fail ? '{}' : '{"version":$calls}',
            fail ? 503 : 200,
          );
        }),
      );
      final first = api.catalogue('rw');
      expect(identical(first, api.catalogue('rw')), isTrue);
      expect((await first)['version'], 1);
      now = now.add(const Duration(minutes: 5));
      expect((await api.catalogue('rw'))['version'], 2);
      fail = true;
      await expectLater(api.catalogue('fr'), throwsA(isA<ApiFailure>()));
      fail = false;
      expect((await api.catalogue('fr'))['version'], 4);
      api.close();
    },
  );

  test(
    'bookmarks, personal notes and reading progress survive restart',
    () async {
      final state = await load();
      await state.toggleSaved({
        'id': 'verse:kjv:John:3:16',
        'kind': 'verse',
        'title': 'John 3:16',
      });
      await state.saveNote('verse:kjv:John:3:16', 'Amahoro');
      await state.toggleDay('plan:psalms:1');
      await state.setSize(30);
      await state.setLanguage('sw');
      final restored = await AppState.load();
      expect(restored.saved.single['note'], 'Amahoro');
      expect(restored.completed, contains('plan:psalms:1'));
      expect(restored.readerSize, 30);
      expect(restored.language, 'sw');
      state.api.close();
      restored.api.close();
    },
  );

  for (final locale in languageNames.keys) {
    testWidgets(
      '$locale navigation and settings work on a small screen with large text',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.4;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final state = (await tester.runAsync(() => load(language: locale)))!;
        await tester.pumpWidget(RcaApp(state: state));
        await tester.pumpAndSettle();
        expect(find.text(state.t('A little time with God.')), findsOneWidget);
        await tester.tap(find.byIcon(Icons.bookmarks_outlined));
        await tester.pumpAndSettle();
        expect(find.text(state.t('Your library')), findsOneWidget);
        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(state.t('Reading preferences')),
          150,
        );
        expect(find.text(state.t('Reading preferences')), findsOneWidget);
        expect(tester.takeException(), isNull);
        state.api.close();
      },
    );
  }
}
