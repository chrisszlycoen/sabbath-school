#!/usr/bin/env python3
"""Add the public RCA SDA reading API behind the existing HTTPS ingress.

Run with sudo only after the app's loopback health check passes. No account,
admin or existing Diamond API routes are exposed by this addition.
"""
from datetime import datetime, timezone
from pathlib import Path
import subprocess
import urllib.request

with urllib.request.urlopen('http://127.0.0.1:3270/api/health', timeout=10) as response:
    if response.status != 200:
        raise SystemExit('RCA SDA is not healthy; ingress was not changed.')

config = Path('/opt/diamond-hardware/shared/infrastructure/cloudflare-cutover-20261029/nginx.conf')
container = 'diamond-contabo-ingress-20261029-proxy-1'
original = config.read_text()
marker = '    server_name api.diamondhardware.co;\n'
legacy_route = '''    # RCA SDA public reading API, isolated on its own loopback service.
    location ~ ^/rcasda/api/(health|mobile/v1|library/v1|hymn-audio/v1|sunset|sabbath-background(/[1-9][0-9]*)?|sabbath-school/(current|day))$ {
      limit_except GET HEAD OPTIONS { deny all; }
      rewrite ^/rcasda(/api/.*)$ $1 break;
      proxy_pass http://127.0.0.1:3270;
      proxy_read_timeout 45s;
    }
    location /rcasda/ { return 404; }
'''
route = legacy_route.replace('library/v1|hymn-audio/v1', 'library/v1|hymn-audio/v1|study/v1|ads/config').replace('proxy_read_timeout 45s', 'proxy_read_timeout 90s')
if route not in original:
    if original.count(marker) != 1:
        raise SystemExit('Unexpected ingress configuration; no change made.')
    backup = config.with_name('nginx.conf.before-rcasda-' + datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ'))
    backup.write_text(original)
    background_route = legacy_route.replace('sabbath-background(/[1-9][0-9]*)?|', '')
    library_route = background_route.replace('library/v1|hymn-audio/v1', 'library/v1').replace('GET HEAD OPTIONS', 'GET OPTIONS')
    previous_route = library_route.replace('mobile/v1|library/v1', 'mobile/v1')
    old_route = previous_route.replace('limit_except GET OPTIONS', 'limit_except GET')
    if legacy_route in original:
        updated = original.replace(legacy_route, route)
    elif background_route in original:
        updated = original.replace(background_route, route)
    elif library_route in original:
        updated = original.replace(library_route, route)
    elif previous_route in original:
        updated = original.replace(previous_route, route)
    elif old_route in original:
        updated = original.replace(old_route, route)
    else:
        updated = original.replace(marker, marker + route)
    config.write_text(updated)
    check = subprocess.run(['docker', 'exec', container, 'nginx', '-t'], capture_output=True, text=True)
    if check.returncode:
        config.write_text(original)
        raise SystemExit('Ingress validation failed; original configuration restored. ' + check.stderr)
    subprocess.run(['docker', 'exec', container, 'nginx', '-s', 'reload'], check=True)
print('Public reading API routed at https://api.diamondhardware.co/rcasda/api/health')
