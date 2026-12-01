#!/usr/bin/env python3
"""Install only the isolated RCA SDA Compose project; keep secrets on the VPS."""
import os
from pathlib import Path
import secrets
import subprocess

root = Path('/opt/rcasda')
environment = root / '.env'
if not environment.exists():
    descriptor = os.open(environment, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(descriptor, 'w') as handle:
        handle.write('POSTGRES_PASSWORD=' + secrets.token_hex(32) + '\n')
compose = ['sudo', '-n', 'docker', 'compose', '--env-file', str(environment), '-f', str(root / 'ops/vps/compose.yaml')]
log = root / 'deployment.log'
with log.open('w') as output:
    for arguments in [['build', 'app', 'content'], ['up', '-d', 'database'], ['run', '--rm', 'content'], ['up', '-d', 'app']]:
        result = subprocess.run(compose + arguments, cwd=root, stdout=output, stderr=subprocess.STDOUT)
        output.flush()
        if result.returncode:
            print('Deployment step failed. Inspect /opt/rcasda/deployment.log.')
            raise SystemExit(result.returncode)
print('RCA SDA database migrated and app started on loopback port 3270.')
