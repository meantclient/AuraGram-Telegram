# AuraGram additions/modifications: 2026-12-06; copyright their respective contributors.
# SPDX-License-Identifier: GPL-3.0-only
# Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
# Upstream/third-party code retains its original terms; see LICENSING.md and NOTICE.

"""Configure and build the real Telegram-iOS source tree without exposing API keys."""
import argparse
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
AREA = ROOT / 'auragram'
LOCAL = AREA / 'configuration.local.json'
LOCK = json.loads((AREA / 'upstream.lock.json').read_text(encoding='utf-8'))


def command(args, check=True):
    result = subprocess.run(list(map(str, args)), cwd=ROOT, capture_output=True, text=True, encoding='utf-8')
    if check and result.returncode:
        raise RuntimeError(f'{args[0]} failed: {result.stderr.strip()}')
    return result


def credentials_valid(config):
    api_id = str(config.get('api_id', ''))
    api_hash = str(config.get('api_hash', ''))
    return (api_id.isdigit() and int(api_id) > 0 and int(api_id) != 8
            and bool(re.fullmatch('[a-fA-F0-9]{32}', api_hash)) and set(api_hash) != {'0'})


def validate_config(config, device=False):
    template = json.loads((AREA / 'configuration.example.json').read_text(encoding='utf-8'))
    missing = sorted(set(template) - set(config))
    if missing:
        raise ValueError('Missing configuration keys: ' + ', '.join(missing))
    if not credentials_valid(config):
        raise ValueError('Set your own api_id and api_hash in auragram/configuration.local.json; values are not printed.')
    if not re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+){2,}', config['bundle_id']):
        raise ValueError('Use your own reverse-DNS bundle_id.')
    if config['bundle_id'].startswith(('ph.telegra.', 'org.telegram.')):
        raise ValueError('Use an AuraGram bundle ID, not an official Telegram bundle ID.')
    if device and not re.fullmatch('[A-Z0-9]{10}', config['team_id']):
        raise ValueError('A device build requires your 10-character Apple Team ID.')
    return config


def initialize(from_env=False):
    if LOCAL.exists():
        raise ValueError('Local configuration already exists; edit it directly. It was not overwritten.')
    config = json.loads((AREA / 'configuration.example.json').read_text(encoding='utf-8'))
    if from_env:
        for field in ('api_id', 'api_hash', 'team_id', 'bundle_id'):
            value = os.getenv('AURAGRAM_' + field.upper())
            if value is not None:
                config[field] = value
        validate_config(config)
    LOCAL.write_text(json.dumps(config, indent=2) + '\n', encoding='utf-8')
    print('Created auragram/configuration.local.json (gitignored); API values were not printed.')


def submodule_status():
    result = command(['git', 'submodule', 'status', '--recursive'])
    rows = result.stdout.splitlines()
    return {
        'count': len(rows),
        'uninitialized': [line[1:].split()[1] for line in rows if line.startswith('-')],
        'revision_mismatch': [line[1:].split()[1] for line in rows if line.startswith(('+', 'U'))]
    }


def doctor(require_macos=False, skip_submodules=False):
    versions = json.loads((ROOT / 'versions.json').read_text(encoding='utf-8'))
    config = json.loads(LOCAL.read_text(encoding='utf-8')) if LOCAL.exists() else {}
    head = command(['git', 'rev-parse', 'HEAD']).stdout.strip()
    result = {
        'source': LOCK['repository'], 'baseline_revision': LOCK['revision'], 'checkout_revision': head,
        'baseline_version': LOCK['app'], 'required_xcode': LOCK['xcode'],
        'versions_match_lock': all(versions.get(k) == LOCK[k] for k in ('app', 'xcode', 'macos', 'bazel')),
        'host': platform.system(), 'credentials_configured': credentials_valid(config),
        'apple_team_configured': bool(re.fullmatch('[A-Z0-9]{10}', config.get('team_id', ''))),
        'submodules': {'check': 'skipped'} if skip_submodules else submodule_status(),
        'xcode': None, 'macos': None
    }
    if platform.system() == 'Darwin' and shutil.which('xcodebuild'):
        text = command(['xcodebuild', '-version']).stdout
        match = re.search(r'^Xcode (\S+)', text, re.M)
        result['xcode'] = match.group(1) if match else None
        result['macos'] = command(['sw_vers', '-productVersion']).stdout.strip()
    errors = []
    if not result['versions_match_lock']:
        errors.append('versions.json differs from the pinned baseline')
    if not skip_submodules:
        if result['submodules']['uninitialized']:
            errors.append('Some submodules have not been initialized')
        if result['submodules']['revision_mismatch']:
            errors.append('Some submodules are not at their pinned revisions')
    if require_macos:
        if result['host'] != 'Darwin':
            errors.append('The full Telegram iOS build requires a macOS host')
        elif result['xcode'] != LOCK['xcode']:
            errors.append('Select the Xcode version required by versions.json')
    result['errors'] = errors
    return result


def personal_test_config(own_api=False):
    if own_api:
        # CI secrets take precedence, but incomplete env values must never fall back.
        config = json.loads((AREA / 'configuration.example.json').read_text())
        if 'AURAGRAM_API_ID' in os.environ or 'AURAGRAM_API_HASH' in os.environ:
            config.update(api_id=os.getenv('AURAGRAM_API_ID', ''), api_hash=os.getenv('AURAGRAM_API_HASH', ''))
        elif LOCAL.exists():
            config.update(json.loads(LOCAL.read_text(encoding='utf-8')))
        validate_config(config)
        config.update(team_id='0000000000', bundle_id='fun.auragram.client.personaltest',
                      enable_siri=False, enable_icloud=False)
        return config
    # Only the official sample, never credentials belonging to another client.
    sample = json.loads((ROOT / 'build-system/appstore-configuration.json').read_text())
    if str(sample['api_id']) != '8' or not re.fullmatch('[a-fA-F0-9]{32}', sample['api_hash']):
        raise ValueError('The pinned official sample configuration has changed; review it first.')
    config = json.loads((AREA / 'configuration.example.json').read_text())
    config.update(api_id='8', api_hash=sample['api_hash'], team_id='0000000000',
                  bundle_id='fun.auragram.client.personaltest')
    return config


def unsigned_device_rule_patch(reverse=False, check=False):
    args = ['git', '-C', str(ROOT / 'build-system/bazel-rules/rules_apple'), 'apply']
    if reverse:
        args.append('--reverse')
    if check:
        args.append('--check')
    args.append(str(AREA / 'patches/unsigned-device.patch'))
    return command(args, check=not check).returncode == 0


def build(target, compile_only=False, build_number=1, personal_test=False, startup_smoke=False, own_api=False):
    if own_api and not personal_test:
        raise ValueError('Own API sideload mode requires --personal-test.')
    if startup_smoke and (target != 'simulator' or not compile_only or personal_test):
        raise ValueError('Startup smoke requires a no-login compile-only simulator build.')
    if personal_test and (target != 'device' or compile_only):
        raise ValueError('Personal test mode requires a device build and cannot use compile-only.')
    report = doctor(require_macos=True)
    if report['errors']:
        raise ValueError('; '.join(report['errors']))
    output = AREA / '.build'
    output.mkdir(exist_ok=True)
    if personal_test:
        config_path = output / 'configuration.personal-test.json'
        config_path.write_text(json.dumps(personal_test_config(own_api), indent=2) + '\n', encoding='utf-8')
        print('Unsigned personal iPhone build with ' + ('own API credentials.' if own_api else 'limited official sample API; not a public release.'))
    elif compile_only:
        if target != 'simulator':
            raise ValueError('Compile-only mode is allowed only for a simulator build, never a device IPA.')
        config = json.loads((AREA / 'configuration.example.json').read_text(encoding='utf-8'))
        config.update(api_id='0', api_hash='0' * 32, team_id='0000000000')
        config_path = output / 'configuration.compile-only.json'
        config_path.write_text(json.dumps(config, indent=2) + '\n', encoding='utf-8')
        print('Compilation check only: credentials are intentionally disabled; this is not a login-capable release.')
    else:
        if not LOCAL.exists():
            raise ValueError('Run python3 auragram/tool.py init and fill the local configuration first.')
        config = validate_config(json.loads(LOCAL.read_text(encoding='utf-8')), device=target == 'device')
        config_path = LOCAL
    bazel_args = '--jobs=2 --//Telegram:disableProvisioningProfiles --//Telegram:disableExtensions'
    if personal_test:
        bazel_args += ' --features=disable_legacy_signing'
    if personal_test or startup_smoke:
        bazel_args += ' --define=auragramPersonalTest=true'
    args = [sys.executable, ROOT / 'build-system/Make/Make.py',
            '--cacheDir', Path.home() / 'Library/Caches/AuraGram/bazel',
            '--bazelArguments=' + bazel_args,
            'build', '--configurationPath', config_path, '--xcodeManagedCodesigning',
            '--buildNumber', str(build_number), '--configuration', 'debug_sim_arm64' if target == 'simulator' else 'debug_arm64',
            '--outputBuildArtifactsPath', output / ('personal-test-device' if personal_test else 'compile-check-simulator' if compile_only else target)]
    applied_patch = False
    if personal_test and not unsigned_device_rule_patch(reverse=True, check=True):
        if not unsigned_device_rule_patch(check=True):
            raise ValueError('The pinned unsigned-device rule patch no longer applies; review the rules_apple source.')
        unsigned_device_rule_patch()
        applied_patch = True
    try:
        return subprocess.call(list(map(str, args)), cwd=ROOT)
    finally:
        if applied_patch:
            unsigned_device_rule_patch(reverse=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest='action', required=True)
    init = actions.add_parser('init')
    init.add_argument('--from-env', action='store_true')
    check = actions.add_parser('doctor')
    check.add_argument('--require-macos', action='store_true')
    check.add_argument('--skip-submodules', action='store_true')
    check.add_argument('--report', type=Path)
    compile = actions.add_parser('build')
    compile.add_argument('--target', choices=['simulator', 'device'], default='simulator')
    compile.add_argument('--compile-only', action='store_true')
    compile.add_argument('--personal-test', action='store_true')
    compile.add_argument('--own-api', action='store_true')
    compile.add_argument('--startup-smoke', action='store_true')
    compile.add_argument('--build-number', type=int, default=1)
    args = parser.parse_args()
    try:
        if args.action == 'init':
            initialize(args.from_env)
            return 0
        if args.action == 'doctor':
            report = doctor(args.require_macos, args.skip_submodules)
            text = json.dumps(report, indent=2)
            print(text)
            if args.report:
                args.report.parent.mkdir(parents=True, exist_ok=True)
                args.report.write_text(text + '\n', encoding='utf-8')
            return 1 if report['errors'] else 0
        return build(args.target, args.compile_only, args.build_number, args.personal_test, args.startup_smoke, args.own_api)
    except (ValueError, RuntimeError) as error:
        print(str(error), file=sys.stderr)
        return 2


if __name__ == '__main__':
    raise SystemExit(main())
