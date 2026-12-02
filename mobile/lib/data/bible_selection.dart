import 'api_client.dart';

/// One readable edition in the app language; never falls back across languages.
Json? bibleForLanguage(Json catalogue, String language) {
  const preferred = {
    'rw': ['bysb', 'kin'],
    'en': ['kjv', 'supplied-en', 'web', 'helloao-BSB'],
    'fr': ['supplied-fr', 'helloao-fra_lsg'],
    'sw': ['supplied-sw', 'helloao-swh_ulb'],
  };
  final available = records(catalogue['translations'])
      .where(
        (edition) =>
            edition['languageCode'] == language &&
            number(edition, 'verseCount') > 0 &&
            edition['verificationStatus'] != 'UNAVAILABLE' &&
            !['helloao-kin_ruf', 'supplied-rw-nt'].contains(edition['id']),
      )
      .toList();
  if (available.isEmpty) return null;
  final complete = available
      .where(
        (edition) =>
            edition['isComplete'] == true || number(edition, 'bookCount') == 66,
      )
      .toList();
  final choices = complete.isNotEmpty ? complete : available;
  for (final id in preferred[language] ?? <String>[]) {
    final edition = choices.where((item) => item['id'] == id).firstOrNull;
    if (edition != null) return edition;
  }
  return choices.first;
}

String bibleDisplayName(Json edition) {
  if (edition['id'] == 'kjv') return 'King James Version';
  if (edition['languageCode'] == 'rw') return 'Bibiliya Yera';
  return cleanBibleName(field(edition, 'name'));
}

String cleanBibleName(String name) => name
    .replaceAll(RegExp(r'\.(xml|json|pdf)\b', caseSensitive: false), '')
    .replaceAll(
      RegExp(
        r'\s*[·—–-]?\s*[\(\[]?\b(xml|json|pdf)\b[\)\]]?',
        caseSensitive: false,
      ),
      '',
    )
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r'[\s·—–-]+$'), '')
    .trim();
