#!/usr/bin/env python3
"""Prepare verified original page images; no OCR or inferred book text."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import struct
import tarfile

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('prepare', ROOT / 'scripts/prepare-publications.py')
prepare = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prepare)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    editions = json.loads((ROOT / 'content/publications/editions.json').read_text())['editions']
    for edition in editions:
        if edition.get('format') != 'scan':
            continue
        identifier = edition['id']
        target = args.output / identifier
        target.mkdir(parents=True, exist_ok=True)
        source = args.cache / 'staged-editions' / identifier / 'source.pdf'
        if source.exists():
            if hashlib.sha256(source.read_bytes()).hexdigest() != edition['sourceSha256']:
                raise ValueError('Wrong source: ' + identifier)
            with ThreadPoolExecutor(max_workers=2) as pool:
                list(pool.map(lambda n: prepare.image_page(source, n, target / f'{n}.webp'), range(1, edition['pageCount'] + 1)))
        else:
            # Previously prepared originals are reused only with the exact hash.
            existing = args.cache / 'prepared-publications' / identifier
            if not (existing / 'book.json').exists():
                for archive in (args.cache / 'deployment').glob('*books-part*.tar.gz'):
                    with tarfile.open(archive) as bundle:
                        name = identifier + '/book.json'
                        if name not in bundle.getnames():
                            continue
                        metadata = json.load(bundle.extractfile(name))
                        if metadata['sourceSha256'] != edition['sourceSha256']:
                            raise ValueError('Archived source mismatch')
                        for page in range(1, edition['pageCount'] + 1):
                            with bundle.extractfile(f'{identifier}/{page}.webp') as inp, (target / f'{page}.webp').open('wb') as out:
                                shutil.copyfileobj(inp, out)
            else:
                metadata = json.loads((existing / 'book.json').read_text())
                if metadata['sourceSha256'] != edition['sourceSha256']:
                    raise ValueError('Prepared source mismatch')
                for page in range(1, edition['pageCount'] + 1):
                    shutil.copyfile(existing / f'{page}.webp', target / f'{page}.webp')
        hashes = {}
        for page in range(1, edition['pageCount'] + 1):
            raw = (target / f'{page}.webp').read_bytes()
            if raw[:4] != b'RIFF' or raw[8:12] != b'WEBP' or struct.unpack('<I', raw[4:8])[0] + 8 != len(raw):
                raise ValueError(f'Incomplete image: {identifier}:{page}')
            hashes[str(page)] = hashlib.sha256(raw).hexdigest()
        shutil.copyfile(target / '1.webp', target / 'cover.webp')
        book = {**edition, 'textValidated': False, 'imagesValidated': True,
                'imageValidation': {'method': 'source-hash-and-all-webp-files', 'sourceSha256': edition['sourceSha256']},
                'pages': [{'number': n, 'paragraphs': [], 'image': True} for n in range(1, edition['pageCount'] + 1)]}
        (target / 'book.json').write_text(json.dumps(book, ensure_ascii=False, separators=(',', ':')))
        (target / 'image-checksums.json').write_text(json.dumps(hashes, indent=2))
        print(identifier, edition['pageCount'], 'original pages verified', flush=True)

if __name__ == '__main__':
    main()
