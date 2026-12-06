"""Build an attributed, offline city chooser from the GeoNames CC BY 4.0 export."""
import hashlib
import argparse
import io
import json
from pathlib import Path
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--cache-directory', type=Path, default=ROOT / 'content/cache/city-sources')
CACHE = parser.parse_args().cache_directory
CACHE.mkdir(parents=True, exist_ok=True)
BASE = 'https://download.geonames.org/export/dump/'
FILES = ['cities15000.zip', 'RW.zip', 'countryInfo.txt', 'admin1CodesASCII.txt']

def fetch(name):
    target = CACHE / name
    if not target.exists():
        with urllib.request.urlopen(BASE + name, timeout=90) as response:
            target.write_bytes(response.read())
    return name, target.read_bytes()

sources = dict(ThreadPoolExecutor(max_workers=4).map(fetch, FILES))
countries = {row[0]: row[4] for line in sources['countryInfo.txt'].decode().splitlines()
             if line and not line.startswith('#') and len(row := line.split('\t')) > 4}
regions = {row[0]: row[1] for line in sources['admin1CodesASCII.txt'].decode().splitlines()
           if len(row := line.split('\t')) >= 2}
cities = {}
for name in ['cities15000.zip', 'RW.zip']:
    with zipfile.ZipFile(io.BytesIO(sources[name])) as archive:
        text = archive.read(name.replace('.zip', '.txt')).decode()
    for line in text.splitlines():
        row = line.split('\t')
        if len(row) != 19 or row[6] != 'P' or not row[17] or row[8] not in countries:
            continue
        cities['gn-' + row[0]] = ['gn-' + row[0], row[1], row[2], row[8],
            regions.get(row[8] + '.' + row[10], ''), float(row[4]), float(row[5]), row[17], int(row[14])]

catalogue = {'source': 'GeoNames', 'sourceUrl': 'https://www.geonames.org/',
    'license': 'CC BY 4.0', 'licenseUrl': 'https://creativecommons.org/licenses/by/4.0/',
    'notice': 'City selection derived from GeoNames cities15000 and populated places in Rwanda. Names, coordinates and time zones are provided as is.',
    'columns': ['id','name','asciiName','country','region','latitude','longitude','timeZone','population'],
    'countries': countries, 'cities': sorted(cities.values(), key=lambda row: (-row[8], row[0]))}
data = (json.dumps(catalogue, ensure_ascii=False, separators=(',', ':')) + '\n').encode()
for target in [ROOT / 'content/locations/cities.json', ROOT / 'mobile/assets/data/cities.json']:
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
(ROOT / 'content/locations/sources.json').write_text(json.dumps({
    'license': catalogue['licenseUrl'], 'derivedSha256': hashlib.sha256(data).hexdigest(),
    'sources': [{'url': BASE + name, 'sha256': hashlib.sha256(value).hexdigest()} for name, value in sources.items()],
    'cityCount': len(cities), 'countryCount': len({row[3] for row in cities.values()}),
}, indent=2) + '\n')
print(f'{len(cities)} cities; {len(data)} bytes; {sum(row[3] == "RW" for row in cities.values())} Rwanda locations')
