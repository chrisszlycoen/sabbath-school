import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/city_catalogue.dart';
import 'package:rca_sda_mobile/data/sabbath.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/sunset_card.dart';
import 'package:rca_sda_mobile/ui/city_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'offline city search covers accents, countries and retained Rwanda choices',
    () async {
      final cities = await CityCatalogue.load();
      expect(
        cities.search('Paris France').any((c) => c.id == 'gn-2988507'),
        isTrue,
      );
      expect(
        cities.search('Montreal Canada').any((c) => c.name == 'Montréal'),
        isTrue,
      );
      expect(cities.byId['kigali']!.country, 'Rwanda');
      expect(cities.byId['gn-5128581']!.timeZone, 'America/New_York');
    },
  );
  test(
    'display retains city clock and non-hour offsets, while Sabbath uses instants',
    () {
      final clock = sunsetCityClock('2026-12-11T17:45:00+05:45')!;
      expect(clock.hour, 17);
      expect(clock.minute, 45);
      expect(
        isSabbath({
          'begins': '2026-12-11T17:45:00+05:45',
          'ends': '2026-12-12T17:45:00+05:45',
        }, DateTime.parse('2026-12-11T12:00:00Z')),
        isTrue,
      );
    },
  );
  testWidgets(
    'fresh installations ask for a city without making a Kigali request',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      var requests = 0;
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((_) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SunsetCard(state: state)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Choose your city to see local Sabbath times.'),
        findsOneWidget,
      );
      expect(find.text('Kigali'), findsNothing);
      expect(requests, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
  testWidgets(
    'international city shows its own local clock without Rwanda offset',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'town': 'gn-2988507',
      });
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          expect(request.url.queryParameters['town'], 'gn-2988507');
          return http.Response(
            jsonEncode({
              'begins': '2026-12-11T16:52:00+01:00',
              'ends': '2026-12-12T16:53:00+01:00',
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SunsetCard(
                state: state,
                now: () => DateTime.parse('2026-12-06T12:00:00Z'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Paris'), findsOneWidget);
      expect(find.text('16:52'), findsOneWidget);
      expect(find.text('16:53'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
  testWidgets('city picker saves the chosen international city', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final state = (await tester.runAsync(AppState.load))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => chooseSabbathCity(context, state),
              child: const Text('Choose'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Paris France');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paris').first);
    await tester.pumpAndSettle();
    expect(state.sabbathCity!.id, 'gn-2988507');
    expect(state.storage.getString('town'), 'gn-2988507');
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });

  testWidgets('city picker fits a small screen with keyboard and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    SharedPreferences.setMockInitialValues({'language': 'fr'});
    final state = (await tester.runAsync(AppState.load))!;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => chooseSabbathCity(context, state),
              child: const Text('Choose'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Paris France');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Paris'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Paris'));
    await tester.pumpAndSettle();
    expect(state.sabbathCity!.id, 'gn-2988507');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });
}
