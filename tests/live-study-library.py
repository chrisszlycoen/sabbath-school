#!/usr/bin/env python3
"""Verify the deployed multilingual library and optional real AI flow."""
import argparse
import json
from pathlib import Path
import re
import time
import urllib.parse
import urllib.request
import urllib.error


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base', required=True)
    parser.add_argument('--expected-version', default='1.6.2')
    parser.add_argument('--ai', action='store_true')
    parser.add_argument('--public', action='store_true')
    parser.add_argument('--report', type=Path)
    parser.add_argument('--ai-output', type=Path)
    args = parser.parse_args()
    report = {'library': {}, 'ai': []}

    def request(path, query=None, binary=False):
        url = args.base.rstrip('/') + path
        if query:
            url += '?' + urllib.parse.urlencode(query)
        req = urllib.request.Request(url, headers={'User-Agent': 'SabbathLight/1.6.1 (release verification)'})
        for attempt in range(2):
            try:
                with urllib.request.urlopen(req, timeout=95) as response:
                    data = response.read()
                    return data if binary else json.loads(data)
            except urllib.error.HTTPError as error:
                if error.code != 429 or attempt:
                    raise
                wait = min(60, max(1, int(error.headers.get('Retry-After', '60'))))
                print('Provider rate limit: retrying after', wait, 'seconds.', flush=True)
                time.sleep(wait)

    health = request('/api/health')
    assert health['status'] == 'ok' and health['version'] == args.expected_version
    report['backend'] = {'version': health['version'], 'sourceRevision': health['sourceRevision']}
    print('Backend version:', health['version'], health['sourceRevision'], flush=True)

    for language, count in [('rw', 13), ('en', 10), ('fr', 11), ('sw', 5)]:
        catalog = request('/api/library/v1', {'resource': 'catalog', 'language': language})
        assert catalog['version'] == 2 and len(catalog['books']) == count
        assert all(b['languageCode'] == language for b in catalog['books'])
        for book in catalog['books']:
            if book.get('rights', {}).get('status') != 'authorized':
                assert book['availability'] == 'preparing'
                continue
            assert book['availability'] == 'readable' and book['coverAvailable'] is True, book['id']
            full = request('/api/library/v1', {'resource': 'book', 'id': book['id']})['book']
            assert full['sourceSha256'] == book['sourceSha256'] and full['pageCount'] == book['pageCount']
            for page in {full['firstTextPage'], max(1, full['pageCount'] // 2), full['pageCount']}:
                content = request('/api/library/v1', {'resource': 'page', 'id': book['id'], 'page': page})
                scanned = full['format'] == 'scan'
                assert content['page']['number'] == page and content['page']['image'] is scanned
                assert isinstance(content['page']['paragraphs'], list)
                if scanned:
                    assert content['page']['paragraphs'] == []
                    image = request('/api/library/v1', {'resource': 'image', 'id': book['id'], 'page': page}, binary=True)
                    assert image[:4] == b'RIFF' and image[8:12] == b'WEBP'
                elif page == full['firstTextPage']:
                    assert content['page']['paragraphs'], book['id']
            assert all(1 <= item['page'] <= full['pageCount'] for item in full['contents'])
            if full['format'] == 'scan':
                assert full['contents'], book['id']
            cover = request('/api/library/v1', {'resource': 'cover', 'id': book['id']}, binary=True)
            assert cover[:4] == b'RIFF' and cover[8:12] == b'WEBP'
        report['library'][language] = count
        print(language, count, 'catalogue entries: authorized text/original pages and covers passed.', flush=True)
    ads = request('/api/ads/config')
    assert ads['disabled'] is True and ads['productionEnabled'] is False
    print('Production advertising remains disabled.', flush=True)
    if args.ai:
        for language in ['en', 'rw']:
            week = request('/api/sabbath-school/current', {'language': language})
            query = {'resource': 'summary', 'quarter': week['quarter']['id'], 'lesson': week['lesson']['id'],
                     'day': week.get('selectedDayId') or week['todayDayId'], 'language': language}
            result = request('/api/study/v1', query)
            assert result['language'] == language and result['aiAssisted'] is True
            assert re.search(r'<p>.+?</p>', result['contentHtml'], re.S)
            assert not re.search(r'[*`]|<h[1-6]>', result['contentHtml'])
            report['ai'].append({'operation': 'summary', 'language': language, 'model': result['model']})
            if args.ai_output:
                args.ai_output.mkdir(parents=True, exist_ok=True)
                output = args.ai_output / f'summary-{language}.json'
                output.write_text(json.dumps(result, ensure_ascii=False, indent=2)); output.chmod(0o600)
            print(language, 'summary: real provider and source review passed.', flush=True)
        week = request('/api/sabbath-school/current', {'language': 'en'})
        result = request('/api/study/v1', {'resource': 'inside-story', 'quarter': week['quarter']['id'],
                         'lesson': week['lesson']['id'], 'language': 'rw'})
        assert result['title'] == 'Amakuru y’ahandi' and result['language'] == 'rw' and result['aiAssisted'] is True
        assert re.search(r'<p>.+?</p>', result['contentHtml'], re.S) and not re.search(r'[*`]', result['contentHtml'])
        report['ai'].append({'operation': 'inside-story', 'language': 'rw', 'model': result['model']})
        if args.ai_output:
            output = args.ai_output / 'inside-story-rw.json'
            output.write_text(json.dumps(result, ensure_ascii=False, indent=2)); output.chmod(0o600)
        print('Kinyarwanda Inside Story: real provider, completeness and source review passed.', flush=True)
    if args.public:
        for path in ['/api/auth/session', '/api/notebooks', '/.env', '/api/library/v1?resource=image&id=kugana-yesu&page=2']:
            try:
                request(path)
            except urllib.error.HTTPError as error:
                assert error.code in [403, 404], (path, error.code)
            else:
                raise AssertionError('Private route or original page was exposed: ' + path)
        print('Private routes and non-scanned original pages remain unavailable.', flush=True)
    if args.report:
        args.report.write_text(json.dumps(report, indent=2) + '\n')


if __name__ == '__main__':
    main()
