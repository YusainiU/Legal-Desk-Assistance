"""Exercise the updater's health checks using a private, temporary TLS listener."""
import hashlib
import json
import ssl
import subprocess
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

helper = Path(__file__).resolve().parents[2] / 'installer/deployment-health.php'
runtime = helper.parent.parent / 'app/Support/DeploymentRuntime.php'
probe = """
function ensure(bool $ok): void { if (!$ok) throw new RuntimeException(); }
require dirname($argv[1], 2).'/app/Support/DeploymentRuntime.php';
require $argv[1];
try { health($argv[2], null); } catch (RuntimeException) { exit(1); }
"""


class Listener(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path == '/desk/up' and pages.get('redirect'):
            self.send_response(302)
            self.send_header('Location', '/desk/healthy')
            self.end_headers()
            return
        route = self.path.removeprefix('/desk')
        data = pages.get(route)
        self.send_response(200 if data else 404)
        if route in ('/up', '/healthy') and not pages.get('missing'):
            challenge = self.headers['X-Deployment-Challenge']
            fields = [challenge, str(root), '13.0.0', {'laravel/framework': ['v13.0.0', 'abc']},
                      hashlib.sha256(lock).hexdigest(), hashlib.sha256(b'{}').hexdigest()]
            if pages.get('stale'):
                fields[3]['laravel/framework'][1] = 'old'
            raw = json.dumps(fields, separators=(',', ':')).replace('/', '\\/')
            proof = hashlib.sha256(raw.encode()).hexdigest()
            self.send_header('X-Deployment-Runtime', pages.get('replay', proof))
            pages['last'] = proof
        self.end_headers()
        if data:
            self.wfile.write(data)


def check(url, expected, trusted=True):
    args = ['php', '-d', 'curl.cainfo=' + str(cert)] if trusted else ['php']
    result = subprocess.run([*args, '-r', probe, str(helper), url], cwd=root, timeout=15)
    if result.returncode != expected:
        raise RuntimeError(f'{url} returned {result.returncode}, expected {expected}')


with tempfile.TemporaryDirectory() as temp, HTTPServer(('127.0.0.1', 0), Listener) as server:
    root = Path(temp)
    lock = json.dumps({'packages': [{'name': 'laravel/framework', 'version': 'v13.0.0',
                                     'source': {'reference': 'abc'}}]}).encode()
    (root / 'composer.lock').write_bytes(lock)
    (root / 'package-lock.json').write_bytes(b'{}')
    build = root / 'public/build'
    (build / 'assets').mkdir(parents=True)
    manifest = {}
    pages = {'/up': b'{"status":"up"}'}
    for key, file in [('resources/css/app.css', 'app.css'), ('resources/js/case-summary.js', 'app.js')]:
        manifest[key] = {'file': 'assets/' + file, 'isEntry': True}
        (build / 'assets' / file).write_bytes(file.encode())
        pages['/build/assets/' + file] = file.encode()
    (build / 'manifest.json').write_text(json.dumps(manifest))
    cert = root / 'cert.pem'
    keyfile = root / 'key.pem'
    subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
                    '-subj', '/CN=fixture', '-addext', 'subjectAltName=IP:127.0.0.1',
                    '-keyout', keyfile, '-out', cert], check=True, stderr=subprocess.DEVNULL)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, keyfile)
    server.socket = context.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    origin = f'https://127.0.0.1:{server.server_port}'
    url = origin + '/desk'
    pages['/'] = f'<link href="{url}/build/assets/app.css" rel="stylesheet">'.encode()
    check(url + '/', 0)
    for mode in ('replay', 'missing', 'stale'):
        pages[mode] = pages['last']
        check(url, 1)
        del pages[mode]
    (root / 'package-lock.json').write_bytes(b'{"new":true}')
    check(url, 1)
    (root / 'package-lock.json').write_bytes(b'{}')
    check(url, 0)
    check(url, 1, trusted=False)
    pages['/healthy'] = pages['/up']
    pages['redirect'] = True
    check(url, 1)
    del pages['redirect']
    check(origin + '/extra/../desk', 1)
    pages['/'] = pages['/'].replace(b'/desk/', b'/')
    check(url, 1)
    pages['/'] = f'<link rel="stylesheet" href="{url}/build/assets/app.css">'.encode()
    pages['/build/assets/app.js'] = b'stale'
    check(url, 1)
    server.shutdown()
print('PASS runtime freshness, replay refusal, lock drift, TLS trust, subpath, redirect refusal, stylesheet URL and served asset bytes')

probe_policy = r"""
require $argv[1];
[$sapi, $opcache, $server] = json_decode($argv[2], true, 512, JSON_THROW_ON_ERROR);
exit(App\Support\DeploymentRuntime::allowsProbe($sapi, $opcache, $server) ? 0 : 1);
"""
loopback = {'LEGAL_DESK_DISPOSABLE_PROBE': '1', 'REMOTE_ADDR': '127.0.0.1', 'HTTPS': 'on'}
checks = [
    ('cli-server', False, {}, 0),
    ('cli-server', True, {}, 1),
    ('fpm-fcgi', False, loopback, 0),
    ('fpm-fcgi', True, loopback, 1),
    ('fpm-fcgi', False, {**loopback, 'REMOTE_ADDR': '192.0.2.1'}, 1),
    ('fpm-fcgi', False, {**loopback, 'HTTPS': ''}, 1),
    ('fpm-fcgi', False, {**loopback, 'LEGAL_DESK_DISPOSABLE_PROBE': '0'}, 1),
    ('fpm-fcgi', False, {'HTTP_LEGAL_DESK_DISPOSABLE_PROBE': '1',
                        'REMOTE_ADDR': '127.0.0.1', 'HTTPS': 'on'}, 1),
    ('cli', False, loopback, 1),
]
for sapi, opcache, server, expected in checks:
    result = subprocess.run(['php', '-r', probe_policy, str(runtime), json.dumps([sapi, opcache, server])],
                            timeout=5)
    if result.returncode != expected:
        raise RuntimeError(f'Unexpected disposable probe decision for {sapi}, {opcache}, {server}')
print('PASS disposable PHP-FPM probe policy, HTTPS and loopback requirements, OPcache and header spoofing refusal')
