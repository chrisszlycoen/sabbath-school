import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/library.dart';
import 'package:rca_sda_mobile/ui/notebook.dart';
import 'package:rca_sda_mobile/ui/settings.dart';
import 'package:rca_sda_mobile/ui/publications.dart';
import 'package:rca_sda_mobile/ui/policy_banner.dart';

void main() {
  testWidgets(
    'header-only pages explain original numbering and never show ads',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      final book = {
        'id': 'pk',
        'title': 'Prophets and Kings',
        'languageCode': 'en',
        'pageCount': 884,
      };
      final requests = <int>[];
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          if (request.url.queryParameters['resource'] == 'book') {
            return http.Response(jsonEncode({'book': book}), 200);
          }
          final page = int.parse(request.url.queryParameters['page']!);
          requests.add(page);
          return http.Response(
            jsonEncode({
              'book': book,
              'page': {
                'number': page,
                'paragraphs': page == 16
                    ? ['xii   Prophets and Kings']
                    : ['The next published page.'],
                'textStatus': 'extracted',
                'image': false,
              },
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PublicationReader(state: state, bookId: 'pk', initialPage: 16),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No reading text on this page.'), findsOneWidget);
      expect(
        find.text('Page numbers follow the original book.'),
        findsOneWidget,
      );
      expect(find.text('Page 16 / 884'), findsOneWidget);
      expect(
        find.text('Text for this page is not available yet.'),
        findsNothing,
      );
      expect(
        tester
            .widget<PolicyBanner>(find.byType(PolicyBanner))
            .eligibility
            .hasContent,
        isFalse,
      );
      await tester.tap(find.text('Next page'));
      await tester.pumpAndSettle();
      expect(requests, containsAll([16, 17]));
      expect(find.text('Page 17 / 884'), findsOneWidget);
      expect(
        find.text('The next published page.', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
  testWidgets('legacy progress on a cover opens the first actual text page', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'publication:book': 1,
    });
    final state = (await tester.runAsync(AppState.load))!;
    state.api.close();
    final book = <String, dynamic>{
      'id': 'book',
      'title': 'Prepared book',
      'languageCode': 'en',
      'pageCount': 100,
      'firstTextPage': 3,
      'availability': 'readable',
    };
    state.api = ApiClient(
      'https://example.org',
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'book': book,
            'page': {
              'number': 3,
              'paragraphs': ['The first source text.'],
            },
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PublicationDetails(state: state, book: book),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Continue reading'), 250);
    await tester.tap(find.text('Continue reading'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PublicationReader>(find.byType(PublicationReader))
          .initialPage,
      3,
    );
    expect(find.text('Text for this page is being prepared.'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    state.api.close();
    state.dispose();
  });
  testWidgets(
    'books follow only app language and compact grid clears notebook card',
    (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      final requested = <String>[];
      state.api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          requested.add(request.url.queryParameters['language']!);
          return http.Response(
            jsonEncode({
              'version': 2,
              'books': [
                for (final language in ['en', 'fr', 'rw'])
                  for (var i = 1; i <= 4; i++)
                    {
                      'id': '$language-$i',
                      'title': '$language book $i',
                      'author': 'Author',
                      'languageCode': language,
                      'pageCount': 100,
                      'availability': 'readable',
                    },
              ],
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LibraryPage(state: state)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('en book 4'), findsOneWidget);
      expect(find.text('rw book 1'), findsNothing);
      expect(
        find.byType(DropdownButtonFormField<String>),
        findsNWidgets(2),
        reason: 'Only author and collection filters belong on the book shelf.',
      );
      final tile = find
          .ancestor(of: find.text('en book 4'), matching: find.byType(Card))
          .first;
      final last = tester.getRect(tile);
      expect(last.height, lessThan(250));
      await tester.scrollUntilVisible(find.byType(NotebookHomeCard), 300);
      await tester.pumpAndSettle();
      final notebook = tester.getRect(find.byType(NotebookHomeCard));
      expect(
        notebook.top - tester.getRect(tile).bottom,
        greaterThanOrEqualTo(32),
      );
      await state.setLanguage('fr');
      await tester.pumpAndSettle();
      expect(find.text('fr book 4'), findsOneWidget);
      expect(find.text('en book 1'), findsNothing);
      expect(requested, ['en', 'fr']);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  testWidgets(
    'privacy is separated from history and licensing is inside privacy',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
      await tester.scrollUntilVisible(
        find.byIcon(Icons.privacy_tip_outlined),
        400,
      );
      await tester.pumpAndSettle();
      expect(find.text('Font licenses'), findsNothing);
      expect(find.text('Sources & licensing'), findsNothing);
      final history = tester.getRect(
        find
            .ancestor(
              of: find.text(
                'Reading history clears automatically after 2 days.',
              ),
              matching: find.byType(Card),
            )
            .first,
      );
      final privacy = tester.getRect(
        find
            .ancestor(
              of: find.byIcon(Icons.privacy_tip_outlined),
              matching: find.byType(Card),
            )
            .first,
      );
      expect(privacy.top - history.bottom, greaterThanOrEqualTo(24));
      await tester.tap(find.byIcon(Icons.privacy_tip_outlined));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Credits'), 400);
      expect(find.text('Font licenses'), findsNothing);
      expect(find.text('Credits'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
}
