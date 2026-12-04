import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/app.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/app_fonts.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/common.dart';
import 'package:rca_sda_mobile/ui/settings.dart';
import 'package:rca_sda_mobile/ui/verse_share.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final entry in {
      'RcaLora': 'Lora',
      'RcaMontserrat': 'Montserrat',
      'RcaCaveat': 'Caveat',
      'RcaRobotoMono': 'RobotoMono',
      'RcaPoppins': 'Poppins-Regular',
      'RcaCoolJazz': 'CoolJazz',
    }.entries) {
      await (FontLoader(
        entry.key,
      )..addFont(rootBundle.load('assets/fonts/${entry.value}.ttf'))).load();
    }
  });

  Future<AppState> load({
    String font = 'system',
    String language = 'en',
  }) async {
    SharedPreferences.setMockInitialValues({
      // Layout tests start after the welcome; its timing has dedicated tests.
      'sabbathWelcome': '2026-12-04T16:00:00Z',
      'appFont': font,
      'language': language,
    });
    final state = await AppState.load();
    state.api.close();
    state.api = ApiClient(
      'https://example.org',
      client: MockClient(
        (request) async => http.Response(
          jsonEncode(
            request.url.path.endsWith('/api/sunset')
                ? {
                    'begins': '2026-12-04T16:00:00Z',
                    'ends': '2026-12-05T16:00:00Z',
                  }
                : request.url.queryParameters['resource'] == 'verse'
                ? {
                    'verse': {
                      'text': 'Be still, and know that I am God.',
                      'bookName': 'Psalms',
                      'chapter': 46,
                      'verse': 10,
                      'translationName': 'KJV',
                    },
                  }
                : {'translations': [], 'collections': [], 'plans': []},
          ),
          200,
        ),
      ),
    );
    return state;
  }

  test(
    'font choice persists and an unknown saved font falls back safely',
    () async {
      final state = await load();
      await state.setAppFont('modern');
      final restored = await AppState.load();
      expect(restored.appFont, 'modern');
      expect(restored.fontFamily, 'RcaMontserrat');
      await restored.setAppFont('missing');
      expect(restored.appFont, 'modern');
      await restored.storage.setString('appFont', 'missing');
      final fallback = await AppState.load();
      expect(fallback.appFont, 'system');
      for (final value in [state, restored, fallback]) {
        value.api.close();
        value.dispose();
      }
    },
  );

  for (final font in appFonts.where((font) => font.family != null)) {
    for (final language in ['en', 'fr', 'rw', 'sw']) {
      testWidgets(
        '${font.id} $language applies across the app and fits compact settings',
        (tester) async {
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 1.4;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final state = (await tester.runAsync(
            () => load(font: font.id, language: language),
          ))!;
          await tester.pumpWidget(RcaApp(state: state));
          await tester.pumpAndSettle();
          final context = tester.element(
            find.text(state.t('A little time with God.')),
          );
          expect(
            Theme.of(context).textTheme.bodyMedium!.fontFamily,
            font.family,
          );
          expect(
            tester.widget<Text>(find.text('SabbathLight')).style!.fontFamily,
            font.family,
          );
          expect(
            tester
                .widget<Text>(find.text(state.t('A little time with God.')))
                .style!
                .fontFamily,
            font.family,
          );
          expect(readingStyle(state).fontFamily, font.family);
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SettingsPage(state: state)),
          );
          await tester.pumpAndSettle();
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text(state.t('Reading preview')),
            250,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          state.api.close();
          state.dispose();
        },
      );
    }
  }

  testWidgets(
    'settings changes the whole app while sharing has an independent font',
    (tester) async {
      final state = (await tester.runAsync(() => load()))!;
      await tester.pumpWidget(RcaApp(state: state));
      await tester.pumpAndSettle();
      final context = tester.element(find.text('SabbathLight'));
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SettingsPage(state: state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-font:system')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modern').last);
      await tester.pumpAndSettle();
      expect(state.appFont, 'modern');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('SabbathLight')).style!.fontFamily,
        'RcaMontserrat',
      );
      ShareParams? shared;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VerseSharePage(
            state: state,
            text: 'Exact wording.',
            reference: 'John 3:16',
            shareAction: (params) async {
              shared = params;
              return const ShareResult('test', ShareResultStatus.success);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<VerseCard>(find.byType(VerseCard)).fontFamily,
        'RcaMontserrat',
      );
      await tester.scrollUntilVisible(find.text('Verse font'), 200);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Handwritten').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<VerseCard>(find.byType(VerseCard)).fontFamily,
        'RcaCaveat',
      );
      expect(state.appFont, 'modern');
      await tester.scrollUntilVisible(find.text('Share image'), 200);
      await tester.tap(find.text('Share image'));
      await tester.pump();
      await tester.runAsync(() async {
        for (var attempt = 0; attempt < 100 && shared == null; attempt++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(shared!.files!.single.mimeType, 'image/png');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  for (final font in appFonts.where((font) => font.family != null)) {
    for (final story in [true, false]) {
      testWidgets(
        '${font.id} ${story ? 'story' : 'square'} preserves the final verse line',
        (tester) async {
          const text =
              'And God shall wipe away all tears from their eyes; and there shall be no more death, neither sorrow, nor crying, neither shall there be any more pain: for the former things are passed away.';
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 180,
                    child: VerseCard(
                      text: text,
                      reference: 'Revelation 21:4',
                      edition: 'King James Version',
                      story: story,
                      fontFamily: font.family!,
                      color: const Color(0xFF542C3B),
                      lightText: true,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final verse = find.text(text);
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: verse, matching: find.byType(RichText)),
          );
          final lastLine = paragraph
              .getBoxesForSelection(
                const TextSelection(
                  baseOffset: text.length - 1,
                  extentOffset: text.length,
                ),
              )
              .last;
          expect(lastLine.bottom, lessThanOrEqualTo(paragraph.size.height));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
