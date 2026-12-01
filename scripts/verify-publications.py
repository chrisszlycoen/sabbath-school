"""Check every prepared publication page and image before publishing its catalogue."""
import argparse
import json
from pathlib import Path


def verify(root, expected_books=None, expected_pages=None, catalog_path=None):
    catalog = json.loads((catalog_path or root / 'catalog.json').read_text())
    books = catalog['books']
    if expected_books is not None:
        assert len(books) == expected_books, f'Expected {expected_books} books, found {len(books)}'
    assert len({book['id'] for book in books}) == len(books), 'Duplicate book IDs'
    page_total = image_total = 0
    for entry in books:
        identifier = entry['id']
        folder = (root / identifier).resolve()
        assert folder.is_relative_to(root.resolve()) and folder != root.resolve(), identifier
        book = json.loads((folder / 'book.json').read_text())
        for key in ['id', 'title', 'pageCount', 'format', 'sourceSha256']:
            assert book[key] == entry[key], f'{identifier}: catalogue mismatch for {key}'
        pages = book['pages']
        assert len(pages) == book['pageCount'], f'{identifier}: incorrect page count'
        assert [page['number'] for page in pages] == list(range(1, len(pages) + 1)), f'{identifier}: missing or reordered pages'
        images = {1} | {page['number'] for page in pages if page['image']}
        for page in pages:
            assert isinstance(page['paragraphs'], list), f'{identifier}: invalid page {page["number"]}'
            assert all(isinstance(text, str) for text in page['paragraphs']), identifier
            assert isinstance(page['image'], bool), identifier
            if book['format'] == 'scan':
                assert page['image'], f'{identifier}: scanned page {page["number"]} has no image'
        for number in images:
            image = folder / f'{number}.webp'
            with image.open('rb') as handle:
                header = handle.read(12)
            assert header[:4] == b'RIFF' and header[8:] == b'WEBP', f'{image}: invalid WebP'
            assert int.from_bytes(header[4:8], 'little') + 8 == image.stat().st_size, f'{image}: truncated WebP'
        page_total += len(pages)
        image_total += len(images)
        print(f'{identifier}: {len(pages)} pages, {len(images)} images checked', flush=True)
    if expected_pages is not None:
        assert page_total == expected_pages, f'Expected {expected_pages} pages, found {page_total}'
    print(f'PASS: {len(books)} books, {page_total} pages, {image_total} complete images', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--expected-books', type=int)
    parser.add_argument('--expected-pages', type=int)
    parser.add_argument('--catalog', type=Path, help='Validate a staged catalogue before publishing it')
    args = parser.parse_args()
    verify(args.root, args.expected_books, args.expected_pages, args.catalog)
