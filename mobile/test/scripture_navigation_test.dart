import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/scripture_links.dart';

void main() {
  for (final entry in const [
    MapEntry('en', 'helloao-BSB'),
    MapEntry('fr', 'helloao-fra_lsg'),
    MapEntry('sw', 'helloao-swh_ulb'),
    MapEntry('rw', 'bysb'),
    MapEntry('rw', 'kin'),
    MapEntry('en', 'kjv'),
  ]) {
    testWidgets(
      '${entry.key} ${entry.value}: lesson reference opens the selected verses in app',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'language': entry.key,
          if (entry.value == 'bysb') 'bibleEdition:rw': 'helloao-kin_ruf',
        });
        final state = (await tester.runAsync(AppState.load))!;
        state.api.close();
        final requests = <Uri>[];
        final bookId = ['kin', 'bysb', 'kjv'].contains(entry.value)
            ? 'John'
            : 'JHN';
        final bookName = ['kin', 'bysb'].contains(entry.value)
            ? 'Yohana'
            : 'John';
        final edition = {
          'id': entry.value,
          'name': 'Published edition',
          'abbreviation': 'TEST',
          'languageCode': entry.key,
          'verificationStatus': 'VERIFIED',
          'verseCount': 100,
        };
        state.api = ApiClient(
          'https://example.org/rcasda',
          client: MockClient((request) async {
            requests.add(request.url);
            final resource = request.url.queryParameters['resource'];
            final data = resource == 'catalog'
                ? {
                    'translations': [
                      if (['kin', 'bysb'].contains(entry.value))
                        {
                          'id': 'helloao-kin_ruf',
                          'name': 'Rufumbira New Testament',
                          'languageCode': 'rw',
                          'verseCount': 7959,
                          'verificationStatus': 'VERIFIED',
                        },
                      edition,
                    ],
                  }
                : resource == 'books'
                ? {
                    'books': [
                      {'id': bookId, 'name': bookName, 'chapterCount': 21},
                    ],
                  }
                : {
                    'translation': edition,
                    'bookName': bookName,
                    'chapterCount': 21,
                    'verses': [
                      {'number': 15, 'text': 'Earlier verse fixture'},
                      {'number': 16, 'text': 'Selected published text fixture'},
                      {'number': 17, 'text': 'Later verse fixture'},
                    ],
                  };
            return http.Response(jsonEncode(data), 200);
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => openScriptureLink(
                    context,
                    state,
                    'rcasda://bible?reference=${Uri.encodeComponent('John 3:16')}',
                    {},
                  ),
                  child: const Text('Open reference'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open reference'));
        await tester.pumpAndSettle();
        expect(find.text('$bookName 3'), findsOneWidget);
        final visible = find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText &&
              widget.textSpan?.toPlainText().contains(
                    'Selected published text fixture',
                  ) ==
                  true,
        );
        expect(visible, findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is SelectableText &&
                (widget.textSpan?.toPlainText().contains(
                          'Earlier verse fixture',
                        ) ==
                        true ||
                    widget.textSpan?.toPlainText().contains(
                          'Later verse fixture',
                        ) ==
                        true),
          ),
          findsNothing,
        );
        final chapter = requests.singleWhere(
          (url) => url.queryParameters['resource'] == 'chapter',
        );
        expect(chapter.queryParameters['translation'], entry.value);
        expect(chapter.queryParameters['book'], bookId);
        expect(chapter.queryParameters['chapter'], '3');
        state.api.close();
      },
    );
  }
}
