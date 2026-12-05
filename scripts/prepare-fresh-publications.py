#!/usr/bin/env python3
"""Prepare only freshly downloaded editions and emit an auditable text report.

The report distinguishes extraction checks from editorial text validation and
redistribution permission. No OCR guessing, translation, or replacement wording.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
from pypdf import PdfReader
from publication_text import contents_pages, extract_contents, paragraphs, quality_issues, text_pages


def prepare(entry, source, output):
    pdf = source / entry['sourceFile']
    digest = hashlib.sha256(pdf.read_bytes()).hexdigest()
    if entry.get('downloadStatus') != 'downloaded' or digest != entry['sourceSha256']:
        raise ValueError('A verified fresh download is required: ' + entry['id'])
    reader = PdfReader(pdf)
    raw_pages = text_pages(pdf, len(reader.pages))
    pages = []
    for number, text in enumerate(raw_pages, 1):
        issues = quality_issues(text)
        if len(re.sub(r'\s', '', text)) < 50:
            issues.append('low-text')
        pages.append({'number': number, 'paragraphs': paragraphs(text), 'image': False,
                      'textStatus': 'needs-review' if issues else 'extracted', 'issues': issues})
    contents = extract_contents(reader, raw_pages, pdf)
    scan_only = all('low-text' in page['issues'] for page in pages)
    if scan_only:
        for page in pages:
            page['paragraphs'] = []
    metadata = {**entry, 'format': 'scan' if scan_only else 'text', 'contents': contents,
                'contentsPages': contents_pages(raw_pages),
                'pageCount': len(pages), 'textValidated': False,
                'extractionVersion': 2, 'pages': pages}
    target = output / entry['id']
    target.mkdir(parents=True, exist_ok=True)
    (target / 'book.json').write_text(json.dumps(metadata, ensure_ascii=False, separators=(',', ':')))
    report = {'id': entry['id'], 'pageCount': len(pages), 'sourceSha256': digest,
              'chapters': len(contents), 'needsReview': [
                  {'page': page['number'], 'issues': page['issues']}
                  for page in pages if page['issues']],
              'textValidated': False}
    print(f"{entry['id']}: {len(pages)} pages, {len(contents)} contents links, {len(report['needsReview'])} pages to inspect", flush=True)
    return metadata, report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    entries = json.loads((args.source / 'fresh-downloads.json').read_text())['editions']
    books, reports = [], []
    for entry in entries:
        if entry.get('downloadStatus') != 'downloaded':
            continue
        metadata, report = prepare(entry, args.source, args.output)
        books.append({key: value for key, value in metadata.items() if key != 'pages'})
        reports.append(report)
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / 'catalog.json').write_text(json.dumps({'version': 2, 'books': books}, ensure_ascii=False, indent=2) + '\n')
    (args.output / 'extraction-report.json').write_text(json.dumps(reports, ensure_ascii=False, indent=2) + '\n')


if __name__ == '__main__':
    main()
