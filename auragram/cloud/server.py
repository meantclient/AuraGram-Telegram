# SPDX-License-Identifier: GPL-3.0-only
"""Shared visual gifts, authenticated with Telegram Mini App initData. Stdlib only."""
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import time
import threading
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qsl, urlsplit

CREATOR_HANDLES = frozenset({'yuanqisup', 'itz_yuanqi', 'aurasnowy'})
SLUG = re.compile(r'[A-Za-z][A-Za-z0-9]{0,63}-[1-9][0-9]{0,9}\Z')


class APIError(Exception):
    def __init__(self, status, message):
        self.status, self.message = status, message


def positive_id(value):
    if isinstance(value, bool) or not isinstance(value, int) or not 0 < value < 2**52:
        raise APIError(400, 'Invalid Telegram user ID')
    return value


def verify_init_data(raw, bot_token, now=None):
    now = int(time.time()) if now is None else now
    if not isinstance(raw, str) or len(raw) > 16384:
        raise APIError(401, 'Invalid Telegram proof')
    try:
        pairs = parse_qsl(raw, keep_blank_values=True, strict_parsing=True, max_num_fields=32)
        fields = dict(pairs)
        if len(fields) != len(pairs):
            raise ValueError('Duplicate proof keys')
        received = fields.pop('hash')
        secret = hmac.new(b'WebAppData', bot_token.encode(), hashlib.sha256).digest()
        check = '\n'.join(f'{key}={value}' for key, value in sorted(fields.items()))
        expected = hmac.new(secret, check.encode(), hashlib.sha256).hexdigest()
        if not hmac.compare_digest(expected, received):
            raise ValueError('Wrong signature')
        age = now - int(fields['auth_date'])
        if not -30 <= age <= 300:
            raise ValueError('Expired proof')
        user = json.loads(fields['user'])
        positive_id(user['id'])
        if user.get('is_bot'):
            raise ValueError('Bot account')
        username = user.get('username', '')
        if not isinstance(username, str) or not re.fullmatch(r'[A-Za-z0-9_]{0,32}', username):
            raise ValueError('Invalid username')
        return {'id': user['id'], 'username': username.lower()}
    except (ValueError, KeyError, TypeError, APIError, RecursionError):
        raise APIError(401, 'Invalid or expired Telegram proof') from None


class Service:
    def __init__(self, db_path, bot_token, bot_username='auraloginbot', clock=time.time):
        if not bot_token or ':' not in bot_token:
            raise ValueError('Set AURAGRAM_BOT_TOKEN on the server only')
        self.db_path, self.bot_token, self.bot_username, self.clock = str(db_path), bot_token, bot_username, clock
        Path(db_path).parent.mkdir(parents=True, exist_ok=True)
        with self.db() as db:
            db.executescript('''
                PRAGMA journal_mode=WAL;
                CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, username TEXT NOT NULL);
                CREATE TABLE IF NOT EXISTS creators(handle TEXT PRIMARY KEY, user_id INTEGER UNIQUE NOT NULL);
                CREATE TABLE IF NOT EXISTS used_proofs(hash TEXT PRIMARY KEY, expires INTEGER NOT NULL);
                CREATE TABLE IF NOT EXISTS sessions(hash TEXT PRIMARY KEY, user_id INTEGER NOT NULL, expires INTEGER NOT NULL);
                CREATE TABLE IF NOT EXISTS grants(
                    id INTEGER PRIMARY KEY AUTOINCREMENT, recipient_id INTEGER NOT NULL,
                    template_slug TEXT NOT NULL, display_number INTEGER NOT NULL,
                    created_at INTEGER NOT NULL, actor_id INTEGER NOT NULL,
                    visible INTEGER NOT NULL DEFAULT 1, revoked INTEGER NOT NULL DEFAULT 0,
                    request_key TEXT NOT NULL UNIQUE);
                CREATE INDEX IF NOT EXISTS grants_profile ON grants(recipient_id, revoked, visible);
                CREATE TABLE IF NOT EXISTS audit(
                    id INTEGER PRIMARY KEY, actor_id INTEGER NOT NULL,
                    action TEXT NOT NULL, grant_id INTEGER NOT NULL, created_at INTEGER NOT NULL);
            ''')

    @contextmanager
    def db(self):
        db = sqlite3.connect(self.db_path, timeout=15)
        db.row_factory = sqlite3.Row
        try:
            with db:
                yield db
        finally:
            db.close()

    def creator(self, db, user_id):
        return db.execute('SELECT 1 FROM creators WHERE user_id=?', (user_id,)).fetchone() is not None

    def account(self, db, token):
        digest = hashlib.sha256(token.encode()).hexdigest()
        row = db.execute('SELECT users.* FROM sessions JOIN users ON users.id=sessions.user_id WHERE sessions.hash=? AND expires>?', (digest, int(self.clock()))).fetchone()
        if row is None:
            raise APIError(401, 'Connect your Telegram account')
        return dict(row)

    @staticmethod
    def gift(row):
        return {'id': row['id'], 'recipient_id': row['recipient_id'], 'template_slug': row['template_slug'],
                'display_number': row['display_number'], 'created_at': row['created_at'],
                'visible': bool(row['visible']), 'source': 'AuraGram'}

    def handle(self, method, path, body=None, token=''):
        body = body or {}
        now = int(self.clock())
        if method == 'GET' and path == '/health':
            return 200, {'ok': True}
        if method == 'GET' and path == '/v1/config':
            return 200, {'schema': 1, 'bot_username': self.bot_username, 'gift_limit': 100}
        if method == 'POST' and path == '/v1/auth/telegram':
            user = verify_init_data(body.get('init_data'), self.bot_token, now)
            if type(body.get('expected_user_id')) is not int or body['expected_user_id'] != user['id']:
                raise APIError(401, 'Telegram account mismatch')
            access_token = secrets.token_urlsafe(32)
            with self.db() as db:
                db.execute('BEGIN IMMEDIATE')
                # Use the verified HMAC as the key so alternate URL encoding cannot replay a proof.
                digest = dict(parse_qsl(body['init_data'], keep_blank_values=True))['hash']
                db.execute('DELETE FROM used_proofs WHERE expires<=?', (now,))
                if not db.execute('INSERT OR IGNORE INTO used_proofs VALUES(?,?)', (digest, now + 331)).rowcount:
                    raise APIError(401, 'Open the Mini App again')
                db.execute('INSERT INTO users VALUES(?,?) ON CONFLICT(id) DO UPDATE SET username=excluded.username', (user['id'], user['username']))
                # Bind each requested creator handle once to its Telegram-verified numeric ID.
                # A later owner of that username cannot inherit the original creator's role.
                if user['username'] in CREATOR_HANDLES:
                    db.execute('INSERT OR IGNORE INTO creators VALUES(?,?)', (user['username'], user['id']))
                db.execute('DELETE FROM sessions WHERE expires<=?', (now,))
                db.execute('INSERT INTO sessions VALUES(?,?,?)', (hashlib.sha256(access_token.encode()).hexdigest(), user['id'], now + 30 * 86400))
                role = self.creator(db, user['id'])
            return 200, {'token': access_token, 'user_id': user['id'], 'is_creator': role, 'expires_at': now + 30 * 86400}
        with self.db() as db:
            user = self.account(db, token)
            if method == 'GET' and path == '/v1/me':
                return 200, {**user, 'is_creator': self.creator(db, user['id'])}
            if method == 'POST' and path == '/v1/logout':
                db.execute('DELETE FROM sessions WHERE hash=?', (hashlib.sha256(token.encode()).hexdigest(),))
                return 200, {'ok': True}
            match = re.fullmatch(r'/v1/profiles/([1-9][0-9]{0,15})/gifts', path)
            if method == 'GET' and match:
                peer_id = positive_id(int(match[1]))
                rows = db.execute('SELECT * FROM grants WHERE recipient_id=? AND revoked=0 AND (visible=1 OR recipient_id=?) ORDER BY id DESC LIMIT 100', (peer_id, user['id'])).fetchall()
                return 200, {'user_id': peer_id, 'gifts': [self.gift(row) for row in rows]}
            if method == 'POST' and path == '/v1/creator/grants':
                if not self.creator(db, user['id']):
                    raise APIError(403, 'Creator role required')
                recipient = positive_id(body.get('recipient_id'))
                slug = body.get('template_slug', '')
                request_key = body.get('request_key', '')
                if not isinstance(slug, str) or SLUG.fullmatch(slug) is None:
                    raise APIError(400, 'Use a Telegram gift slug, such as PlushPepe-1234')
                number = body.get('display_number', int(slug.rsplit('-', 1)[1]))
                if isinstance(number, bool) or not isinstance(number, int) or not 0 < number < 2**31:
                    raise APIError(400, 'Invalid gift number')
                if not isinstance(request_key, str) or not re.fullmatch(r'[A-Za-z0-9-]{16,80}', request_key):
                    raise APIError(400, 'Use an idempotency key')
                db.execute('BEGIN IMMEDIATE')
                previous = db.execute('SELECT * FROM grants WHERE request_key=?', (request_key,)).fetchone()
                if previous is not None:
                    if (previous['actor_id'], previous['recipient_id'], previous['template_slug'], previous['display_number']) != (user['id'], recipient, slug, number):
                        raise APIError(409, 'Idempotency key already used')
                    return 200, self.gift(previous)
                count = db.execute('SELECT count(*) FROM grants WHERE recipient_id=? AND revoked=0', (recipient,)).fetchone()[0]
                if count >= 100:
                    raise APIError(409, 'Profile gift limit reached')
                cursor = db.execute('INSERT INTO grants(recipient_id,template_slug,display_number,created_at,actor_id,request_key) VALUES(?,?,?,?,?,?)', (recipient, slug, number, now, user['id'], request_key))
                db.execute('INSERT INTO audit(actor_id,action,grant_id,created_at) VALUES(?,?,?,?)', (user['id'], 'grant', cursor.lastrowid, now))
                row = db.execute('SELECT * FROM grants WHERE id=?', (cursor.lastrowid,)).fetchone()
                return 201, self.gift(row)
            match = re.fullmatch(r'/v1/gifts/([1-9][0-9]*)/(visibility|revoke)', path)
            if method == 'POST' and match:
                grant_id, action = int(match[1]), match[2]
                db.execute('BEGIN IMMEDIATE')
                row = db.execute('SELECT * FROM grants WHERE id=? AND revoked=0', (grant_id,)).fetchone()
                if row is None:
                    raise APIError(404, 'Gift not found')
                if action == 'revoke':
                    if not self.creator(db, user['id']):
                        raise APIError(403, 'Creator role required')
                    db.execute('UPDATE grants SET revoked=1 WHERE id=?', (grant_id,))
                else:
                    if row['recipient_id'] != user['id']:
                        raise APIError(403, 'Gift owner required')
                    if not isinstance(body.get('visible'), bool):
                        raise APIError(400, 'visible must be boolean')
                    db.execute('UPDATE grants SET visible=? WHERE id=?', (body['visible'], grant_id))
                db.execute('INSERT INTO audit(actor_id,action,grant_id,created_at) VALUES(?,?,?,?)', (user['id'], action, grant_id, now))
                return 200, {'ok': True}
        raise APIError(404, 'Not found')


class ProfileServer(ThreadingHTTPServer):
    """Bound the number of handler threads even behind a busy proxy."""
    def __init__(self, address, handler):
        self.slots = threading.BoundedSemaphore(32)
        super().__init__(address, handler)

    def process_request(self, request, client_address):
        if not self.slots.acquire(blocking=False):
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except Exception:
            self.slots.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.slots.release()


def make_handler(service):
    class Handler(BaseHTTPRequestHandler):
        server_version = 'AuraGram'
        timeout = 15

        def log_message(self, *_):
            pass  # No proofs, tokens, usernames or request bodies in access logs.

        def do_GET(self):
            self.dispatch()

        def do_POST(self):
            self.dispatch()

        def dispatch(self):
            try:
                path = urlsplit(self.path).path
                if path == '/' and self.command == 'GET':
                    status, payload = 200, {'service': 'AuraGram', 'bot': service.bot_username}
                else:
                    body = None
                    if self.command == 'POST':
                        length = int(self.headers.get('Content-Length', '0'))
                        if not 0 < length <= 16384 or self.headers.get('Transfer-Encoding'):
                            raise APIError(413, 'Invalid request size')
                        if self.headers.get_content_type() != 'application/json':
                            raise APIError(415, 'JSON required')
                        body = json.loads(self.rfile.read(length))
                        if not isinstance(body, dict):
                            raise APIError(400, 'JSON object required')
                    auth = self.headers.get('Authorization', '')
                    token = auth[7:] if auth.startswith('Bearer ') and len(auth) < 256 else ''
                    status, payload = service.handle(self.command, path, body, token)
            except APIError as error:
                status, payload = error.status, {'error': error.message}
            except (ValueError, TypeError, OverflowError):
                status, payload = 400, {'error': 'Invalid request'}
            except Exception:
                status, payload = 500, {'error': 'Service unavailable'}
            data = json.dumps(payload, ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Content-Length', str(len(data)))
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Content-Type-Options', 'nosniff')
            self.end_headers()
            self.wfile.write(data)
    return Handler


def main():
    service = Service(os.environ.get('AURAGRAM_DB', 'auragram/.build/cloud.sqlite3'), os.environ.get('AURAGRAM_BOT_TOKEN', ''), os.environ.get('AURAGRAM_BOT_USERNAME', 'auraloginbot'))
    server = ProfileServer(('127.0.0.1', int(os.environ.get('AURAGRAM_PORT', '8094'))), make_handler(service))
    print('AuraGram service listens on loopback; configure an HTTPS reverse proxy for public access.')
    server.serve_forever()


if __name__ == '__main__':
    main()
