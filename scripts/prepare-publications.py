"""Prepare only the explicitly supplied PDFs. Keep source wording; never OCR or translate it.

Usage: python3 scripts/prepare-publications.py --source /path/to/Bible --output /tmp/rcasda-publications
Requires Poppler, pypdf and Pillow. Generated content stays outside Git.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
from PIL import Image
from pypdf import PdfReader

BOOKS = [
    ('kugana-yesu', 'KUGANA YESU.pdf', 'Kugana Yesu', 'Ellen G. White'),
    ('uwifuzwa-ibihe-byose', 'UWIFUZWA IBIHE BYOSE.pdf', 'Uwifuzwa Ibihe Byose', 'Ellen G. White'),
    ('abakurambere-n-abahanuzi', 'ABAKURAMBERE N_ABAHANUZI.pdf', "Abakurambere n’Abahanuzi", 'Ellen G. White'),
    ('abahanuzi-n-abami', 'ABAHANUZI N_ABAMI.pdf', "Abahanuzi n’Abami", 'Ellen G. White'),
    ('ibyakozwe-n-intumwa', 'IBYAKOZWE N_INTUMWA.pdf', "Ibyakozwe n’Intumwa", 'Ellen G. White'),
    ('intambara-ikomeye', 'INTAMBARA IKOMEYE.pdf', 'Intambara Ikomeye', 'Ellen G. White'),
    ('uburezi', 'UBUREZI.pdf', 'Uburezi', 'Ellen G. White'),
    ('ubutumwa-ku-basore', 'UBUTUMWA KU BASORE.pdf', 'Ubutumwa ku Basore', 'Ellen G. White'),
    ('ibyaduka', "IBYADUKA BYO MU MINSI Y'IMPERUKA.pdf", "Ibyaduka byo mu Minsi y’Imperuka", 'Ellen G. White'),
    ('ibyo-abadiventiste-bizera', "IBYO ABADIVENTISTE B'UMUNSI WA KARINDWI BIZERA.pdf", "Ibyo Abadiventiste b’Umunsi wa Karindwi Bizera", ''),
    ('danyeli-ibyahishuwe-hands', "Danyeli n'Ibyahishuwe (cyanditswe na A.L Hands).pdf", "Danyeli n’Ibyahishuwe", 'A. L. Hands'),
    ('daniyeli-ibyahishuwe-smith', "UBUSOBANURO BWA DANIYELI N'IBYAHISHUWE (cyanditswe na Uriah Smith).pdf", "Ubusobanuro bwa Daniyeli n’Ibyahishuwe", 'Uriah Smith'),
    ('amasengesho-2025', 'TEN DAYS OF PRAYER 2025 KINYARWANDA.pdf', "Iminsi Icumi y’Amasengesho · 2025", ''),
]

def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(',', ':')))

def text_pages(pdf, count):
    raw = subprocess.check_output(['pdftotext', '-layout', str(pdf), '-']).decode('utf-8')
    pages = raw.split('\f')
    if pages and not pages[-1].strip():
        pages.pop()
    if len(pages) != count:
        raise ValueError(f'Page count mismatch: {pdf.name}: {len(pages)} != {count}')
    return pages

def image_page(pdf, number, target, size=2200):
    if target.exists():
        return
    raw = subprocess.check_output(['pdftoppm', '-f', str(number), '-l', str(number), '-scale-to', str(size), '-singlefile', '-png', str(pdf)])
    with Image.open(io.BytesIO(raw)) as image:
        image.convert('RGB').save(target, 'WEBP', quality=85, method=4)

def paragraphs(text):
    # Retain every printed word and hyphen; join visual line wraps only.
    return [' '.join(line.strip() for line in block.splitlines()).strip()
            for block in re.split(r'\n\s*\n', text.strip()) if block.strip()]

def prepare_book(source, output, record):
    identifier, filename, title, author = record
    pdf = source / filename
    reader = PdfReader(pdf)
    count = len(reader.pages)
    pages = text_pages(pdf, count)
    substantive = sum(len(re.sub(r'\s', '', page)) > 150 for page in pages)
    scanned = substantive < count * .5
    target = output / identifier
    target.mkdir(parents=True, exist_ok=True)
    prepared = []
    tasks = []
    contents = []
    for number, text in enumerate(pages, 1):
        is_scan = scanned or len(re.sub(r'\s', '', text)) < 50
        if is_scan or number == 1:
            tasks.append((number, target / f'{number}.webp'))
        prepared.append({'number': number, 'paragraphs': [] if is_scan else paragraphs(text), 'image': is_scan})
        lines = [line.strip() for line in text.splitlines() if line.strip()]
        # Chapters are only indexed when the actual printed heading names one.
        for index, line in enumerate(lines[:6]):
            if re.match(r'^(IGICE|Igice)\s+(cya\s+)?[0-9IVXLC]+\b', line) and not re.search(r'\.{3,}', line):
                label = line
                if re.fullmatch(r'(IGICE|Igice)\s+(cya\s+)?[0-9IVXLC]+[.:]?\s*', line) and index + 1 < len(lines):
                    label += ' · ' + lines[index+1]
                contents.append({'page': number, 'title': label})
                break
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(lambda task: image_page(pdf, task[0], task[1]), tasks))
    metadata = {'id': identifier, 'title': title, 'author': author, 'languageCode': 'rw',
                'pageCount': count, 'format': 'scan' if scanned else 'text',
                'sourceFile': filename, 'sourceSha256': hashlib.sha256(pdf.read_bytes()).hexdigest(),
                'contents': contents}
    write_json(target / 'book.json', {**metadata, 'pages': prepared})
    print(f'{title}: {count} pages, {len(tasks)} original page images, {len(contents)} chapter headings', flush=True)
    return metadata

def prepare_hymnal(source, output):
    pdf = source / 'indirimbo' / 'Indirimbo Zo Guhimbaza Imana 500.pdf'
    count = len(PdfReader(pdf).pages)
    pages = text_pages(pdf, count)
    hymns = []
    current = None
    for number, text in enumerate(pages, 1):
        if not 10 <= number <= 550:
            continue
        lines = [re.sub(r'[ \t]+', ' ', line).strip() for line in text.splitlines() if line.strip()]
        header = re.match(r'^(\d{1,3})\s+(.+)$', lines[0]) if lines else None
        if header and 1 <= int(header[1]) <= 500:
            current = {'number': int(header[1]), 'title': header[2], 'pages': [], 'lines': []}
            hymns.append(current)
        if current:
            current['pages'].append(number)
            current['lines'].extend(lines)
    for hymn in hymns:
        stanzas = []
        active = None
        for line in hymn.pop('lines'):
            verse = re.match(r'^\d{1,2}\.\s+(.+)', line)
            chorus = re.match(r'^(Gusubiramo|Refrain)\s*:?\s*(.*)', line, re.I)
            if verse or chorus:
                active = {'kind': 'chorus' if chorus else 'verse', 'text': (chorus[2] if chorus else verse[1]).strip()}
                stanzas.append(active)
            elif active and not re.match(r'^\d{1,4}$|^(Fine|D\.?S\.?|Dal Segno|Chorus)\s*$', line, re.I):
                active['text'] += '\n' + line
        hymn['stanzas'] = [stanza for stanza in stanzas if stanza['text']]
        hymn['firstLine'] = hymn['stanzas'][0]['text'].splitlines()[0] if hymn['stanzas'] else ''
    numbers = [h['number'] for h in hymns]
    if sorted(numbers) != list(range(1, 501)) or any(not h['firstLine'] for h in hymns):
        missing = sorted(set(range(1, 501)) - set(numbers))
        raise ValueError(f'Hymnal validation failed: {len(hymns)} hymns; missing {missing}; empty {[h["number"] for h in hymns if not h["firstLine"]]}')
    write_json(output / 'kinyarwanda-hymnal.json', {'title': 'Indirimbo zo Guhimbaza Imana', 'languageCode': 'rw', 'pageCount': count, 'sourceFile': pdf.name, 'sourceSha256': hashlib.sha256(pdf.read_bytes()).hexdigest(), 'hymns': hymns})
    print(f'Hymnal: all 500 numbers present; {sum(len(h["stanzas"]) for h in hymns)} stanzas', flush=True)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    prepare_hymnal(args.source, args.output)
    books = [prepare_book(args.source, args.output, book) for book in BOOKS]
    write_json(args.output / 'catalog.json', {'version': 1, 'books': books})

if __name__ == '__main__':
    main()
