# AuraGram additions/modifications: 2026-12-06; copyright their respective contributors.
# SPDX-License-Identifier: GPL-3.0-only
# Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
# Upstream/third-party code retains its original terms; see LICENSING.md and NOTICE.

import contextlib
import importlib.util
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('auragram_tool', Path(__file__).with_name('tool.py'))
tool = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(tool)


class ConfigurationTests(unittest.TestCase):
    def config(self):
        value = json.loads((tool.AREA / 'configuration.example.json').read_text(encoding='utf-8'))
        value.update(api_id='123456789', api_hash='0123456789abcdef0123456789abcdef')
        return value

    def test_device_build_requires_team(self):
        with self.assertRaisesRegex(ValueError, 'Team ID'):
            tool.validate_config(self.config(), device=True)

    def test_rejects_upstream_test_identifier_and_zero_hash(self):
        config = self.config()
        for api_id, api_hash in [('8', config['api_hash']), ('12345', '0' * 32)]:
            with self.subTest(api_id=api_id):
                config.update(api_id=api_id, api_hash=api_hash)
                with self.assertRaises(ValueError):
                    tool.validate_config(config)

    def test_local_configuration_is_not_overwritten(self):
        with tempfile.TemporaryDirectory() as folder:
            local = Path(folder) / 'configuration.local.json'
            original = json.dumps(self.config())
            local.write_text(original, encoding='utf-8')
            with patch.object(tool, 'LOCAL', local):
                with self.assertRaises(ValueError):
                    tool.initialize()
            self.assertEqual(local.read_text(encoding='utf-8'), original)

    def test_doctor_redacts_credentials(self):
        with tempfile.TemporaryDirectory() as folder:
            local = Path(folder) / 'configuration.local.json'
            config = self.config()
            local.write_text(json.dumps(config), encoding='utf-8')
            with patch.object(tool, 'LOCAL', local):
                result = tool.doctor(skip_submodules=True)
            text = json.dumps(result)
            self.assertTrue(result['credentials_configured'])
            self.assertNotIn(config['api_hash'], text)
            self.assertNotIn(config['api_id'], text)

    def test_no_login_device_artifact_cannot_use_compile_only(self):
        with patch.object(tool, 'doctor', return_value={'errors': []}):
            with self.assertRaisesRegex(ValueError, 'never a device IPA'):
                tool.build('device', compile_only=True)

    def test_local_secret_file_is_gitignored(self):
        result = tool.command(['git', 'check-ignore', '--no-index', 'auragram/configuration.local.json'])
        self.assertIn('configuration.local.json', result.stdout)

    def test_personal_test_only_uses_official_sample_and_own_identity(self):
        config = tool.personal_test_config()
        self.assertEqual(config['api_id'], '8')
        self.assertEqual(config['bundle_id'], 'fun.auragram.client.personaltest')
        self.assertFalse(tool.credentials_valid(config))
        self.assertFalse(config['enable_icloud'])

    def test_personal_test_cannot_be_mixed_with_simulator_or_compile_only(self):
        for target, compile_only in [('simulator', False), ('device', True)]:
            with self.assertRaises(ValueError):
                tool.build(target, compile_only=compile_only, personal_test=True)

    def test_own_api_uses_secrets_without_overwriting_local_config(self):
        with patch.object(tool.os, 'environ', {'AURAGRAM_API_ID': '123456789', 'AURAGRAM_API_HASH': '0123456789abcdef0123456789abcdef'}):
            config = tool.personal_test_config(own_api=True)
        self.assertEqual(config['api_id'], '123456789')
        self.assertEqual(config['team_id'], '0000000000')
        self.assertFalse(config['enable_icloud'])
        self.assertEqual(config['bundle_id'], 'fun.auragram.client.personaltest')

    def test_incomplete_own_api_secrets_never_use_sample_or_local_values(self):
        with patch.object(tool.os, 'environ', {'AURAGRAM_API_ID': '123456789', 'AURAGRAM_API_HASH': ''}):
            with self.assertRaises(ValueError):
                tool.personal_test_config(own_api=True)

    def test_own_api_sideload_requires_explicit_personal_mode(self):
        with self.assertRaises(ValueError):
            tool.build('device', own_api=True)

    def test_startup_smoke_cannot_enable_login_or_target_a_device(self):
        for target, compile_only, personal_test in [('device', True, False), ('simulator', False, False), ('simulator', True, True)]:
            with self.assertRaises(ValueError):
                tool.build(target, compile_only=compile_only, personal_test=personal_test, startup_smoke=True)


if __name__ == '__main__':
    unittest.main()
