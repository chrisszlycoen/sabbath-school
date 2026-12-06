import 'package:flutter_test/flutter_test.dart';
import 'package:rca_sda_mobile/data/publication_page.dart';

void main() {
  test(
    'old server print headers are omitted without changing the source paragraph',
    () {
      final book = {
        'title': 'Prophets and Kings',
        'contents': [
          {'title': 'Introduction—The Vineyard of the Lord', 'page': 11},
        ],
      };
      final body = 'Through the depths. Psalm 105:26, 27; 106:9. [17]';
      expect(
        publicationReadingBlocks(book, {
          'number': 12,
          'paragraphs': ['viii                       Prophets and Kings', body],
        }),
        [
          {'kind': 'paragraph', 'text': body},
        ],
      );
      expect(
        publicationReadingBlocks(book, {
          'number': 13,
          'paragraphs': [
            'Introduction—The Vineyard of the Lord             ix',
            body,
          ],
        }),
        [
          {'kind': 'paragraph', 'text': body},
        ],
      );
    },
  );
  test(
    'a true chapter opening receives heading style, not a continuation header',
    () {
      final blocks = publicationReadingBlocks(
        {
          'title': 'Book',
          'contents': [
            {'title': 'Chapter 2—A New Beginning', 'page': 20},
          ],
        },
        {
          'number': 20,
          'paragraphs': ['Chapter 2—A New Beginning', 'Source wording.'],
        },
      );
      expect(blocks.first['kind'], 'heading');
      expect(blocks.last['text'], 'Source wording.');
    },
  );
  test('original scanned pages never become text blocks', () {
    expect(
      publicationReadingBlocks(
        {'title': 'Original'},
        {
          'number': 1,
          'image': true,
          'paragraphs': ['Printed page'],
        },
      ),
      isEmpty,
    );
  });
}
