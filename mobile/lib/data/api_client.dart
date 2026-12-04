import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiFailure implements Exception {
  const ApiFailure(this.code);
  final String code;
}

class ApiClient {
  ApiClient(this.baseUrl, {http.Client? client, DateTime Function()? now})
    : _client = client ?? http.Client(),
      _now = now ?? DateTime.now;
  final String baseUrl;
  final http.Client _client;
  final DateTime Function() _now;
  // Per-server public content only; never cache account or library responses.
  final Map<Uri, ({DateTime expires, Json data})> _responses = {};
  final Map<Uri, Future<Json>> _pending = {};
  static const _publicPaths = {
    '/api/mobile/v1',
    '/api/sunset',
    '/api/sabbath-background',
    '/api/sabbath-school/current',
    '/api/sabbath-school/day',
    '/api/hymn-audio/v1',
    '/api/library/v1',
    '/api/study/v1',
  };

  Uri _uri(String path, Map<String, String> query) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}$path').replace(
        queryParameters: Map.fromEntries(
          query.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
        ),
      );

  DateTime _expiry(String path, Map<String, String> query, Json data) {
    final now = _now().toUtc();
    final rwanda = now.add(const Duration(hours: 2));
    final midnight = DateTime.utc(
      rwanda.year,
      rwanda.month,
      rwanda.day + 1,
    ).subtract(const Duration(hours: 2));
    if (path == '/api/sunset') {
      final end = DateTime.tryParse(field(data, 'ends'))?.toUtc();
      return end != null && end.isBefore(midnight) ? end : midnight;
    }
    if (path == '/api/mobile/v1' &&
        query['resource'] == 'verse' &&
        data['verse'] is Map) {
      return midnight;
    }
    final expires = now.add(const Duration(minutes: 5));
    return expires.isBefore(midnight) ? expires : midnight;
  }

  Future<Json> get(String path, [Map<String, String> query = const {}]) {
    if (!_publicPaths.contains(path)) return _fetch(path, query);
    final uri = _uri(path, query);
    final cached = _responses[uri];
    if (cached != null && cached.expires.isAfter(_now())) {
      // FutureBuilder can render a warm response immediately, without a spinner.
      return SynchronousFuture(cached.data);
    }
    final pending = _pending[uri];
    if (pending != null) return pending;
    late final Future<Json> request;
    request = _fetch(path, query)
        .then((data) {
          if (!identical(_pending[uri], request)) return data;
          _responses.removeWhere((_, value) => !value.expires.isAfter(_now()));
          if (_responses.length >= 128) {
            _responses.remove(_responses.keys.first);
          }
          _responses[uri] = (expires: _expiry(path, query, data), data: data);
          return data;
        })
        .whenComplete(() {
          if (identical(_pending[uri], request)) _pending.remove(uri);
        });
    _pending[uri] = request;
    return request;
  }

  void invalidate(String path, [Map<String, String> query = const {}]) {
    final uri = _uri(path, query);
    _responses.remove(uri);
    _pending.remove(uri);
  }

  static bool validServer(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.pathSegments.any((part) => part == '.' || part == '..') &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }

  Future<Json> _fetch(String path, Map<String, String> query) async {
    if (baseUrl.isEmpty) throw const ApiFailure('NOT_CONFIGURED');
    try {
      final uri = Uri.parse(
        '${baseUrl.replaceAll(RegExp(r'/$'), '')}$path',
      ).replace(queryParameters: query);
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(Duration(seconds: path == '/api/study/v1' ? 90 : 30));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map<String, dynamic>) {
        if (data is Map &&
            [
              'AI_NOT_CONFIGURED',
              'AI_BUSY',
              'AI_UNAVAILABLE',
            ].contains(data['error'])) {
          throw ApiFailure(data['error'] as String);
        }
        if (response.statusCode == 404 &&
            data is Map &&
            data['error'] == 'CONTENT_UNPUBLISHED') {
          throw const ApiFailure('CONTENT_UNPUBLISHED');
        }
        throw ApiFailure(
          response.statusCode == 404
              ? 'CONTENT_UNAVAILABLE'
              : 'SERVICE_UNAVAILABLE',
        );
      }
      return data;
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure('CONNECTION_ERROR');
    } on http.ClientException {
      throw const ApiFailure('CONNECTION_ERROR');
    } on FormatException {
      throw const ApiFailure('CONNECTION_ERROR');
    }
  }

  Future<Json> read(
    String resource,
    String locale, [
    Map<String, String> query = const {},
  ]) => get('/api/mobile/v1', {
    'resource': resource,
    'language': locale,
    ...query,
  });

  void clearCatalogue(String locale) =>
      invalidate('/api/mobile/v1', {'resource': 'catalog', 'language': locale});

  Future<Json> catalogue(String locale) => read('catalog', locale);

  void close() {
    _responses.clear();
    _pending.clear();
    _client.close();
  }
}

List<Json> records(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList()
    : [];

String field(Json value, String key) => value[key]?.toString() ?? '';
int number(Json value, String key) => int.tryParse(field(value, key)) ?? 0;
