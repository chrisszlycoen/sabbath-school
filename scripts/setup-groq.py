#!/usr/bin/env python3
"""One-use, loopback-only password form. Never prints or returns the API key."""
import argparse
import html
import os
from pathlib import Path
import re
import secrets
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=8767)
    parser.add_argument('--popup', action='store_true', help='Use a native password popup instead of a browser')
    args = parser.parse_args()
    target = Path(__file__).resolve().parent.parent / '.env.local'
    token = secrets.token_urlsafe(32)
    origin = f'http://127.0.0.1:{args.port}'
    save_lock = threading.Lock()
    saved = False

    def save(key):
        nonlocal saved
        with save_lock:
            if saved:
                return False
            result = write_key(key)
            saved = result
            return result

    def write_key(key):
        if not re.fullmatch(r'gsk_[A-Za-z0-9_-]{20,240}', key) or target.is_symlink():
            return False
        content = target.read_text() if target.exists() else ''
        content = re.sub(r'^(?:export\s+)?GROQ_API_KEY=.*(?:\n|$)', '', content, flags=re.M)
        content = content.rstrip() + '\nGROQ_API_KEY=' + key + '\n'
        temporary = target.with_name('.env.groq-' + secrets.token_hex(8))
        descriptor = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(descriptor, 'w') as output:
            output.write(content)
        os.replace(temporary, target)
        return True

    if args.popup:
        runtime = os.environ.get('XDG_RUNTIME_DIR', f'/run/user/{os.getuid()}')
        desktop = dict(os.environ, XDG_RUNTIME_DIR=runtime,
                       WAYLAND_DISPLAY=os.environ.get('WAYLAND_DISPLAY', 'wayland-0'),
                       DBUS_SESSION_BUS_ADDRESS=os.environ.get('DBUS_SESSION_BUS_ADDRESS', f'unix:path={runtime}/bus'))
        while True:
            result = subprocess.run(['zenity', '--entry', '--hide-text', '--title=SabbathLight — Groq setup',
                                     '--text=Paste your Groq API key. It will be saved privately on this computer.',
                                     '--width=480'], env=desktop, capture_output=True, text=True)
            if result.returncode:
                print('Password popup closed without saving.', flush=True)
                return
            if save(result.stdout.strip()):
                print('Groq key saved to backend settings. No key was logged.', flush=True)
                subprocess.run(['zenity', '--info', '--title=SabbathLight', '--text=Groq key saved privately. You can return to Codex.'],
                               env=desktop, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                return
            subprocess.run(['zenity', '--error', '--text=Please paste the complete API key beginning with gsk_.'],
                           env=desktop, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    class Handler(BaseHTTPRequestHandler):
        def setup(self):
            super().setup()
            self.connection.settimeout(15)

        def log_message(self, *_args):
            pass

        def reply(self, status, body):
            self.send_response(status)
            for name, value in {
                'Content-Type': 'text/html; charset=utf-8',
                'Cache-Control': 'no-store',
                'Referrer-Policy': 'same-origin',
                'X-Content-Type-Options': 'nosniff',
                'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'",
            }.items():
                self.send_header(name, value)
            self.end_headers()
            self.wfile.write(body.encode())

        def allowed(self):
            return self.headers.get('Host') == f'127.0.0.1:{args.port}'

        def do_GET(self):
            query = parse_qs(urlsplit(self.path).query)
            if not self.allowed() or not secrets.compare_digest(query.get('token', [''])[0], token):
                self.reply(403, 'This setup link is private or has expired.')
                return
            self.reply(200, f'''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>SabbathLight — Groq setup</title>
<style>body{{font:18px system-ui;background:#f5f3ed;color:#22372e;max-width:520px;margin:10vh auto;padding:24px}}input,button{{box-sizing:border-box;width:100%;padding:14px;margin:12px 0;font:inherit}}button{{background:#224d3d;color:white;border:0;border-radius:8px}}small{{line-height:1.6}}</style>
<h1>Connect Groq</h1><p>Paste your Groq API key below.</p>
<form method="post" action="/save"><input type="hidden" name="token" value="{html.escape(token)}">
<label for="key">API key</label><input id="key" name="key" type="password" required autofocus autocomplete="off" spellcheck="false" maxlength="256">
<button type="submit">Save privately</button></form>
<small>Saved only in this computer’s backend settings, excluded from Git. This form closes after saving. Your key is never sent to the mobile app.</small></html>''')

        def do_POST(self):
            if not self.allowed() or self.path != '/save' or self.headers.get('Origin') != origin:
                self.reply(403, 'This request is not allowed.')
                return
            try:
                length = int(self.headers.get('Content-Length', '0'))
            except ValueError:
                length = 0
            if not 1 <= length <= 2048:
                self.reply(400, 'Invalid form. Please go back and try again.')
                return
            form = parse_qs(self.rfile.read(length).decode('utf-8', errors='replace'))
            if not secrets.compare_digest(form.get('token', [''])[0], token):
                self.reply(403, 'This setup link has expired.')
                return
            key = form.get('key', [''])[0].strip()
            if not re.fullmatch(r'gsk_[A-Za-z0-9_-]{20,240}', key):
                self.reply(400, 'That does not look like a Groq key. Go back and paste the full key beginning with gsk_.')
                return
            if not save(key):
                self.reply(500, 'Settings could not be saved safely.')
                return
            self.reply(200, '<!doctype html><title>Groq saved</title><h1>Key saved privately</h1><p>You can close this tab and return to Codex.</p>')
            print('Groq key saved to backend settings. No key was logged.', flush=True)
            threading.Thread(target=server.shutdown, daemon=True).start()

    server = ThreadingHTTPServer(('127.0.0.1', args.port), Handler)
    server.timeout = 1
    print(f'Private setup: {origin}/?token={token}', flush=True)
    # Expire abandoned forms. This timer does not block ongoing development.
    timer = threading.Timer(1800, server.shutdown)
    timer.daemon = True
    timer.start()
    try:
        server.serve_forever()
    finally:
        timer.cancel()
        server.server_close()


if __name__ == '__main__':
    main()
