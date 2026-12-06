import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';

import 'package:rca_sda_mobile/data/sabbath.dart';
import 'package:rca_sda_mobile/data/app_fonts.dart';
import 'package:rca_sda_mobile/ui/app_theme.dart';
import 'package:rca_sda_mobile/ui/sabbath_welcome.dart';
import 'package:rca_sda_mobile/ui/sunset_card.dart';

void main() {
  for (final legacy in [true, false]) {
    test(
      'reminders schedule unique windows with ${legacy ? 'the live legacy server' : 'future-week support'}',
      () async {
        SharedPreferences.setMockInitialValues({
          'language': 'en',
          'town': 'kigali',
          'sabbathReminders': true,
        });
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        MethodCall? scheduled;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(sabbathChannel, (call) async {
              if (call.method == 'schedule') scheduled = call;
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(sabbathChannel, null),
        );
        final state = await AppState.load();
        state.api.close();
        state.api = ApiClient(
          'https://example.org',
          client: MockClient((request) async {
            final week = legacy
                ? 0
                : int.parse(request.url.queryParameters['week']!);
            final start = DateTime.utc(
              2026,
              12,
              4,
              16,
            ).add(Duration(days: 7 * week));
            return http.Response(
              jsonEncode({
                'begins': start.toIso8601String(),
                'ends': start.add(const Duration(days: 1)).toIso8601String(),
              }),
              200,
            );
          }),
        );
        await scheduleSabbathReminders(state);
        final windows = (scheduled!.arguments as Map)['times'] as List;
        expect(windows.length, legacy ? 1 : 8);
        expect(
          windows.map((row) => (row as Map)['start']).toSet().length,
          windows.length,
        );
        expect(state.storage.getInt('sabbathReminderWindows'), windows.length);
        state.api.close();
        state.dispose();
      },
    );
  }

  for (final reduced in [false, true]) {
    testWidgets(
      'Sabbath text uses the chosen app font and ${reduced ? 'respects reduced motion' : 'enters gently in sequence'}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({
          'language': 'en',
          'town': 'kigali',
          'appFont': 'modern',
        });
        final state = (await tester.runAsync(AppState.load))!;
        state.api.close();
        final now = DateTime.now();
        state.api = ApiClient(
          'https://example.org',
          client: MockClient(
            (request) async => http.Response(
              jsonEncode(
                request.url.path == '/api/sabbath-background'
                    ? {'images': []}
                    : {
                        'begins': now
                            .subtract(const Duration(hours: 1))
                            .toIso8601String(),
                        'ends': now
                            .add(const Duration(hours: 20))
                            .toIso8601String(),
                      },
              ),
              200,
            ),
          ),
        );
        await tester.pumpWidget(
          ListenableBuilder(
            listenable: state,
            builder: (context, child) => MaterialApp(
              theme: appTheme('light', fontFamily: state.fontFamily),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: child!,
              ),
              home: SabbathWelcome(
                state: state,
                child: const Scaffold(body: Text('Normal app')),
              ),
            ),
          ),
        );
        for (
          var i = 0;
          i < 20 &&
              find
                  .byKey(const ValueKey('sabbath-title-motion'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        double opacity(String key) => tester
            .widget<FadeTransition>(
              find.descendant(
                of: find.byKey(ValueKey(key)),
                matching: find.byType(FadeTransition),
              ),
            )
            .opacity
            .value;
        if (reduced) {
          expect(opacity('sabbath-title-motion'), 1);
          expect(opacity('sabbath-message-motion'), 1);
          expect(opacity('sabbath-continue-motion'), 1);
        } else {
          expect(opacity('sabbath-title-motion'), lessThan(.1));
          await tester.pump(const Duration(milliseconds: 180));
          expect(
            opacity('sabbath-title-motion'),
            greaterThan(opacity('sabbath-message-motion')),
          );
          expect(opacity('sabbath-continue-motion'), 0);
        }
        await tester.pumpAndSettle();
        for (final font in appFonts) {
          await state.setAppFont(font.id);
          await tester.pumpAndSettle();
          for (final text in [
            'Happy Sabbath',
            'Take a moment to read, reflect and pray.',
            'Continue',
          ]) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.text(text),
                matching: find.byType(RichText),
              ),
            );
            expect(
              paragraph.text.style!.fontFamily,
              font.family ?? anyOf(isNull, 'Roboto'),
            );
          }
          expect(opacity('sabbath-title-motion'), 1);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  test(
    'Sabbath starts at sunset and ends at Saturday sunset, across timezones',
    () {
      final times = {
        'begins': '2026-12-04T17:56:00+02:00',
        'ends': '2026-12-05T17:57:00+02:00',
      };
      expect(isSabbath(times, DateTime.parse('2026-12-04T15:55:59Z')), false);
      expect(isSabbath(times, DateTime.parse('2026-12-04T15:56:00Z')), true);
      expect(isSabbath(times, DateTime.parse('2026-12-05T15:56:59Z')), true);
      expect(isSabbath(times, DateTime.parse('2026-12-05T15:57:00Z')), false);
    },
  );
  testWidgets('Sabbath welcome appears once and returns to the normal app', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'town': 'kigali',
    });
    final state = (await tester.runAsync(AppState.load))!;
    state.api.close();
    final now = DateTime.now();
    state.api = ApiClient(
      'https://example.org',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'begins': now.subtract(const Duration(hours: 1)).toIso8601String(),
            'ends': now.add(const Duration(hours: 20)).toIso8601String(),
          }),
          200,
        ),
      ),
    );
    Widget app() => MaterialApp(
      home: SabbathWelcome(
        state: state,
        child: const Scaffold(body: Text('Normal app')),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Happy Sabbath'), findsOneWidget);
    expect(tester.getSize(find.byType(SabbathPhoto)), const Size(390, 844));
    expect(tester.getTopLeft(find.byType(SabbathPhoto)), Offset.zero);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Normal app'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Happy Sabbath'), findsNothing);
    expect(find.text('Normal app'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
  });

  testWidgets(
    'home countdown becomes a full photo only during Sabbath and returns at sunset',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'town': 'kigali',
      });
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      var now = DateTime.parse('2026-12-04T15:55:00Z');
      final start = DateTime.parse('2026-12-04T15:56:00Z');
      final end = DateTime.parse('2026-12-05T15:57:00Z');
      var imageRequests = 0;
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          if (request.url.path == '/api/sabbath-background') {
            imageRequests++;
            return http.Response('{"images":[]}', 200);
          }
          final nextWeek = now.isBefore(end)
              ? Duration.zero
              : const Duration(days: 7);
          return http.Response(
            jsonEncode({
              'begins': start.add(nextWeek).toIso8601String(),
              'ends': end.add(nextWeek).toIso8601String(),
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SunsetCard(state: state, now: () => now),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sabbath begins'), findsOneWidget);
      expect(find.text('Happy Sabbath'), findsNothing);
      expect(imageRequests, 0);
      now = start;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Happy Sabbath'), findsOneWidget);
      expect(find.text('Sabbath begins'), findsNothing);
      expect(find.text('Sabbath ends'), findsNothing);
      expect(find.text('Sunset in Rwanda'), findsNothing);
      expect(
        tester.getRect(find.byType(SabbathPhoto)),
        tester.getRect(find.byKey(const ValueKey('sunset-panel'))),
      );
      expect(imageRequests, 1);
      now = end;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Happy Sabbath'), findsNothing);
      expect(find.text('Sabbath begins'), findsOneWidget);
      expect(find.text('Sabbath ends'), findsOneWidget);
      expect(imageRequests, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
    },
  );

  testWidgets(
    'outside Sabbath the app opens normally without a greeting or photo request',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'town': 'kigali',
      });
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      var imageRequests = 0;
      final now = DateTime.now();
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          if (request.url.path == '/api/sabbath-background') imageRequests++;
          return http.Response(
            jsonEncode({
              'begins': now.add(const Duration(days: 2)).toIso8601String(),
              'ends': now.add(const Duration(days: 3)).toIso8601String(),
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: SabbathWelcome(
            state: state,
            child: const Scaffold(body: Text('Normal app')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Normal app'), findsOneWidget);
      expect(find.text('Happy Sabbath'), findsNothing);
      expect(find.byType(SabbathPhoto), findsNothing);
      expect(imageRequests, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
    },
  );
}
