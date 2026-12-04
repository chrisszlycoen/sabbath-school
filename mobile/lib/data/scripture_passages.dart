import 'api_client.dart';
import 'scripture_reference.dart';

Json? matchingScriptureBook(List<Json> books, String usfm) {
  final names = scriptureBooks[usfm]!.map((name) => name.toLowerCase()).toSet();
  return books
      .where(
        (book) =>
            book['id'] == usfm ||
            book['id'] == scriptureDatabaseIds[usfm] ||
            names.contains(field(book, 'name').toLowerCase()),
      )
      .firstOrNull;
}

/// Resolve every requested range completely or fail; never return a partial set.
Future<List<Json>> readScripturePassages(
  ApiClient api,
  String language,
  String edition,
  List<Json> books,
  List<ScripturePassage> references,
) async {
  if (references.isEmpty || references.length > 200) {
    throw const ApiFailure('CONTENT_UNAVAILABLE');
  }
  final chapters = <String, Future<Json>>{};
  return Future.wait(
    references.map((reference) async {
      final book = matchingScriptureBook(books, reference.book);
      if (book == null ||
          reference.chapter < 1 ||
          reference.chapter > number(book, 'chapterCount')) {
        throw const ApiFailure('CONTENT_UNAVAILABLE');
      }
      final data = await (chapters['${book['id']}:${reference.chapter}'] ??= api
          .read('chapter', language, {
            'translation': edition,
            'book': field(book, 'id'),
            'bookName': field(book, 'name'),
            'chapter': '${reference.chapter}',
          }));
      final all = records(data['verses']);
      final selected = all
          .where(
            (verse) =>
                (reference.firstVerse == null ||
                    number(verse, 'number') >= reference.firstVerse!) &&
                (reference.lastVerse == null ||
                    number(verse, 'number') <= reference.lastVerse!),
          )
          .toList();
      if (selected.isEmpty ||
          (reference.firstVerse != null &&
              number(selected.first, 'number') != reference.firstVerse) ||
          (reference.lastVerse != null &&
              number(selected.last, 'number') != reference.lastVerse)) {
        throw const ApiFailure('CONTENT_UNAVAILABLE');
      }
      final first = number(selected.first, 'number'),
          last = number(selected.last, 'number');
      if (selected.length != last - first + 1) {
        throw const ApiFailure('CONTENT_UNAVAILABLE');
      }
      return <String, dynamic>{
        'kind': 'verse',
        'translation': edition,
        'preserveEdition': true,
        'language': language,
        'book': field(book, 'id'),
        'bookName': field(book, 'name'),
        'chapter': reference.chapter,
        'firstVerse': first,
        'lastVerse': last,
        'label':
            '${book['name']} ${reference.chapter}:$first${last == first ? '' : '–$last'}',
        'text': selected.map((v) => '${v['number']}  ${v['text']}').join('\n'),
      };
    }),
  );
}
