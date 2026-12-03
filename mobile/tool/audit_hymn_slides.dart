import 'dart:convert';
import 'dart:io';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/hymn_slides.dart';

void main(List<String> args) {
  if (args.length != 1) {
    throw ArgumentError('Pass the private hymn-only JSONL audit file');
  }
  final rows = File(
    args.single,
  ).readAsLinesSync().map((line) => jsonDecode(line) as Json).toList();
  final changes = <String>[];
  final expected = <String, List<int>>{
    'sda-hymnal-rw:51': [0, 1, 2, 1, 3, 1, 4, 5],
    'sda-hymnal-rw:239': [0, 1, 2, 1, 3, 1, 4, 1, 5, 6],
    'sda-hymnal-rw:354': [0, 1, 2, 1, 3, 1, 4, 5],
    'sda-hymnal-en:593': [0, 1, 2, 3, 4, 5],
  };
  for (final hymn in rows) {
    final stanzas = records(hymn['stanzas']);
    final refrains = stanzas.where(isRefrain).toList();
    final verses = stanzas.where((s) => !isRefrain(s)).toList();
    final before = verses.isEmpty
        ? refrains
        : [
            for (final verse in verses) ...[verse, ...refrains],
          ];
    final after = hymnSlides(
      stanzas,
      collection: field(hymn, 'collection'),
      hymnNumber: number(hymn, 'number'),
    );
    final key = '${hymn['collection']}:${hymn['number']}';
    if (jsonEncode(before.map((s) => s['text']).toList()) !=
        jsonEncode(after.map((s) => s['text']).toList())) {
      changes.add(key);
    }
    for (final stanza in stanzas) {
      if (!after.any((slide) => slide['text'] == stanza['text'])) {
        throw StateError('Dropped original stanza in $key');
      }
    }
    if (expected.containsKey(key)) {
      final orders = after.map((slide) => number(slide, 'order')).toList();
      if (jsonEncode(orders) != jsonEncode(expected[key])) {
        throw StateError('Wrong sequence for $key: $orders');
      }
      stdout.writeln('$key: corrected order $orders');
    } else if (changes.contains(key)) {
      throw StateError('Unexpected presentation change in $key');
    }
  }
  if (changes.length != expected.length) {
    throw StateError('Unexpected changed hymn count: $changes');
  }
  stdout.writeln(
    'Audited ${rows.length} entries: ${changes.length} corrected, ${rows.length - changes.length} unchanged; every original text block preserved.',
  );
}
