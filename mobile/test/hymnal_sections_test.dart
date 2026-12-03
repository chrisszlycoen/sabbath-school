import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/hymn_audio.dart';
import 'package:rca_sda_mobile/ui/readers.dart';

const collection = {
  'id': 'sda-hymnal-en',
  'name': 'English hymnal',
  'hymnCount': 920,
};

Future<AppState> setup(List<Uri> requests) async {
  SharedPreferences.setMockInitialValues({'language': 'en'});
  final state = await AppState.load();
  state.api.close();
  state.api = ApiClient(
    'https://example.org',
    client: MockClient((request) async {
      requests.add(request.url);
      final q = request.url.queryParameters;
      if (q['resource'] == 'hymn') {
        final n = int.parse(q['number']!);
        return http.Response(
          jsonEncode({
            'hymn': {
              'collectionId': 'sda-hymnal-en',
              'number': n,
              'title': 'Published entry $n',
              'collection': collection,
              'audioUrl': null,
              'stanzas': [
                {'kind': 'verse', 'text': 'Original published words $n'},
              ],
            },
          }),
          200,
        );
      }
      final reading = q['section'] == 'readings';
      final n = reading
          ? 696
          : q['page'] == '2'
          ? 41
          : 1;
      return http.Response(
        jsonEncode({
          'hymns': [
            {
              'number': n,
              'title': 'Published entry $n',
              'firstLine': 'Original text',
            },
          ],
          'pages': reading ? 6 : 18,
        }),
        200,
      );
    }),
  );
  return state;
}

void main() {
  testWidgets(
    'sections reset pagination and pending search on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final requests = <Uri>[];
      final state = (await tester.runAsync(() => setup(requests)))!;
      await tester.pumpWidget(
        MaterialApp(
          home: HymnList(state: state, collection: collection),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests.last.queryParameters['section'], 'hymns');
      expect(find.text('Published entry 1'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(requests.last.queryParameters['page'], '2');
      await tester.enterText(find.byType(TextField), 'pending');
      await tester.tap(find.text('Responsive Readings'));
      await tester.pumpAndSettle();
      expect(requests.last.queryParameters['section'], 'readings');
      expect(requests.last.queryParameters['page'], '1');
      expect(requests.last.queryParameters['q'], '');
      expect(
        requests.any((uri) => uri.queryParameters['q'] == 'pending'),
        isFalse,
      );
      expect(find.text('Published entry 696'), findsOneWidget);
      expect(find.text('Published entry 41'), findsNothing);
      expect(find.text('Search responsive readings'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Published entry 696'));
      await tester.pumpAndSettle();
      expect(find.text('Responsive reading · 696'), findsOneWidget);
      expect(find.byType(HymnAudio), findsNothing);
      await tester.tap(find.byTooltip('Save reading'));
      await tester.pumpAndSettle();
      expect(state.saved.single['id'], 'hymn:sda-hymnal-en:696');
      expect(state.saved.single['number'], 696);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  for (final n in [695, 696, 920]) {
    testWidgets('entry $n cannot swipe across its section boundary', (
      tester,
    ) async {
      final requests = <Uri>[];
      final state = (await tester.runAsync(() => setup(requests)))!;
      await tester.pumpWidget(
        MaterialApp(
          home: HymnReader(
            state: state,
            collection: 'sda-hymnal-en',
            hymnNumber: n,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reading = n >= 696;
      final tooltip = reading
          ? (n == 696 ? 'Previous reading' : 'Next reading')
          : 'Next hymn';
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) => widget is IconButton && widget.tooltip == tooltip,
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.drag(
        find.byType(PageView),
        Offset(n == 696 ? 700 : -700, 0),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${reading ? 'Responsive reading' : 'Hymnal'} · $n'),
        findsOneWidget,
      );
      expect(
        requests.any(
          (uri) => uri.queryParameters['number'] == '${n == 696 ? 695 : n + 1}',
        ),
        isFalse,
      );
      if (reading) expect(find.byType(HymnAudio), findsNothing);
      if (n == 696) {
        await tester.tap(find.byTooltip('Next reading'));
        await tester.pumpAndSettle();
        expect(find.text('Responsive reading · 697'), findsOneWidget);
        await tester.tap(find.byTooltip('Previous reading'));
        await tester.pumpAndSettle();
        expect(find.text('Responsive reading · 696'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    });
  }
}
