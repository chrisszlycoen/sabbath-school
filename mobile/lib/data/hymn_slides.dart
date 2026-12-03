import 'api_client.dart';

bool isRefrain(Json stanza) =>
    ['chorus', 'refrain'].contains(field(stanza, 'kind').toLowerCase());

/// The supplied English 593 has six alternating verse/refrain blocks, but its
/// first three source IDs are negative. Those IDs were imported as choruses.
/// Correct only the labels; preserve every published block and its order.
List<Json> hymnStanzas(
  List<Json> stanzas, {
  String collection = '',
  int? hymnNumber,
}) => collection == 'sda-hymnal-en' && hymnNumber == 593 && stanzas.length == 6
    ? [
        for (var i = 0; i < stanzas.length; i++)
          {...stanzas[i], 'kind': i.isEven ? 'verse' : 'chorus'},
      ]
    : stanzas;

/// Printed instructions such as "Ibice 1, 2, 3:", "Igice 4:" or "1,2,3:"
/// belong to a chorus, rather than being additional sung verses.
Set<int>? _refrainVerses(Json stanza, int verseCount) {
  final match = RegExp(
    r'^(?:(?:Ibice|Igice|Verses?|Stanzas?)\s+)?(\d+(?:\s*(?:,|[-–—])\s*\d+)*)\s*:',
    caseSensitive: false,
  ).firstMatch(field(stanza, 'text').trimLeft());
  if (match == null) return null;
  final result = <int>{};
  for (final item in match[1]!.split(',')) {
    final range = item.trim().split(RegExp('[-–—]'));
    final first = int.parse(range.first.trim());
    final last = int.parse(range.last.trim());
    if (first < 1 || last > verseCount || first > last) return null;
    for (var number = first; number <= last; number++) {
      result.add(number);
    }
  }
  return result;
}

List<Json> hymnSlides(
  List<Json> source, {
  String collection = '',
  int? hymnNumber,
}) {
  final stanzas = hymnStanzas(
    source,
    collection: collection,
    hymnNumber: hymnNumber,
  );
  final refrains = stanzas.where(isRefrain).toList();
  final verses = stanzas.where((s) => !isRefrain(s)).toList();
  if (verses.isEmpty) return refrains;
  final targets = {
    for (final refrain in refrains)
      refrain: _refrainVerses(refrain, verses.length),
  };
  final unscoped = refrains
      .where((refrain) => targets[refrain] == null)
      .toList();
  final slides = <Json>[];
  var previous = <Json>[];
  var verseNumber = 0;
  for (var i = 0; i < stanzas.length; i++) {
    final stanza = stanzas[i];
    if (isRefrain(stanza)) continue;
    verseNumber++;
    slides.add({...stanza, 'verseNumber': verseNumber});
    final following = <Json>[];
    for (var j = i + 1; j < stanzas.length && isRefrain(stanzas[j]); j++) {
      if (targets[stanzas[j]] == null) following.add(stanzas[j]);
    }
    if (following.isNotEmpty) previous = following;
    final explicit = refrains
        .where((refrain) => targets[refrain]?.contains(verseNumber) ?? false)
        .toList();
    if (explicit.isNotEmpty) {
      slides.addAll(explicit);
    } else if (unscoped.length == 1) {
      slides.add(unscoped.single);
    } else if (previous.isNotEmpty) {
      slides.addAll(previous);
    } else if (unscoped.isNotEmpty) {
      // Unclear multi-chorus arrangements retain their printed order instead
      // of guessing that every chorus belongs to every verse.
      var number = 0;
      return [
        for (final block in stanzas)
          isRefrain(block) ? block : {...block, 'verseNumber': ++number},
      ];
    }
  }
  return slides;
}
