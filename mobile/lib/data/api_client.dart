import 'dart:async';
import 'dart:convert';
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
  final Map<String, ({DateTime expires, Future<Json> data})> _catalogues = {};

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

  Future<Json> get(String path, [Map<String, String> query = const {}]) async {
    if (baseUrl.isEmpty) throw const ApiFailure('NOT_CONFIGURED');
    try {
      final uri = Uri.parse(
        '${baseUrl.replaceAll(RegExp(r'/$'), '')}$path',
      ).replace(queryParameters: query);
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 30));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map<String, dynamic>) {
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

  void clearCatalogue(String locale) => _catalogues.remove(locale);

  Future<Json> catalogue(String locale) {
    final cached = _catalogues[locale];
    if (cached != null && cached.expires.isAfter(_now())) return cached.data;
    late final Future<Json> data;
    data = read('catalog', locale).then(
      (value) => value,
      onError: (Object error) {
        if (identical(_catalogues[locale]?.data, data)) {
          _catalogues.remove(locale);
        }
        throw error;
      },
    );
    _catalogues[locale] = (
      expires: _now().add(const Duration(minutes: 5)),
      data: data,
    );
    return data;
  }

  void close() => _client.close();
}

List<Json> records(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList()
    : [];

String field(Json value, String key) => value[key]?.toString() ?? '';
int number(Json value, String key) => int.tryParse(field(value, key)) ?? 0;
