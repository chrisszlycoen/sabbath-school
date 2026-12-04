import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/library.dart';

void main() {
  testWidgets(
    'books stay loaded when scrolled off screen and library retains its place',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'saved': jsonEncode([
          for (var i = 0; i < 25; i++)
            {'id': 'saved:$i', 'title': 'Saved verse $i'},
        ]),
      });
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      var requests = 0;
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          requests++;
          return http.Response(
            jsonEncode({
              'books': [
                {
                  'id': 'book',
                  'title': 'My book',
                  'pageCount': 91,
                  'languageCode': 'en',
                  'availability': 'readable',
                },
              ],
            }),
            200,
          );
        }),
      );
      final bucket = PageStorageBucket();
      Widget screen(bool library) => MaterialApp(
        home: Scaffold(
          body: PageStorage(
            bucket: bucket,
            child: library
                ? LibraryPage(state: state)
                : const Text('Another tab'),
          ),
        ),
      );
      await tester.pumpWidget(screen(true));
      await tester.pumpAndSettle();
      expect(find.text('My book'), findsWidgets);
      expect(requests, 1);
      final scrollable = find
          .descendant(
            of: find.byType(LibraryPage),
            matching: find.byType(Scrollable),
          )
          .first;
      final scroll = tester.state<ScrollableState>(scrollable).position;
      for (var i = 0; i < 3; i++) {
        scroll.jumpTo(1800);
        await tester.pumpAndSettle();
        expect(find.text('My book'), findsNothing);
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(find.text('My book'), findsWidgets);
        expect(
          requests,
          1,
          reason: 'Scrolling must not fetch the catalogue again.',
        );
      }
      scroll.jumpTo(1400);
      await tester.pumpAndSettle();
      final offset = scroll.pixels;
      await tester.pumpWidget(screen(false));
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen(true));
      await tester.pumpAndSettle();
      final returned = tester.state<ScrollableState>(scrollable).position;
      expect(returned.pixels, offset);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
}
