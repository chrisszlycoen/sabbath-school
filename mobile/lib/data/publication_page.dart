import 'api_client.dart';

String _titleKey(String value) => value
    .toLowerCase()
    .replaceFirst(RegExp(r'^\s*\[\d+\]\s*'), '')
    .replaceFirst(
      RegExp(
        r'^(chapter|chapitre|sura|igice(?:\s+cya)?|umutwe)\s*\d+\s*[—–.:-]?\s*',
      ),
      '',
    )
    .replaceAll(RegExp(r'\s*\[\d+\]\s*$'), '')
    .replaceAll(RegExp(r'[\s—–.,:;!?\-]'), '');

/// Compatibility for servers that still return only the original paragraphs.
/// Source images are never passed through text cleanup.
List<Json> publicationReadingBlocks(Json book, Json page) {
  if (page['image'] == true) return [];
  if (page['blocks'] is List) return records(page['blocks']);
  final paragraphs = (page['paragraphs'] as List? ?? [])
      .map((value) => '$value')
      .toList();
  final chapters = records(book['contents']);
  final maximumPage = number(book, 'pageCount') > 0
      ? number(book, 'pageCount')
      : number(page, 'number');
  bool pageLabel(String value) {
    final arabic = int.tryParse(value);
    if (arabic != null) return arabic > 0 && arabic <= maximumPage;
    const roman = {
      'i': 1,
      'v': 5,
      'x': 10,
      'l': 50,
      'c': 100,
      'd': 500,
      'm': 1000,
    };
    final digits = value
        .toLowerCase()
        .split('')
        .map((c) => roman[c] ?? 0)
        .toList();
    var total = 0;
    for (var i = 0; i < digits.length; i++) {
      total += i + 1 < digits.length && digits[i] < digits[i + 1]
          ? -digits[i]
          : digits[i];
    }
    return total > 0 && total <= maximumPage;
  }

  String? openingHeading;
  final known = [
    field(book, 'title'),
    ...chapters.map((c) => field(c, 'title')),
  ].map(_titleKey).toSet();
  if (paragraphs.isNotEmpty) {
    final text = paragraphs.first.trim();
    final before = RegExp(
      r'^(\d{1,4}|[ivxlcdm]{1,8})\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    final after = RegExp(
      r'^(.+?)\s+(\d{1,4}|[ivxlcdm]{1,8})$',
      caseSensitive: false,
    ).firstMatch(text);
    final title =
        before != null &&
            pageLabel(before[1]!) &&
            known.contains(_titleKey(before[2]!))
        ? before[2]
        : after != null &&
              pageLabel(after[2]!) &&
              known.contains(_titleKey(after[1]!))
        ? after[1]
        : null;
    if (title != null) {
      paragraphs.removeAt(0);
      for (final chapter in chapters) {
        if (number(chapter, 'page') == number(page, 'number') &&
            _titleKey(field(chapter, 'title')) == _titleKey(title)) {
          openingHeading = field(chapter, 'title');
          break;
        }
      }
    }
  }
  if (paragraphs.isNotEmpty &&
      RegExp(
        r'^(\d{1,4}|[ivxlcdm]{1,8})$',
        caseSensitive: false,
      ).hasMatch(paragraphs.last.trim()) &&
      pageLabel(paragraphs.last.trim())) {
    paragraphs.removeLast();
  }
  return [
    if (openingHeading != null) {'kind': 'heading', 'text': openingHeading},
    for (final text in paragraphs)
      {
        'kind':
            chapters.any(
              (c) =>
                  number(c, 'page') == number(page, 'number') &&
                  _titleKey(field(c, 'title')) == _titleKey(text),
            )
            ? 'heading'
            : 'paragraph',
        'text':
            chapters.any(
              (c) =>
                  number(c, 'page') == number(page, 'number') &&
                  _titleKey(field(c, 'title')) == _titleKey(text),
            )
            ? text
                  .replaceFirst(RegExp(r'^\s*\[\d+\]\s*'), '')
                  .replaceFirst(RegExp(r'\s*\[\d+\]\s*$'), '')
                  .trim()
            : text.replaceAll(RegExp(r'[ \t]{2,}'), ' ').trim(),
      },
  ];
}
