import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/home.dart';
import 'package:rca_sda_mobile/ui/sabbath_welcome.dart';
import 'package:rca_sda_mobile/ui/common.dart';

void main() {
  testWidgets(
    'scrolling preserves verse, sunset and Happy Sabbath photo state',
    (tester) async {
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'town': 'kigali',
      });
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      final requests = <String, int>{};
      final now = DateTime.now();
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          final key =
              request.url.queryParameters['resource'] ?? request.url.path;
          requests.update(key, (n) => n + 1, ifAbsent: () => 1);
          return http.Response(
            jsonEncode(switch (key) {
              'verse' => {
                'verse': {
                  'text': 'Published daily verse',
                  'bookName': 'John',
                  'chapter': 3,
                  'verse': 16,
                },
              },
              '/api/sunset' => {
                'begins': now
                    .subtract(const Duration(hours: 1))
                    .toIso8601String(),
                'ends': now.add(const Duration(hours: 1)).toIso8601String(),
              },
              _ => {'images': []},
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(state: state, onSelect: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final photoState = tester.state(find.byType(SabbathPhoto));
      final scroll = find.byType(SingleChildScrollView).first;
      for (var i = 0; i < 3; i++) {
        await tester.drag(scroll, const Offset(0, -1800));
        await tester.pumpAndSettle();
        await tester.drag(scroll, const Offset(0, 1800));
        await tester.pumpAndSettle();
      }
      expect(requests['verse'], 1);
      expect(requests['/api/sunset'], 1);
      expect(requests['/api/sabbath-background'], 1);
      expect(tester.state(find.byType(SabbathPhoto)), same(photoState));
      expect(find.text('Published daily verse'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  testWidgets(
    'remounting public content uses the cache without a loading frame',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      var requests = 0;
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((_) async {
          requests++;
          return http.Response('{"verse":{"text":"Verse"}}', 200);
        }),
      );
      Widget app() => MaterialApp(
        home: Scaffold(
          body: RequestView(
            state: state,
            cacheKey: 'verse',
            load: () => state.api.read('verse', 'en'),
            builder: (_) => const Text('Ready'),
          ),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app());
      expect(find.text('Ready'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(requests, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
}
