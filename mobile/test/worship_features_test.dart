import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/hymn_slides.dart';
import 'package:rca_sda_mobile/data/lesson_sections.dart';
import 'package:rca_sda_mobile/data/study_supplements.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/app_theme.dart';
import 'package:rca_sda_mobile/ui/hymn_audio.dart';
import 'package:rca_sda_mobile/ui/hymn_reader.dart';
import 'package:rca_sda_mobile/ui/verse_share.dart';
import 'package:rca_sda_mobile/ui/page_motion.dart';
import 'package:share_plus/share_plus.dart';

class FakePlayback extends HymnPlayback {
  FakePlayback(super.url);
  bool disposed = false;
  int starts = 0;
  @override
  Future<void> toggle() async {
    playing = !playing;
    if (playing) starts++;
    refresh();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

Future<AppState> createState({bool withAudio = true}) async {
  SharedPreferences.setMockInitialValues({'language': 'en'});
  final state = await AppState.load();
  state.api.close();
  state.api = ApiClient(
    'https://example.org',
    client: MockClient((request) async {
      final n = request.url.queryParameters['number'];
      return http.Response(
        jsonEncode({
          'hymn': {
            'title': 'Hymn $n',
            'audioUrl': withAudio ? '/audio/$n.mp3' : null,
            'collection': {'hymnCount': 3},
            'stanzas': [
              {'kind': 'verse', 'text': 'First published stanza.\n' * 14},
              {'kind': 'chorus', 'text': 'Published refrain.'},
              {'kind': 'verse', 'text': 'Second published stanza.'},
            ],
          },
        }),
        200,
      );
    }),
  );
  return state;
}

void main() {
  test(
    'Kinyarwanda recordings use the preserved source matches and saved speed',
    () async {
      final state = await createState();
      expect(state.hymnRecordings.length, 224);
      for (final entry in {
        1: 368,
        52: 334,
        100: 499,
        143: 64,
        161: 456,
        197: 208,
      }.entries) {
        expect(state.hymnRecording('sda-hymnal-rw', entry.key), entry.value);
      }
      expect(state.hymnRecording('sda-hymnal-rw', 2), isNull);
      expect(state.hymnRecording('sda-hymnal-en', 695), 695);
      expect(state.hymnRecording('sda-hymnal-en', 696), isNull);
      expect(state.hymnRecording('other', 100), isNull);
      await state.setPlaybackSpeed(1.5);
      final restored = await AppState.load();
      expect(restored.playbackSpeed, 1.5);
      restored.api.close();
      restored.dispose();
      state.api.close();
      state.dispose();
    },
  );

  testWidgets(
    'a Kinyarwanda hymn keeps its matched instrumental when the API has no audio link',
    (tester) async {
      final state = (await tester.runAsync(
        () => createState(withAudio: false),
      ))!;
      final players = <FakePlayback>[];
      await tester.pumpWidget(
        MaterialApp(
          home: HymnReader(
            state: state,
            collection: 'sda-hymnal-rw',
            hymnNumber: 100,
            createPlayback: (url) {
              final player = FakePlayback(url);
              players.add(player);
              return player;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(players.single.url, endsWith('/api/hymn-audio/v1?number=499'));
      expect(find.byType(HymnAudio), findsOneWidget);
      await tester.tap(find.byTooltip('Play hymn'));
      await tester.pumpAndSettle();
      expect(find.byType(HymnPresentation), findsOneWidget);
      expect(players.single.playing, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  test('refrain follows each verse without changing the published text', () {
    final slides = hymnSlides([
      {'kind': 'verse', 'text': 'One'},
      {'kind': 'chorus', 'text': 'Refrain'},
      {'kind': 'verse', 'text': 'Two'},
    ]);
    expect(slides.map((s) => s['text']), ['One', 'Refrain', 'Two', 'Refrain']);
    expect(slides.where((s) => !isRefrain(s)).map((s) => s['verseNumber']), [
      1,
      2,
    ]);
    expect(
      hymnSlides([
        {'kind': 'verse', 'text': 'No refrain'},
      ]).length,
      1,
    );
  });

  testWidgets(
    'scrolling and presentation retain playback; song swipe disposes it',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = (await tester.runAsync(createState))!;
      final players = <FakePlayback>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme('light'),
          home: HymnReader(
            state: state,
            collection: 'test',
            hymnNumber: 1,
            createPlayback: (url) {
              final player = FakePlayback(url);
              players.add(player);
              return player;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1800));
      await tester.pumpAndSettle();
      expect(players.length, 1);
      expect(players.single.disposed, isFalse);
      expect(find.byType(HymnAudio), findsOneWidget);
      await tester.tap(find.byTooltip('Play hymn'));
      await tester.pumpAndSettle();
      expect(find.byType(HymnPresentation), findsOneWidget);
      expect(players.single.playing, isTrue);
      expect(players.single.starts, 1);
      await tester.drag(find.byType(PageView), const Offset(-390, 0));
      await tester.pumpAndSettle();
      final refrain = tester.widget<Text>(find.text('Published refrain.').last);
      expect(refrain.style!.fontStyle, FontStyle.italic);
      expect(players.single.playing, isTrue);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 4'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(players.single.disposed, isFalse);
      expect(players.single.playing, isTrue);
      await tester.tap(find.byTooltip('Playback speed'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is CheckedPopupMenuItem<double> && widget.value == .75,
        ),
      );
      await tester.pumpAndSettle();
      expect(players.single.speed, .75);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(PageView));
      final gesture = await tester.startGesture(viewport.center);
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Hymnal · 1')).left,
        lessThan(viewport.left),
      );
      final nextTitle = tester.getRect(find.text('Hymnal · 2'));
      expect(nextTitle.left, greaterThan(viewport.left));
      expect(nextTitle.left, lessThan(viewport.right));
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
      expect(players.single.playing, isTrue);
      expect(players.single.disposed, isFalse);
      await gesture.moveBy(const Offset(-210, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Hymn 2'), findsOneWidget);
      expect(players.length, 2);
      expect(players.first.disposed, isTrue);
      expect(players.last.playing, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  test(
    'lesson cards preserve wording and internal links; external links are plain text',
    () {
      final sections = lessonSections(
        '<p>Published words.</p><blockquote>Published question?</blockquote><p><a href="rcasda://bible?reference=John%203%3A16">John 3:16</a> <a href="https://example.org">Source words</a></p><script>bad()</script>',
      );
      expect(sections.length, 3);
      expect(sections[1].question, isTrue);
      final html = sections.map((s) => s.html).join();
      expect(html, contains('Published words.'));
      expect(html, contains('rcasda://bible'));
      expect(html, contains('Source words'));
      expect(html, isNot(contains('https://example.org')));
      expect(html, isNot(contains('bad()')));
    },
  );

  for (final language in ['rw', 'en', 'fr', 'sw']) {
    test(
      '$language Inside Story uses the backend and validates the content language',
      () async {
        final urls = <Uri>[];
        final api = ApiClient(
          'https://app.example',
          client: MockClient((request) async {
            urls.add(request.url);
            return http.Response(
              jsonEncode({
                'title': 'Story',
                'contentHtml': '<p>Complete story.</p>',
                'language': language,
                'aiAssisted': language == 'rw',
              }),
              200,
            );
          }),
        );
        final reading = await readInsideStory(
          '2026-04',
          '10',
          language,
          api: api,
        );
        expect(reading['contentHtml'], '<p>Complete story.</p>');
        expect(urls.single.path, '/api/study/v1');
        expect(urls.single.queryParameters['language'], language);
        expect(urls.single.queryParameters['resource'], 'inside-story');
        api.close();
      },
    );
  }
  test(
    'Kinyarwanda Inside Story rejects untranslated fallback content',
    () async {
      final api = ApiClient(
        'https://app.example',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'title': 'English',
              'contentHtml': '<p>English text.</p>',
              'language': 'en',
              'aiAssisted': false,
            }),
            200,
          ),
        ),
      );
      await expectLater(
        readInsideStory('2026-04', '10', 'rw', api: api),
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'code', 'AI_UNAVAILABLE'),
        ),
      );
      api.close();
    },
  );
  test(
    'missing story is shown without substituting another language',
    () async {
      final api = ApiClient(
        'https://app.example',
        client: MockClient(
          (_) async => http.Response('{"error":"CONTENT_UNPUBLISHED"}', 404),
        ),
      );
      await expectLater(
        readInsideStory('2026-04', '10', 'sw', api: api),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.code,
            'code',
            'CONTENT_UNPUBLISHED',
          ),
        ),
      );
      api.close();
    },
  );

  testWidgets('text sharing preserves exact verse and reference', (
    tester,
  ) async {
    final state = (await tester.runAsync(createState))!;
    ShareParams? shared;
    await tester.pumpWidget(
      MaterialApp(
        home: VerseSharePage(
          state: state,
          text: 'Exact published verse.',
          reference: 'John 3:16',
          edition: 'KJV',
          shareAction: (params) async {
            shared = params;
            return const ShareResult('test', ShareResultStatus.success);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Share text only'), 400);
    await tester.tap(find.text('Share text only'));
    await tester.pumpAndSettle();
    expect(shared!.text, 'Exact published verse.\n\nJohn 3:16 · KJV');
    expect(shared!.files, isNull);
    expect(
      find.byType(VerseCard),
      findsOneWidget,
    ); // Kept mounted after scrolling.
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });

  testWidgets(
    'verse line wrapping stays readable when the editor preview is small',
    (tester) async {
      const text =
          'And God shall wipe away all tears from their eyes; and there shall be no more death, neither sorrow, nor crying, neither shall there be any more pain: for the former things are passed away.';
      Size? firstLayout;
      double? firstFont;
      for (final width in [160.0, 420.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: const VerseCard(
                    text: text,
                    reference: 'Revelation 21:4',
                    edition: 'King James Version',
                    story: true,
                    color: Color(0xFF542C3B),
                    lightText: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final verse = find.text(text);
        final layout = tester.getSize(verse);
        final font = tester.widget<Text>(verse).style!.fontSize!;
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
        expect(layout.width / font, greaterThan(10));
        if (firstLayout != null) {
          expect(layout, firstLayout);
          expect(font, firstFont);
        }
        firstLayout = layout;
        firstFont = font;
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (final story in [true, false]) {
    testWidgets(
      '${story ? 'story' : 'square'} export preserves long verse and dimensions',
      (tester) async {
        final key = GlobalKey();
        final text = 'Exact original words. ' * 60;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  child: RepaintBoundary(
                    key: key,
                    child: VerseCard(
                      text: text,
                      reference: 'John 3:16',
                      edition: 'KJV',
                      story: story,
                      color: const Color(0xFF542C3B),
                      lightText: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await renderVerseCard(boundary, story: story);
          expect(image.width, 1080);
          expect(image.height, story ? 1920 : 1080);
          image.dispose();
        });
        expect(find.text(text), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
