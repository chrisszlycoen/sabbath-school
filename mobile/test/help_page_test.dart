import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/app.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/help.dart';
import 'package:rca_sda_mobile/ui/settings.dart';

Future<AppState> helpState({String language = 'en'}) async {
  SharedPreferences.setMockInitialValues({
    'language': language,
    'sourceNoticeSeen:v1': true,
  });
  final state = await AppState.load();
  state.api.close();
  state.api = ApiClient(
    'https://example.org',
    client: MockClient(
      (request) async => http.Response(
        jsonEncode(
          request.url.queryParameters['resource'] == 'verse'
              ? {'verse': null}
              : {'translations': [], 'collections': [], 'plans': []},
        ),
        200,
      ),
    ),
  );
  return state;
}

void expectHiddenDetails(WidgetTester tester) {
  expect(find.textContaining('uhiriwechrisostom0@gmail.com'), findsNothing);
  expect(find.textContaining('786887313'), findsNothing);
  expect(find.textContaining('wa.me'), findsNothing);
  expect(
    find.bySemanticsLabel(RegExp(r'uhiriwechrisostom0|786887313|wa\.me')),
    findsNothing,
  );
}

void main() {
  testWidgets(
    'email and WhatsApp labels launch the intended contacts without showing their details',
    (tester) async {
      final state = (await tester.runAsync(() => helpState()))!;
      final semantics = tester.ensureSemantics();
      final destinations = <Uri>[];
      await tester.pumpWidget(
        MaterialApp(
          home: HelpPage(
            state: state,
            launchContact: (uri) async {
              destinations.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectHiddenDetails(tester);
      await tester.tap(find.text('Email us'));
      await tester.pumpAndSettle();
      expect(destinations.single.scheme, 'mailto');
      expect(destinations.single.path, 'uhiriwechrisostom0@gmail.com');
      expect(
        destinations.single.queryParameters['subject'],
        'SabbathLight support',
      );
      expect(
        destinations.single.toString(),
        contains('SabbathLight%20support'),
      );
      await tester.tap(find.text('Chat on WhatsApp'));
      await tester.pumpAndSettle();
      expect(destinations.last.toString(), 'https://wa.me/250786887313');
      expectHiddenDetails(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      semantics.dispose();
      state.api.close();
      state.dispose();
    },
  );

  for (final failsWithException in [false, true]) {
    testWidgets(
      'an unavailable contact app shows a generic message (${failsWithException ? 'exception' : 'false'})',
      (tester) async {
        final state = (await tester.runAsync(() => helpState()))!;
        await tester.pumpWidget(
          MaterialApp(
            home: HelpPage(
              state: state,
              launchContact: (uri) async {
                if (failsWithException) throw Exception(uri.toString());
                return false;
              },
            ),
          ),
        );
        await tester.tap(find.text('Email us'));
        await tester.pumpAndSettle();
        expect(
          find.text('Could not open this contact option. Please try again.'),
          findsOneWidget,
        );
        expectHiddenDetails(tester);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  testWidgets(
    'opening one contact does not launch duplicate external windows',
    (tester) async {
      final state = (await tester.runAsync(() => helpState()))!;
      final pending = Completer<bool>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: HelpPage(
            state: state,
            launchContact: (_) {
              calls++;
              return pending.future;
            },
          ),
        ),
      );
      await tester.tap(find.text('Email us'));
      await tester.pump();
      await tester.tap(find.text('Chat on WhatsApp'));
      expect(calls, 1);
      pending.complete(true);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  for (final language in ['en', 'rw', 'fr', 'sw']) {
    testWidgets(
      '$language Help fits a small screen with large text and hides contact details',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final state = (await tester.runAsync(
          () => helpState(language: language),
        ))!;
        await tester.pumpWidget(
          MaterialApp(
            home: HelpPage(state: state, launchContact: (_) async => true),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(state.t('Chat on WhatsApp')),
          250,
        );
        expectHiddenDetails(tester);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  testWidgets('Help opens from the main toolbar and Settings', (tester) async {
    final state = (await tester.runAsync(() => helpState()))!;
    await tester.pumpWidget(RcaApp(state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Help & support'));
    await tester.pumpAndSettle();
    expect(find.byType(HelpPage), findsOneWidget);
    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Contact us'), 400);
    await Scrollable.ensureVisible(
      tester.element(find.text('Contact us')),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contact us'));
    await tester.pumpAndSettle();
    expect(find.byType(HelpPage), findsOneWidget);
    expectHiddenDetails(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });
}
