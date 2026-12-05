"""Extract original PDF wording and resolve contents to physical PDF pages.

Never infer a page offset from a printed contents number. Embedded destinations
take priority; fallback headings must occur in the body of the destination page.
"""
import re
import subprocess
import unicodedata
import xml.etree.ElementTree as ET


CHAPTER = re.compile(
    r'^(?:i?gice(?:\s+cya)?|umutwe|icyigisho(?:\s+cya)?|icyigwa(?:\s+cya)?|chapter|chapitre|sura)\s*'
    r'(?:\d+|[IVXLCDM]+)(?=\b|[.—–:])', re.I)
LEADERS = re.compile(r'\s*[.·…-]{2,}\s*\d*\s*$')
TOC_ROW = re.compile(r'^\s*(.+?)\s*[.·…-]{3,}\s*(\d+)\s*$')
LIGATURES = str.maketrans({'ﬀ': 'ff', 'ﬁ': 'fi', 'ﬂ': 'fl', 'ﬃ': 'ffi', 'ﬄ': 'ffl'})


def clean_text(text):
    # These characters encode layout, not missing religious wording. Keep
    # unknown glyphs visible in the private extraction and flag them for review.
    text = unicodedata.normalize('NFC', text.translate(LIGATURES))
    text = re.sub(r'\u00ad\s*\n\s*', '', text)
    return text.replace('\u00ad', '').replace('\u00a0', ' ').replace('\u200b', '')


def clean_title(title):
    return LEADERS.sub('', ' '.join(clean_text(title).split())).strip()


def quality_issues(text):
    issues = set()
    for char in text:
        category = unicodedata.category(char)
        if char == '\ufffd' or category in {'Co', 'Cs', 'Cn'}:
            issues.add(f'unknown-glyph-U+{ord(char):04X}')
        elif category == 'Cc' and char not in '\n\r\t':
            issues.add(f'control-U+{ord(char):04X}')
    if 'Ã' in text or 'â€' in text or 'Â ' in text:
        issues.add('possible-mojibake')
    return sorted(issues)


def text_pages(pdf, count):
    raw = subprocess.check_output(['pdftotext', '-layout', '-enc', 'UTF-8', str(pdf), '-']).decode('utf-8')
    pages = raw.split('\f')
    if pages and not pages[-1].strip():
        pages.pop()
    if len(pages) != count:
        raise ValueError(f'PDF page count mismatch: {len(pages)} != {count}')
    return [clean_text(page) for page in pages]


def paragraphs(text):
    return [' '.join(line.strip() for line in block.splitlines()).strip()
            for block in re.split(r'\n\s*\n', text.strip()) if block.strip()]


def _key(text):
    return re.sub(r'[^\w]+', '', clean_title(text).casefold())


def _fallback_headings(pages):
    result = []
    for number, text in enumerate(pages, 1):
        lines = [line.strip() for line in text.splitlines() if line.strip()]
        # A contents page has multiple headings or leaders; it is not a chapter.
        if (sum(bool(CHAPTER.match(line)) for line in lines) > 2 or
                sum(bool(TOC_ROW.match(line)) for line in lines) >= 3):
            continue
        for index, line in enumerate(lines):
            if not CHAPTER.match(line) or LEADERS.search(line):
                continue
            # Reject body references such as "chapter 8:19" and lower-case
            # sentences beginning "chapter 8, of which ...".
            if line[:1].islower() or re.match(r'^chapter\s+\d+\s*[:,]', line, re.I):
                continue
            title = line
            # Some editions put the chapter title on one or two separate lines.
            tail = []
            for value in lines[index + 1:index + 4]:
                if not value.isupper() or CHAPTER.match(value) or re.fullmatch(r'\d+', value):
                    break
                tail.append(value)
            if tail:
                title += (' — ' if CHAPTER.fullmatch(line.rstrip(' .:—–-')) else ' ') + ' '.join(tail)
            result.append({'page': number, 'title': clean_title(title), 'level': 0,
                           'destinationSource': 'page-heading'})
    # Repeated running headers must not masquerade as new chapters.
    seen = set()
    return [entry for entry in result if not (_key(entry['title']) in seen or seen.add(_key(entry['title'])))]


def _linked_contents(reader, pages, pdf):
    """Use printed TOC hyperlink rectangles and their embedded destinations."""
    limit = min(30, len(pages))
    candidates = [i for i in range(limit) if len(reader.pages[i].get('/Annots', [])) >= 3
                  and sum(bool(TOC_ROW.match(line)) for line in pages[i].splitlines()) >= 3]
    if not candidates:
        return []
    raw = subprocess.check_output(['pdftotext', '-bbox', '-f', '1', '-l', str(max(candidates) + 1), str(pdf), '-'])
    xml = ET.fromstring(raw)
    xml_pages = xml.findall('.//{*}page')
    destinations = {(page.indirect_reference.idnum, page.indirect_reference.generation): i + 1
                    for i, page in enumerate(reader.pages)}
    contents = []
    for index in candidates:
        page = reader.pages[index]
        height = float(page.mediabox.height)
        for reference in page['/Annots']:
            link = reference.get_object()
            action = link.get('/A', {})
            if hasattr(action, 'get_object'):
                action = action.get_object()
            if action and action.get('/S') != '/GoTo':
                continue
            dest = link.get('/Dest') or action.get('/D')
            if isinstance(dest, str):
                destination = reader.named_destinations.get(dest)
                target = reader.get_destination_page_number(destination) + 1 if destination else None
            elif isinstance(dest, list) and dest and hasattr(dest[0], 'idnum'):
                target = destinations.get((dest[0].idnum, dest[0].generation))
            else:
                continue
            if not target or '/Rect' not in link:
                continue
            left, bottom, right, top = map(float, link['/Rect'])
            words = []
            for word in xml_pages[index].findall('.//{*}word'):
                x = (float(word.get('xMin')) + float(word.get('xMax'))) / 2
                y = height - (float(word.get('yMin')) + float(word.get('yMax'))) / 2
                if left - 2 <= x <= right + 2 and bottom - 2 <= y <= top + 2:
                    words.append(word)
            raw_title = ''
            previous_word = None
            for word in words:
                separator = ' '
                if previous_word is not None:
                    gap = float(word.get('xMin')) - float(previous_word.get('xMax'))
                    glyph_height = float(word.get('yMax')) - float(word.get('yMin'))
                    same_line = abs(float(word.get('yMax')) - float(previous_word.get('yMax'))) < glyph_height / 2
                    if same_line and gap < max(1, glyph_height * .12):
                        separator = ''
                raw_title += (separator if raw_title else '') + (word.text or '')
                previous_word = word
            title = clean_title(raw_title)
            complete = bool(TOC_ROW.match(raw_title))
            if not CHAPTER.fullmatch(title.rstrip(' .:—–-')):
                title = re.sub(r'\s+\d+\s*$', '', title)
            if not title or title.isdigit():
                continue
            new_heading = CHAPTER.match(title) or re.match(r'^(UMUGABANE|PART|SECTION)\b', title, re.I)
            previous = contents[-1] if contents else None
            verified_wrap = (previous and (CHAPTER.match(previous['title']) or
                             re.match(r'^(UMUGABANE|PART|SECTION)\b', previous['title'], re.I))
                             and _key(previous['title'] + ' ' + title) in _key(pages[target - 1]))
            heading_only = previous and CHAPTER.fullmatch(previous['title'].rstrip(' .:—–-'))
            if (previous and previous['page'] == target and not new_heading
                    and (verified_wrap or heading_only or (
                        not previous['_complete'] and previous.get('_tocPage') == index
                        and abs(previous['_bottom'] - top) <= 4))):
                previous['title'] += ' ' + title
                previous['_bottom'] = bottom
                previous['_complete'] = complete
                continue
            contents.append({'page': target, 'title': title, 'level': 0 if CHAPTER.match(title) else 1,
                             'destinationSource': 'pdf-toc-link', '_tocPage': index, '_bottom': bottom,
                             '_complete': complete, 'tocPage': index + 1})
    for chapter in contents:
        chapter.pop('_tocPage', None)
        chapter.pop('_bottom', None)
        chapter.pop('_complete', None)
    grouped = any(re.match(r'^(UMUGABANE|PART|SECTION)\b', chapter['title'], re.I) for chapter in contents)
    chapter_seen = False
    for chapter in contents:
        title = chapter['title']
        if re.match(r'^(UMUGABANE|PART|SECTION)\b', title, re.I):
            chapter['level'] = 0
        elif CHAPTER.match(title) or re.match(r'^\d{1,2}\s*[.\-—]', title):
            chapter_seen = True
            chapter['level'] = 1 if grouped else 0
        else:
            chapter['level'] = (2 if grouped else 1) if chapter_seen else 0
    return contents


def _matched_toc_contents(pages):
    """Resolve printed entries by finding their actual body heading, never by offset."""
    toc_pages = {i for i, page in enumerate(pages[:30])
                 if sum(bool(TOC_ROW.match(line)) for line in page.splitlines()) >= 3}
    entries = []
    for index in sorted(toc_pages):
        for line in pages[index].splitlines():
            row = TOC_ROW.match(line)
            if row and len(row[1].strip()) > 3:
                entries.append((clean_title(row[1]), row[2], index + 1))
    destinations = []
    for number, text in enumerate(pages, 1):
        if number - 1 in toc_pages:
            continue
        lines = [line.strip() for line in text.splitlines() if line.strip()]
        # Heading wraps may span three lines. Search short windows in the body.
        windows = {_key(' '.join(lines[i:i + width])) for i in range(len(lines)) for width in (1, 2, 3)}
        destinations.append((number, windows))
    result, previous_page = [], 1
    for title, label, toc_page in entries:
        needle = _key(title)
        found = next((number for number, windows in destinations
                      if number >= previous_page and needle in windows), None)
        if found:
            previous_page = found
            result.append({'page': found, 'pageLabel': label, 'title': title, 'level': 0,
                           'destinationSource': 'matched-toc-heading', 'tocPage': toc_page})
    return result


def contents_pages(pages):
    return [i + 1 for i, text in enumerate(pages[:30])
            if sum(bool(TOC_ROW.match(line)) for line in text.splitlines()) >= 3 or
            sum(bool(CHAPTER.match(line.strip())) for line in text.splitlines()) >= 3]


def extract_contents(reader, pages, pdf=None):
    contents = []
    seen = set()
    labels = reader.page_labels if '/PageLabels' in reader.trailer['/Root'] else None

    def visit(items, level=0):
        for item in items:
            if isinstance(item, list):
                visit(item, level + 1)
                continue
            title = clean_title(str(item.get('/Title', '')))
            if title.lower() == 'information about this book':
                continue
            try:
                target = reader.get_destination_page_number(item)
            except (ValueError, KeyError, TypeError):
                continue
            if target is None or not 0 <= target < len(pages) or not title:
                continue
            key = (target + 1, _key(title))
            if key in seen:
                continue
            seen.add(key)
            entry = {'page': target + 1, 'title': title, 'level': level,
                     'destinationSource': 'pdf-outline'}
            if labels:
                entry['pageLabel'] = labels[target]
            contents.append(entry)

    visit(reader.outline)
    if not contents and pdf:
        contents = _linked_contents(reader, pages, pdf)
    if not contents:
        contents = _matched_toc_contents(pages)
    if not contents:
        contents = _fallback_headings(pages)
    unique = {}
    toc_text = [(number, _key(pages[number - 1])) for number in contents_pages(pages)]
    for chapter in contents:
        if 'tocPage' not in chapter:
            needle = _key(chapter['title'])
            for number, text in toc_text:
                if needle in text:
                    chapter['tocPage'] = number
                    break
        unique.setdefault((chapter['page'], _key(chapter['title'])), chapter)
    return sorted(unique.values(), key=lambda entry: entry['page'])
