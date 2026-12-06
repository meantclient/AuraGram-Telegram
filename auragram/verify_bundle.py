"""Verify the identity of the compiled AuraGram app, rather than only its source settings."""
# SPDX-License-Identifier: GPL-3.0-only
# Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import zipfile


def verify(path):
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        info_path = next(n for n in names if n.startswith('Payload/') and n.count('/') == 2 and n.endswith('/Info.plist'))
        info = plistlib.loads(archive.read(info_path))
        if info.get('CFBundleDisplayName') != 'AuraGram' or info.get('CFBundleName') != 'AuraGram':
            raise ValueError('The main app still has an incorrect display or short name')
        primary = info.get('CFBundleIcons', {}).get('CFBundlePrimaryIcon', {})
        icon_name = primary.get('CFBundleIconName', info.get('CFBundleIconName'))
        if icon_name != 'AuraGram':
            raise ValueError('The compiled app is not using the AuraGram app icon')
        if not any(n.endswith('/AuraGramLogo.jpg') for n in names):
            raise ValueError('The settings logo was not bundled')
    return {'display_name': info['CFBundleDisplayName'], 'short_name': info['CFBundleName'],
            'bundle_id': info['CFBundleIdentifier'], 'platforms': info.get('CFBundleSupportedPlatforms', []),
            'primary_icon': icon_name, 'bytes': path.stat().st_size,
            'sha256': hashlib.file_digest(path.open('rb'), 'sha256').hexdigest()}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ipa', type=Path)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    result = verify(args.ipa)
    text = json.dumps(result, indent=2)
    print(text)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(text + '\n')
