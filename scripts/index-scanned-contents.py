#!/usr/bin/env python3
"""Apply manually checked printed contents to original scanned page editions."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepared', type=Path)
    args = parser.parse_args()
    path = ROOT / 'content/publications/editions.json'
    register = json.loads(path.read_text())
    grouped = {}
    for row in (ROOT / 'content/publications/scanned-contents.tsv').read_text().splitlines():
        if not row or row.startswith('#'):
            continue
        fields = row.split('|')
        identifier, chapter, printed, title = fields[:4]
        if identifier == 'ubutumwa-ku-basore':
            number = int(chapter)
            page = int(printed) - 2
            toc = 5 if number <= 36 else 6 if number <= 87 else 7 if number <= 136 else 8
            title = f'Igice cya {chapter} — {title}'
        else:
            page, toc = map(int, fields[4:6])
            if chapter:
                title = f'{chapter} — {title}'
        grouped.setdefault(identifier, []).append({'title': title, 'page': page, 'pageLabel': printed, 'tocPage': toc, 'level': 0})
    for edition in register['editions']:
        if edition['id'] not in grouped:
            continue
        contents = grouped[edition['id']]
        assert all(1 <= item['page'] <= edition['pageCount'] for item in contents)
        edition['contents'] = contents
        edition['contentsPages'] = sorted({item['tocPage'] for item in contents})
        edition['contentsValidation'] = 'Manually transcribed printed contents; physical page offsets checked against original images.'
        if args.prepared:
            book_path = args.prepared / edition['id'] / 'book.json'
            book = json.loads(book_path.read_text())
            book.update({key: edition[key] for key in ('contents', 'contentsPages', 'contentsValidation')})
            book_path.write_text(json.dumps(book, ensure_ascii=False, separators=(',', ':')))
        print(edition['id'], len(contents), 'checked contents links')
    path.write_text(json.dumps(register, ensure_ascii=False, indent=2) + '\n')

if __name__ == '__main__':
    main()
