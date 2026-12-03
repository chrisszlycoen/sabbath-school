import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rca_sda_mobile/data/api_client.dart';

void main() {
  test(
    'public requests share work, return immediately, and separate languages',
    () async {
      var requests = 0;
      final gate = Completer<void>();
      final api = ApiClient(
        'https://example.org',
        client: MockClient((request) async {
          requests++;
          await gate.future;
          return http.Response('{"verse":{"text":"Published verse"}}', 200);
        }),
      );
      addTearDown(api.close);
      final first = api.read('verse', 'en');
      final second = api.read('verse', 'en');
      expect(identical(first, second), isTrue);
      gate.complete();
      await Future.wait([first, second]);
      expect(requests, 1);
      expect(api.read('verse', 'en'), isA<SynchronousFuture<Json>>());
      await api.read('verse', 'rw');
      expect(requests, 2);
    },
  );

  test(
    'daily verse expires at Rwanda midnight and sunset at Sabbath end',
    () async {
      var now = DateTime.parse('2026-12-04T21:59:59Z');
      var requests = 0;
      final api = ApiClient(
        'https://example.org',
        now: () => now,
        client: MockClient((request) async {
          requests++;
          return http.Response(
            jsonEncode(
              request.url.path == '/api/sunset'
                  ? {'ends': '2026-12-05T15:57:00Z'}
                  : {
                      'verse': {'text': 'Verse'},
                    },
            ),
            200,
          );
        }),
      );
      addTearDown(api.close);
      await api.read('verse', 'en');
      await api.read('verse', 'en');
      expect(requests, 1);
      now = now.add(const Duration(seconds: 1));
      await api.read('verse', 'en');
      expect(requests, 2);
      await api.get('/api/sunset', {'town': 'kigali'});
      now = DateTime.parse('2026-12-05T15:56:59Z');
      await api.get('/api/sunset', {'town': 'kigali'});
      expect(requests, 3);
      now = now.add(const Duration(seconds: 1));
      await api.get('/api/sunset', {'town': 'kigali'});
      expect(requests, 4);
    },
  );

  test(
    'failures retry and private responses never enter the content cache',
    () async {
      var requests = 0;
      final api = ApiClient(
        'https://example.org',
        client: MockClient((_) async {
          requests++;
          return http.Response(
            requests == 1 ? '{}' : '{"books":[]}',
            requests == 1 ? 503 : 200,
          );
        }),
      );
      addTearDown(api.close);
      await expectLater(api.read('books', 'en'), throwsA(isA<ApiFailure>()));
      await api.read('books', 'en');
      await api.read('books', 'en');
      expect(requests, 2);
      await api.get('/api/library');
      await api.get('/api/library');
      expect(requests, 4);
    },
  );

  test('catalogue refresh invalidates its cached response', () async {
    var requests = 0;
    final api = ApiClient(
      'https://example.org',
      client: MockClient((_) async {
        requests++;
        return http.Response('{"translations":[]}', 200);
      }),
    );
    addTearDown(api.close);
    await api.catalogue('en');
    await api.catalogue('en');
    api.clearCatalogue('en');
    await api.catalogue('en');
    expect(requests, 2);
  });
}
