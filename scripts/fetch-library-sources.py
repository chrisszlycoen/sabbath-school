#!/usr/bin/env python3
"""Download verified PDF URLs from a manifest, without reusing local editions.

All PDF content stays outside Git. Downloads use temporary files, validate the
PDF and record its exact hash, origin and time for repeatable extraction.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import tempfile
from urllib.parse import urlsplit
from urllib.request import Request, urlopen

from pypdf import PdfReader


def download(entry, root):
    relative = Path(entry['sourceFile'])
    target = (root / relative).resolve()
    if relative.is_absolute() or not target.is_relative_to(root.resolve()):
        raise ValueError('Source path outside download folder')
    if urlsplit(entry['sourceUrl']).scheme != 'https':
        raise ValueError('Downloads require HTTPS')
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        request = Request(entry['sourceUrl'], headers={'User-Agent': 'SabbathLight-Library/1.0'})
        with urlopen(request, timeout=90) as response, tempfile.NamedTemporaryFile(
            dir=target.parent, suffix='.download', delete=False
        ) as handle:
            temporary = Path(handle.name)
            final_url = response.url
            if urlsplit(final_url).scheme != 'https':
                raise ValueError('Insecure download redirect')
            size = 0
            while chunk := response.read(1024 * 1024):
                size += len(chunk)
                if size > 200 * 1024 * 1024:
                    raise ValueError('PDF exceeds 200 MB')
                handle.write(chunk)
        if not temporary.read_bytes()[:1024].lstrip().startswith(b'%PDF-'):
            raise ValueError('Download is not a PDF')
        reader = PdfReader(temporary)
        count = len(reader.pages)
        if count < entry.get('minimumPages', 1):
            raise ValueError('Downloaded PDF is shorter than the expected book')
        digest = hashlib.sha256(temporary.read_bytes()).hexdigest()
        # Preserve an existing, different edition instead of silently replacing it.
        if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() != digest:
            raise ValueError('Destination contains a different edition; choose a new filename')
        temporary.replace(target)
        result = {**entry, 'sourceSha256': digest, 'pageCount': count,
                  'downloadedAt': datetime.now(timezone.utc).isoformat(),
                  'resolvedUrl': final_url, 'bytes': size,
                  'pdfTitle': str((reader.metadata or {}).get('/Title', '')),
                  'downloadStatus': 'downloaded'}
        print(f"{entry['id']}: downloaded {count} pages", flush=True)
        return result
    except Exception as error:
        print(f"{entry['id']}: {type(error).__name__}: {error}", flush=True)
        return {**entry, 'downloadStatus': 'failed', 'error': str(error)}
    finally:
        if temporary and temporary.exists():
            temporary.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--manifest', type=Path, required=True)
    parser.add_argument('--destination', type=Path, required=True)
    args = parser.parse_args()
    entries = json.loads(args.manifest.read_text())['editions']
    args.destination.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        results = list(pool.map(lambda entry: download(entry, args.destination), entries))
    report = args.destination / 'fresh-downloads.json'
    # Keep successful download evidence from previous batches.
    previous = json.loads(report.read_text())['editions'] if report.exists() else []
    merged = {entry['id']: entry for entry in previous}
    merged.update({entry['id']: entry for entry in results})
    report.write_text(json.dumps({'editions': list(merged.values())}, ensure_ascii=False, indent=2) + '\n')
    if any(entry['downloadStatus'] != 'downloaded' for entry in results):
        raise SystemExit(1)


if __name__ == '__main__':
    main()
