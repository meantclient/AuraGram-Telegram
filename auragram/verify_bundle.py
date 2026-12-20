"""Verify the identity of the compiled AuraGram app, rather than only its source settings."""
# SPDX-License-Identifier: GPL-3.0-only
# Additional terms: AURAGRAM-TERMS.md, limited to GPLv3 section 7(b)-(e).
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import struct
import zipfile


MAGICS = {b'\xcf\xfa\xed\xfe': ('<', 32), b'\xfe\xed\xfa\xcf': ('>', 32),
          b'\xce\xfa\xed\xfe': ('<', 28), b'\xfe\xed\xfa\xce': ('>', 28)}
FAT_MAGICS = {b'\xca\xfe\xba\xbe': ('>', False), b'\xbe\xba\xfe\xca': ('<', False),
              b'\xca\xfe\xba\xbf': ('>', True), b'\xbf\xba\xfe\xca': ('<', True)}


def macho_platforms(stream, offset=0):
    stream.seek(offset)
    magic = stream.read(4)
    if magic in FAT_MAGICS:
        endian, wide = FAT_MAGICS[magic]
        count = struct.unpack(endian + 'I', stream.read(4))[0]
        if not 0 < count <= 64:
            raise ValueError('Invalid Mach-O fat header')
        entries = stream.read(count * (32 if wide else 20))
        result = []
        for i in range(count):
            start = i * (32 if wide else 20)
            inner = struct.unpack_from(endian + ('Q' if wide else 'I'), entries, start + 8)[0]
            if inner < 8 + len(entries):
                raise ValueError('Invalid Mach-O slice offset')
            result.extend(macho_platforms(stream, offset + inner))
        return result
    if magic not in MAGICS:
        raise ValueError('Expected a Mach-O executable')
    endian, header_size = MAGICS[magic]
    stream.seek(offset)
    header = stream.read(header_size)
    cpu = struct.unpack_from(endian + 'I', header, 4)[0]
    count, size = struct.unpack_from(endian + 'II', header, 16)
    if size > 16 * 1024 * 1024 or count > size // 8:
        raise ValueError('Invalid Mach-O load command table')
    commands = stream.read(size)
    cursor, platforms = 0, []
    for _ in range(count):
        command, length = struct.unpack_from(endian + 'II', commands, cursor)
        if length < 8 or cursor + length > len(commands):
            raise ValueError('Invalid Mach-O load command')
        if command == 0x32:  # LC_BUILD_VERSION: distinguishes arm64 device from arm64 simulator.
            platforms.append(struct.unpack_from(endian + 'I', commands, cursor + 8)[0])
        elif command == 0x25:  # Legacy LC_VERSION_MIN_IPHONEOS predates arm64 simulators.
            platforms.append(7 if cpu in (7, 0x01000007) else 2)
        elif command == 0x24:
            platforms.append(1)
        cursor += length
    if len(platforms) != 1:
        raise ValueError('Missing or ambiguous Mach-O platform')
    return platforms


def check_loader(asset):
    if asset.read(8) != b'\x89PNG\r\n\x1a\n':
        raise ValueError('Invalid loader PNG signature')
    chunk = asset.read(8)
    # Xcode can add its CgBI chunk before IHDR when optimizing app resources.
    if chunk[4:] == b'CgBI':
        length = struct.unpack('>I', chunk[:4])[0]
        if length > 1024:
            raise ValueError('Invalid CgBI chunk')
        asset.read(length + 4)
        chunk = asset.read(8)
    if chunk != struct.pack('>I4s', 13, b'IHDR'):
        raise ValueError(f'Missing loader IHDR ({chunk.hex()})')
    dimensions = asset.read(8)
    if dimensions != struct.pack('>II', 1728, 1536):
        raise ValueError(f'Unexpected Aura loader dimensions ({dimensions.hex()})')


def verify(path, expected_platform=None):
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
        loader = info_path.rsplit('/', 1)[0] + '/aura_loader.png'
        if loader not in names:
            raise ValueError('Missing Aura loader atlas')
        with archive.open(loader) as asset:
            check_loader(asset)
        binaries = {}
        if expected_platform:
            plist_platform, binary_platform = {'device': ('iPhoneOS', 2), 'simulator': ('iPhoneSimulator', 7)}[expected_platform]
            if info.get('CFBundleSupportedPlatforms') != [plist_platform]:
                raise ValueError('The app Info.plist does not target ' + plist_platform)
            for name in names:
                if not name.startswith('Payload/') or name.endswith('/'):
                    continue
                with archive.open(name) as stream:
                    magic = stream.read(4)
                    if magic not in MAGICS and magic not in FAT_MAGICS:
                        continue
                    platforms = macho_platforms(stream)
                if any(value != binary_platform for value in platforms):
                    raise ValueError('Wrong Mach-O platform in ' + name + ': ' + str(platforms))
                binaries[name] = platforms
            executable = info_path.rsplit('/', 1)[0] + '/' + info['CFBundleExecutable']
            if executable not in binaries:
                raise ValueError('The main executable was not verified')
    with path.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    return {'display_name': info['CFBundleDisplayName'], 'short_name': info['CFBundleName'],
            'bundle_id': info['CFBundleIdentifier'], 'platforms': info.get('CFBundleSupportedPlatforms', []),
            'personal_test': info.get('AuraGramPersonalTest', False),
            'primary_icon': icon_name, 'verified_binary_platforms': binaries, 'bytes': path.stat().st_size,
            'sha256': digest}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ipa', type=Path)
    parser.add_argument('--report', type=Path)
    parser.add_argument('--platform', choices=['device', 'simulator'])
    args = parser.parse_args()
    result = verify(args.ipa, args.platform)
    text = json.dumps(result, indent=2)
    print(text)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(text + '\n')
