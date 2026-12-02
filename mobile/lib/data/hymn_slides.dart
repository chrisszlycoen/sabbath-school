import 'api_client.dart';

bool isRefrain(Json stanza) =>
    ['chorus', 'refrain'].contains(field(stanza, 'kind').toLowerCase());

List<Json> hymnSlides(List<Json> stanzas) {
  final refrains = stanzas.where(isRefrain).toList();
  final verses = stanzas.where((s) => !isRefrain(s)).toList();
  if (verses.isEmpty) return refrains;
  return [
    for (var i = 0; i < verses.length; i++) ...[
      {...verses[i], 'verseNumber': i + 1},
      ...refrains,
    ],
  ];
}
