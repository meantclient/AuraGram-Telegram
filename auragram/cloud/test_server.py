# SPDX-License-Identifier: GPL-3.0-only
import hashlib
import hmac
import json
import tempfile
import threading
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from auragram.cloud.server import APIError, Service, ProfileServer, make_handler, verify_init_data

BOT = '123456:test-token-not-real'
NOW = 1800000000


def proof(user_id, username, date=NOW, token=BOT):
    values = {'user': json.dumps({'id': user_id, 'username': username}, separators=(',', ':')), 'auth_date': str(date), 'query_id': 'fixture'}
    secret = hmac.new(b'WebAppData', token.encode(), hashlib.sha256).digest()
    data = '\n'.join(f'{key}={value}' for key, value in sorted(values.items()))
    values['hash'] = hmac.new(secret, data.encode(), hashlib.sha256).hexdigest()
    return urlencode(values)


class SharedGiftsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.now = NOW
        self.service = Service(Path(self.temp.name) / 'state.sqlite3', BOT, clock=lambda: self.now)
        self.creator = self.login(1001, 'yuanqisup')
        self.owner = self.login(2002, 'owner')
        self.viewer = self.login(3003, 'viewer')

    def tearDown(self):
        self.temp.cleanup()

    def login(self, user_id, username):
        return self.service.handle('POST', '/v1/auth/telegram', {'init_data': proof(user_id, username, self.now), 'expected_user_id': user_id})[1]['token']

    def issue(self, key='fixture-request-0001', recipient=2002):
        return self.service.handle('POST', '/v1/creator/grants', {'recipient_id': recipient, 'template_slug': 'PlushPepe-1234', 'display_number': 77, 'request_key': key}, self.creator)

    def assert_error(self, status, action):
        with self.assertRaises(APIError) as error:
            action()
        self.assertEqual(error.exception.status, status)

    def test_signed_identity_and_expiry(self):
        self.assertEqual(verify_init_data(proof(123, 'test'), BOT, NOW)['id'], 123)
        self.assert_error(401, lambda: verify_init_data(proof(123, 'test', token='other:bot'), BOT, NOW))
        self.assert_error(401, lambda: verify_init_data(proof(123, 'test', NOW - 301), BOT, NOW))
        self.assert_error(401, lambda: verify_init_data(proof(123, 'test', NOW + 31), BOT, NOW))
        self.assert_error(401, lambda: verify_init_data(proof(123, 'test') + '&auth_date=1', BOT, NOW))
        self.assert_error(401, lambda: self.service.handle('POST', '/v1/auth/telegram', {'init_data': proof(123, 'test'), 'expected_user_id': 999}))

    def test_other_client_sees_persistent_grant(self):
        status, gift = self.issue()
        self.assertEqual(status, 201)
        restarted = Service(self.service.db_path, BOT, clock=lambda: self.now)
        visible = restarted.handle('GET', '/v1/profiles/2002/gifts', token=self.viewer)[1]['gifts']
        self.assertEqual(visible, [gift])
        self.assertEqual(gift['source'], 'AuraGram')
        self.assertEqual(gift['display_number'], 77)

    def test_session_and_creator_authorization(self):
        data = {'recipient_id': 2002, 'template_slug': 'PlushPepe-1234', 'request_key': 'fixture-request-0002', 'is_creator': True, 'username': 'yuanqisup'}
        self.assert_error(401, lambda: self.service.handle('POST', '/v1/creator/grants', data, 'wrong-token'))
        self.assert_error(403, lambda: self.service.handle('POST', '/v1/creator/grants', data, self.viewer))
        self.service.handle('POST', '/v1/logout', token=self.owner)
        self.assert_error(401, lambda: self.service.handle('GET', '/v1/me', token=self.owner))
        self.now += 30 * 86400 + 1
        self.assert_error(401, lambda: self.service.handle('GET', '/v1/me', token=self.creator))

    def test_username_transfer_does_not_transfer_creator_role(self):
        renamed = self.login(1001, 'new_name')
        replacement = self.login(4004, 'yuanqisup')
        self.assertTrue(self.service.handle('GET', '/v1/me', token=renamed)[1]['is_creator'])
        self.assertFalse(self.service.handle('GET', '/v1/me', token=replacement)[1]['is_creator'])

    def test_owner_hides_and_creator_revokes(self):
        gift_id = self.issue()[1]['id']
        path = f'/v1/gifts/{gift_id}/visibility'
        self.assert_error(403, lambda: self.service.handle('POST', path, {'visible': False}, self.viewer))
        self.service.handle('POST', path, {'visible': False}, self.owner)
        self.assertEqual(self.service.handle('GET', '/v1/profiles/2002/gifts', token=self.viewer)[1]['gifts'], [])
        self.assertFalse(self.service.handle('GET', '/v1/profiles/2002/gifts', token=self.owner)[1]['gifts'][0]['visible'])
        self.assert_error(403, lambda: self.service.handle('POST', f'/v1/gifts/{gift_id}/revoke', token=self.owner))
        self.service.handle('POST', f'/v1/gifts/{gift_id}/revoke', token=self.creator)
        self.assertEqual(self.service.handle('GET', '/v1/profiles/2002/gifts', token=self.owner)[1]['gifts'], [])

    def test_concurrent_retries_issue_once(self):
        with ThreadPoolExecutor(max_workers=5) as pool:
            responses = list(pool.map(lambda _: self.issue(), range(5)))
        self.assertEqual(sum(status == 201 for status, _ in responses), 1)
        self.assertEqual(len({gift['id'] for _, gift in responses}), 1)
        self.assert_error(409, lambda: self.issue(recipient=3003))

    def test_invalid_slug_and_id_do_not_create_grants(self):
        for slug, recipient in [('https://evil.invalid/a', 2002), ('PlushPepe-1234', True), ('../../file-1', 2002)]:
            self.assert_error(400, lambda: self.service.handle('POST', '/v1/creator/grants', {'recipient_id': recipient, 'template_slug': slug, 'request_key': 'fixture-invalid-0001'}, self.creator))
        self.assertEqual(self.service.handle('GET', '/v1/profiles/2002/gifts', token=self.viewer)[1]['gifts'], [])

    def test_proof_cannot_be_reused_after_logout_or_reencoding(self):
        self.service.handle('POST', '/v1/logout', token=self.owner)
        raw = proof(2002, 'owner')
        for data in (raw, '&'.join(reversed(raw.split('&'))), raw.replace('owner', '%6fwner')):
            self.assert_error(401, lambda: self.service.handle('POST', '/v1/auth/telegram', {'init_data': data, 'expected_user_id': 2002}))
        self.now += 1
        self.assertTrue(self.login(2002, 'owner'))

    def test_expected_identity_rejects_boolean(self):
        self.assert_error(401, lambda: self.service.handle('POST', '/v1/auth/telegram', {'init_data': proof(1, 'user'), 'expected_user_id': True}))

    def test_limit_releases_slot_only_after_revocation(self):
        grants = [self.issue(key=f'fixture-capacity-{i:03d}')[1] for i in range(100)]
        path = f"/v1/gifts/{grants[0]['id']}"
        self.service.handle('POST', path + '/visibility', {'visible': False}, self.owner)
        self.assert_error(409, lambda: self.issue())
        self.service.handle('POST', path + '/revoke', token=self.creator)
        self.assertEqual(self.issue()[0], 201)

    def test_actual_http_between_two_sessions(self):
        server = ProfileServer(('127.0.0.1', 0), make_handler(self.service))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            base = f'http://127.0.0.1:{server.server_port}'
            def authenticate(user_id, username):
                login = json.dumps({'init_data': proof(user_id, username, self.now), 'expected_user_id': user_id}).encode()
                req = Request(base + '/v1/auth/telegram', data=login, headers={'Content-Type': 'application/json'})
                with urlopen(req, timeout=5) as response:
                    self.assertEqual(response.headers['Cache-Control'], 'no-store')
                    session = json.load(response)
                    self.assertEqual(session['user_id'], user_id)
                    self.assertEqual(session['is_creator'], user_id == 1001)
                with self.assertRaises(HTTPError) as replay:
                    urlopen(req, timeout=5)
                self.assertEqual(replay.exception.code, 401)
                replay.exception.close()
                return session['token']

            self.now += 1
            creator = authenticate(1001, 'yuanqisup')
            viewer = authenticate(3003, 'viewer')
            payload = json.dumps({'recipient_id': 2002, 'template_slug': 'PlushPepe-1234', 'request_key': 'fixture-http-000001'}).encode()
            request = Request(base + '/v1/creator/grants', data=payload, headers={'Authorization': 'Bearer ' + creator, 'Content-Type': 'application/json'})
            with urlopen(request, timeout=5) as response:
                self.assertEqual(response.status, 201)
            request = Request(base + '/v1/profiles/2002/gifts', headers={'Authorization': 'Bearer ' + viewer})
            with urlopen(request, timeout=5) as response:
                item, = json.load(response)['gifts']
                self.assertEqual(item['recipient_id'], 2002)
                self.assertEqual(item['template_slug'], 'PlushPepe-1234')
                self.assertEqual(item['display_number'], 1234)
                self.assertNotIn('actor_id', item)
                self.assertNotIn('request_key', item)
        finally:
            server.shutdown(); server.server_close(); thread.join(timeout=5)


if __name__ == '__main__':
    unittest.main()
