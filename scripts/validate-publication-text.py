#!/usr/bin/env python3
"""Prepare authorized embedded-text editions, preserving every extracted page.

Structural/source validation is recorded separately from native-language review.
No source PDF is copied into the deployable output. No OCR or text is invented.
"""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import shutil
from pypdf import PdfReader

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('prepare', ROOT / 'scripts/prepare-publications.py')
prepare = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prepare)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--staged', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    editions = json.loads((ROOT / 'content/publications/editions.json').read_text())['editions']
    report = []
    for edition in editions:
        source = args.staged / edition['id'] / 'source.pdf'
        if not source.exists():
            continue
        rights = edition['rights']
        if rights.get('status') != 'authorized' or rights.get('appRedistribution') is not True:
            raise ValueError('Edition is not authorized: ' + edition['id'])
        if hashlib.sha256(source.read_bytes()).hexdigest() != edition['sourceSha256']:
            raise ValueError('Source hash mismatch: ' + edition['id'])
        reader = PdfReader(source)
        if len(reader.pages) != edition['pageCount']:
            raise ValueError('Page count mismatch: ' + edition['id'])
        raw = prepare.text_pages(source, edition['pageCount'])
        pages, chapters, image_only = [], [], []
        for number, text in enumerate(raw, 1):
            paragraphs = prepare.paragraphs(text)
            # Includes short headings and printed page numbers previously lost
            # to the 50-character threshold. Joining visual wraps loses no words.
            if ''.join(''.join(paragraphs).split()) != ''.join(text.split()):
                raise ValueError(f'Extracted words differ: {edition["id"]}:{number}')
            resources = reader.pages[number - 1].get('/Resources', {})
            if hasattr(resources, 'get_object'):
                resources = resources.get_object()
            objects = resources.get('/XObject', {})
            if hasattr(objects, 'get_object'):
                objects = objects.get_object()
            has_image = any(v.get_object().get('/Subtype') == '/Image' for v in objects.values())
            if not paragraphs and has_image:
                image_only.append(number)
            pages.append({'number': number, 'paragraphs': paragraphs, 'image': False,
                          'textStatus': 'extracted' if paragraphs else 'illustration' if has_image else 'blank'})
            for line in text.splitlines()[:8]:
                if re.match(r'^\s*(?:Chapter|Chapitre|Sura|Igice)\s+(?:cya\s+)?[0-9IVXLC]+(?:\b|[.—–:])', line, re.I) and not re.search(r'(?:\.\s*){3,}', line):
                    chapters.append({'page': number, 'title': line.strip()})
                    break
        target = args.output / edition['id']
        target.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(args.staged / edition['id'] / 'cover.webp', target / 'cover.webp')
        metadata = {**edition, 'format': 'text', 'contents': chapters, 'textValidated': True,
                    'textValidation': {'method': 'embedded-layer-word-and-page-comparison',
                                       'sourceSha256': edition['sourceSha256'], 'editorialReview': 'not-claimed'},
                    'pages': pages}
        (target / 'book.json').write_text(json.dumps(metadata, ensure_ascii=False, separators=(',', ':')))
        report.append({'id': edition['id'], 'pages': len(pages), 'imageOnlyPages': image_only,
                       'sourceSha256': edition['sourceSha256']})
        print(edition['id'], len(pages), 'pages; image-only:', image_only, flush=True)
    (args.output / 'text-validation-report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(sum(r['pages'] for r in report), 'pages compared against exact PDFs; no PDFs copied into deployment output.')


if __name__ == '__main__':
    main()
