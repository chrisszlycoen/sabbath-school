"""Preserve numbered verses from the supplied full Bibiliya Yera XML."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET

IDS = 'Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra Neh Esth Job Ps Prov Eccl Song Isa Jer Lam Ezek Dan Hos Joel Amos Obad Jonah Mic Nah Hab Zeph Hag Zech Mal Matt Mark Luke John Acts Rom 1Cor 2Cor Gal Eph Phil Col 1Thess 2Thess 1Tim 2Tim Titus Phlm Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev'.split()
CHAPTERS = [50,40,27,36,34,24,21,4,31,24,22,25,29,36,10,13,10,42,150,31,12,8,66,52,5,48,12,14,4,9,1,4,7,3,3,3,2,14,3,28,16,24,21,28,16,16,13,6,6,4,4,5,3,6,4,3,1,13,5,5,3,5,1,1,1,22]


def prepare(source, output):
    raw = source.read_bytes()
    root = ET.fromstring(raw)
    books = []
    for index, book in enumerate(root.findall('BIBLEBOOK')):
        assert int(book.attrib['bnumber']) == index + 1 and index < 66, 'Book order mismatch'
        chapters = []
        for cindex, chapter in enumerate(book.findall('CHAPTER')):
            assert int(chapter.attrib['cnumber']) == cindex + 1, 'Chapter order mismatch'
            verses = []
            previous = 0
            for verse in chapter.findall('VERS'):
                number = int(verse.attrib['vnumber'])
                text = re.sub(r'\s+', ' ', ''.join(verse.itertext())).strip()
                assert number > previous and text and '\ufffd' not in text, 'Invalid verse'
                verses.append({'number': number, 'text': text})
                previous = number
            assert verses, 'Empty chapter'
            chapters.append({'number': cindex + 1, 'verses': verses})
        assert len(chapters) == CHAPTERS[index], 'Incorrect chapter count'
        books.append({'id': IDS[index], 'name': book.attrib['bname'], 'chapters': chapters})
    verse_count = sum(len(chapter['verses']) for book in books for chapter in book['chapters'])
    assert len(books) == 66 and sum(len(book['chapters']) for book in books) == 1189 and verse_count == 31167
    value = {'sourceFile': source.name, 'sourceSha256': hashlib.sha256(raw).hexdigest(), 'books': books}
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(value, ensure_ascii=False, separators=(',', ':')))
    print(f'XML validated: 66 books, 1189 chapters, {verse_count} original numbered verses; SHA-256 {value["sourceSha256"]}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=Path('bible/originals/bysb.xml'))
    parser.add_argument('--output', type=Path, default=Path('content/cache/kinyarwanda-xml.json'))
    args = parser.parse_args()
    prepare(args.source, args.output)
