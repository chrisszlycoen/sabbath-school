#!/usr/bin/env python3
"""Stage source PDFs and embedded text privately. No public distribution grant.

Requires pypdf, Pillow and Poppler. Never uses AI to complete religious text.
Rights approval and text validation are separate, explicit release gates.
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
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=ROOT / 'content/cache/staged-editions')
    args = parser.parse_args()
    # This location is not mounted by the public library service.
    public_root = (ROOT / 'content/cache/publications').resolve()
    if args.output.resolve() == public_root or public_root in args.output.resolve().parents:
        raise SystemExit('Stage privately first; do not write unreviewed editions into the public library.')
    register = json.loads((ROOT / 'content/publications/editions.json').read_text())
    report = []
    for edition in register['editions']:
        source = args.source / edition['sourceFile']
        if not source.is_file():
            continue
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        if digest != edition['sourceSha256']:
            raise ValueError('Source edition hash mismatch: ' + edition['id'])
        target = args.output / edition['id']
        target.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target / 'source.pdf')
        pages = prepare.text_pages(source, len(PdfReader(source).pages))
        prepared = []
        for number, text in enumerate(pages, 1):
            # Blank cover pages can be image-only. Flag pages for editorial
            # inspection rather than substituting scans or invented text.
            usable = len(re.sub(r'\s', '', text)) >= 50
            prepared.append({'number': number, 'paragraphs': prepare.paragraphs(text) if usable else [],
                             'image': False, 'textStatus': 'extracted' if usable else 'needs-review'})
        prepare.image_page(source, 1, target / 'cover.webp', size=600)
        chapters = []
        for page, text in enumerate(pages, 1):
            for line in text.splitlines()[:8]:
                if re.match(r'^\s*(?:Chapter|Chapitre|Sura|Igice)\s+(?:cya\s+)?[0-9IVXLC]+(?:\b|[.—–:])', line, re.I) and not re.search(r'\.{3,}', line):
                    chapters.append({'page': page, 'title': line.strip()})
                    break
        metadata = {**edition, 'format': 'text', 'contents': chapters, 'textValidated': False,
                    'coverPage': 1, 'pages': prepared}
        (target / 'book.json').write_text(json.dumps(metadata, ensure_ascii=False, separators=(',', ':')))
        result = {'id': edition['id'], 'pages': len(pages), 'needsTextReview': sum(p['textStatus'] != 'extracted' for p in prepared),
                  'chapterHeadings': len(chapters), 'sourceSha256': digest, 'distribution': 'blocked-pending-rights-and-text-review'}
        report.append(result)
        print(f"{edition['id']}: {len(pages)} pages staged privately", flush=True)
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / 'staging-report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(f'{len(report)} editions staged. Nothing published.', flush=True)


if __name__ == '__main__':
    main()
