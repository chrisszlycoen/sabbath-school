import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/app.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/app_theme.dart';
import 'package:rca_sda_mobile/ui/sunset_card.dart';
import 'package:rca_sda_mobile/ui/settings.dart';
import 'package:rca_sda_mobile/ui/home.dart';
import 'package:rca_sda_mobile/ui/readers.dart';
import 'package:rca_sda_mobile/ui/page_motion.dart';

Future<AppState> loadState({
  String language = 'en',
  String appearance = 'light',
  DateTime Function()? now,
  List<Uri>? requests,
}) async {
  SharedPreferences.setMockInitialValues({
    // Layout tests start after the welcome; its timing has dedicated tests.
    'sabbathWelcome': '2026-12-04T16:00:00Z',
    'language': language,
    'appearance': appearance,
    'town': 'kigali',
    'sourceNoticeSeen:v1': true,
  });
  final state = await AppState.load(now: now);
  state.api.close();
  state.api = ApiClient(
    'https://example.org/rcasda',
    client: MockClient((request) async {
      requests?.add(request.url);
      final data = request.url.path.endsWith('/api/sunset')
          ? {
              'begins': '2026-12-04T18:00:00+02:00',
              'ends': '2026-12-05T18:01:00+02:00',
            }
          : request.url.queryParameters['resource'] == 'verse'
          ? {
              'verse': {
                'text': 'Be still, and know that I am God.',
                'bookName': 'Psalms',
                'chapter': 46,
                'verse': 10,
                'translationName': 'King James Version',
                'translationId': 'kjv',
                'bookId': 'Psalms',
              },
            }
          : request.url.path.endsWith('/api/library/v1')
          ? {
              'books': [
                for (var i = 1; i <= 3; i++)
                  {
                    'id': 'book:$i',
                    'title': 'Publication $i',
                    'author': 'Test author',
                    'languageCode': language,
                    'availability': 'readable',
                    'collection': 'Test collection',
                    'pageCount': 80,
                  },
              ],
            }
          : {'translations': [], 'collections': [], 'plans': []};
      return http.Response(jsonEncode(data), 200);
    }),
  );
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final appearance in ['light', 'sepia', 'dark']) {
    test('$appearance surfaces keep text readable', () {
      final theme = appTheme(appearance);
      final colors = theme.colorScheme;
      double contrast(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
      }

      for (final surface in [
        colors.surface,
        colors.surfaceContainer,
        colors.surfaceContainerHigh,
      ]) {
        expect(contrast(colors.onSurface, surface), greaterThan(4.5));
        expect(contrast(colors.onSurfaceVariant, surface), greaterThan(4.5));
        expect(contrast(colors.primary, surface), greaterThan(4.5));
      }
      if (appearance == 'dark') {
        expect(
          (theme.cardTheme.shape! as RoundedRectangleBorder).side,
          BorderSide.none,
        );
      }
      expect(
        theme.inputDecorationTheme.enabledBorder!.borderSide,
        BorderSide.none,
      );
    });
  }

  for (final language in languageNames.keys) {
    for (final appearance in ['light', 'sepia', 'dark']) {
      for (final width in [320.0, 800.0, 1280.0]) {
        testWidgets(
          '$language $appearance ${width.toInt()}px supports large text and navigation',
          (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.textScaleFactorTestValue = 1.4;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            final state = (await tester.runAsync(
              () => loadState(language: language, appearance: appearance),
            ))!;
            await tester.pumpWidget(RcaApp(state: state));
            await tester.pumpAndSettle();
            expect(
              find.text(state.t('A little time with God.')),
              findsOneWidget,
            );
            if (width >= 700) {
              expect(find.byType(NavigationRail), findsOneWidget);
              expect(find.byType(NavigationBar), findsNothing);
              expect(
                tester
                    .getSize(find.byKey(const ValueKey('welcome-panel')))
                    .width,
                greaterThan(280),
              );
              expect(tester.getRect(find.byType(HomePage)).right, width);
              expect(
                tester.getSize(find.byType(HomePage)).width,
                greaterThan(width * .7),
              );
              if (width >= 1000) {
                expect(
                  tester
                      .getTopLeft(find.byKey(const ValueKey('sunset-panel')))
                      .dx,
                  greaterThan(width * .5),
                );
              }
            } else {
              expect(find.byType(NavigationBar), findsOneWidget);
            }
            await tester.tap(find.byIcon(Icons.bookmarks_outlined));
            await tester.pumpAndSettle();
            expect(find.text(state.t('Your library')), findsOneWidget);
            expect(find.text('Publication 1'), findsOneWidget);
            if (width >= 840) {
              expect(
                tester.getTopLeft(find.text('Publication 2').last).dx,
                greaterThan(
                  tester.getTopLeft(find.text('Publication 1').last).dx,
                ),
              );
            }
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
            state.api.close();
            state.dispose();
          },
        );
      }
    }
  }

  testWidgets(
    'main sections slide together while dragging and retain visited pages',
    (tester) async {
      final state = (await tester.runAsync(loadState))!;
      await tester.pumpWidget(RcaApp(state: state));
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(PageView));
      final gesture = await tester.startGesture(viewport.center);
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump();
      await gesture.moveBy(Offset(-viewport.width * .35, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(HomePage)).left,
        lessThan(viewport.left),
      );
      final bible = tester.getRect(find.byType(BiblePage));
      expect(bible.left, greaterThan(viewport.left));
      expect(bible.left, lessThan(viewport.right));
      expect(
        tester
            .widgetList<Opacity>(
              find.descendant(
                of: find.byType(PageFade),
                matching: find.byType(Opacity),
              ),
            )
            .every((o) => o.opacity < 1),
        isTrue,
      );
      await gesture.moveBy(Offset(-viewport.width * .35, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        1,
      );
      await tester.drag(find.byType(PageView), Offset(viewport.width * .8, 0));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        0,
      );
      expect(find.text(state.t('A little time with God.')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  testWidgets('sunset uses Rwanda time and town changes update the request', (
    tester,
  ) async {
    final requests = <Uri>[];
    final state = (await tester.runAsync(() => loadState(requests: requests)))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme('dark'),
        home: Scaffold(
          body: AnimatedBuilder(
            animation: state,
            builder: (_, _) => SunsetCard(
              state: state,
              now: () => DateTime.utc(2026, 12, 4, 15),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('18:01'), findsOneWidget);
    await tester.tap(find.text('Kigali'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Huye');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(ListTile), matching: find.text('Huye')).first);
    await tester.pumpAndSettle();
    expect(state.storage.getString('town'), 'huye');
    expect(requests.last.queryParameters['town'], 'huye');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });

  testWidgets(
    'foreground history expires and reduced motion avoids a tab fade',
    (tester) async {
      var now = DateTime.utc(2026, 12, 1);
      final state = (await tester.runAsync(() => loadState(now: () => now)))!;
      await state.record({'id': 'chapter', 'title': 'John 3'});
      await state.toggleSaved({'id': 'bookmark', 'title': 'Saved chapter'});
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(RcaApp(state: state));
      await tester.pumpAndSettle();
      expect(find.text('John 3'), findsOneWidget);
      now = now.add(const Duration(days: 2));
      await tester.pump(const Duration(days: 2));
      await tester.pumpAndSettle();
      expect(state.history, isEmpty);
      expect(find.text('John 3'), findsNothing);
      expect(state.saved.single['id'], 'bookmark');
      await tester.tap(find.byIcon(Icons.bookmarks_outlined));
      await tester.pump();
      expect(
        tester
            .widgetList<Opacity>(find.byType(Opacity))
            .every((o) => o.opacity == 1),
        isTrue,
      );
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        4,
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  for (final language in languageNames.keys) {
    testWidgets(
      '$language sunset and settings fit 320px at twice the text size',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final state = (await tester.runAsync(
          () => loadState(language: language, appearance: 'dark'),
        ))!;
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme('dark'),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SunsetCard(
                  state: state,
                  now: () => DateTime.utc(2026, 12, 4, 15),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('18:00'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme('dark'),
            home: SettingsPage(state: state),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(
            state.t('Reading history clears automatically after 2 days.'),
          ),
          300,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }

  testWidgets(
    'returning to the app expires old history and history can be cleared in settings',
    (tester) async {
      var now = DateTime.utc(2026, 12, 1);
      final state = (await tester.runAsync(() => loadState(now: () => now)))!;
      await state.record({'id': 'old', 'title': 'John 3'});
      await tester.pumpWidget(RcaApp(state: state));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(days: 3));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(state.history, isEmpty);
      await state.record({'id': 'new', 'title': 'John 4'});
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Clear reading history'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(SettingsPage),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down,
              ),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear reading history'));
      await tester.pumpAndSettle();
      expect(state.history, isEmpty);
      expect(find.text('History cleared'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  if (const bool.fromEnvironment('CAPTURE_UI')) {
    testWidgets('capture phone and tablet review images', (tester) async {
      for (final entry in [
        (
          'Roboto',
          '/usr/local/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        ),
        (
          'Ahem',
          '/usr/local/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        ),
        (
          'MaterialIcons',
          '/usr/local/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
        ('serif', '/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf'),
      ]) {
        final bytes = await tester.runAsync(() => File(entry.$2).readAsBytes());
        await (FontLoader(
          entry.$1,
        )..addFont(Future.value(ByteData.sublistView(bytes!)))).load();
      }
      for (final appearance in ['light', 'sepia', 'dark']) {
        for (final width in [390.0, 1280.0]) {
          tester.view.physicalSize = Size(width, 980);
          tester.view.devicePixelRatio = 1;
          final state = (await tester.runAsync(
            () => loadState(appearance: appearance),
          ))!;
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: RcaApp(state: state),
            ),
          );
          await tester.pumpAndSettle();
          final captureContext = key.currentContext!;
          await tester.runAsync(() async {
            await Future.wait([
              precacheImage(
                const AssetImage('assets/images/family-worship.png'),
                captureContext,
              ),
              precacheImage(
                const AssetImage('assets/images/peace-dove.png'),
                captureContext,
              ),
            ]);
          });
          await tester.pumpAndSettle();
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final directory = Directory('/tmp/rcasda-ui-review');
            await directory.create(recursive: true);
            await File(
              '${directory.path}/$appearance-${width.toInt()}.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
          await tester.pumpWidget(const SizedBox.shrink());
          state.api.close();
          state.dispose();
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }
}
