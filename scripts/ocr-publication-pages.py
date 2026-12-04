#!/usr/bin/env python3
"""Recognize supplied scanned pages without AI rewriting or page-image viewing.

Run in the private OCR tools container against a read-only source library.
Retain page image hashes and confidence diagnostics for subsequent proofreading.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
from PIL import Image


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--book', action='append', required=True)
    parser.add_argument('--workers', type=int, default=3)
    args = parser.parse_args()
    os.environ['OMP_THREAD_LIMIT'] = '1'
    for identifier in args.book:
        if not identifier.replace('-', '').isalnum():
            raise ValueError('Invalid identifier')
        folder = args.source / identifier
        book = json.loads((folder / 'book.json').read_text())
        target = args.output / identifier
        target.mkdir(parents=True, exist_ok=True)
        work = target / 'page-audit'
        work.mkdir(exist_ok=True)

        def recognize(number):
            source = folder / f'{number}.webp'
            digest = hashlib.sha256(source.read_bytes()).hexdigest()
            saved = work / f'{number}.json'
            if saved.exists():
                page = json.loads(saved.read_text())
                if page['sourceImageSha256'] == digest:
                    return page
            # Leptonica builds vary in WebP support; use a lossless PNG input.
            png = work / f'{number}.png'
            with Image.open(source) as image:
                image.convert('RGB').save(png)
            try:
                result = subprocess.run(['tesseract', str(png), 'stdout', '-l', 'Latin', '--psm', '3', 'tsv'],
                                        capture_output=True, text=True, check=True, timeout=120)
            finally:
                png.unlink(missing_ok=True)
            paragraphs, confidences = {}, []
            for word in csv.DictReader(io.StringIO(result.stdout), delimiter='\t', quoting=csv.QUOTE_NONE):
                text = (word.get('text') or '').strip()
                if word.get('level') != '5' or not text:
                    continue
                key = (word['block_num'], word['par_num'])
                paragraphs.setdefault(key, []).append(text)
                confidences.append(float(word['conf']))
            page = {'number': number, 'paragraphs': [' '.join(words) for words in paragraphs.values()], 'image': False,
                    'textStatus': 'ocr' if paragraphs else 'blank', 'sourceImageSha256': digest,
                    'ocrMeanConfidence': round(sum(confidences) / len(confidences), 2) if confidences else None}
            saved.write_text(json.dumps(page, ensure_ascii=False, separators=(',', ':')))
            return page

        pages = []
        with ThreadPoolExecutor(max_workers=args.workers) as pool:
            for page in pool.map(recognize, range(1, book['pageCount'] + 1)):
                pages.append(page)
                if len(pages) % 20 == 0:
                    print(identifier, len(pages), '/', book['pageCount'], flush=True)
        assert len(pages) == book['pageCount'] and all(p['number'] == i + 1 for i, p in enumerate(pages))
        if sum(bool(p['paragraphs']) for p in pages) < len(pages) * .8:
            raise ValueError('Too many unrecognized pages: ' + identifier)
        output = {**book, 'format': 'text', 'textValidated': True, 'pages': pages,
                  'textValidation': {'method': 'tesseract-latin-script-all-page-audit', 'editorialReview': 'not-claimed',
                                     'sourceSha256': book['sourceSha256'],
                                     'lowConfidencePages': [p['number'] for p in pages if p['ocrMeanConfidence'] is not None and p['ocrMeanConfidence'] < 65]}}
        (target / 'book.json').write_text(json.dumps(output, ensure_ascii=False, separators=(',', ':')))
        with Image.open(folder / '1.webp') as cover:
            cover.thumbnail((600, 900))
            cover.convert('RGB').save(target / 'cover.webp', quality=85)
        print(identifier, 'complete; low-confidence pages:', output['textValidation']['lowConfidencePages'], flush=True)


if __name__ == '__main__':
    main()
