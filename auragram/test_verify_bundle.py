"""Regression: arm64 alone cannot distinguish an iPhone from its simulator."""
# SPDX-License-Identifier: GPL-3.0-only
import io
from pathlib import Path
import plistlib
import struct
import tempfile
import unittest
import zipfile
from verify_bundle import macho_platforms, verify


def binary(platform):
    return struct.pack('<8I', 0xfeedfacf, 0x0100000c, 0, 2, 1, 24, 0, 0) + struct.pack('<6I', 0x32, 24, platform, 0, 0, 0)


class PlatformTests(unittest.TestCase):
    def test_arm64_platform_is_not_cpu_architecture(self):
        self.assertEqual(macho_platforms(io.BytesIO(binary(2))), [2])
        self.assertEqual(macho_platforms(io.BytesIO(binary(7))), [7])

    def test_all_fat_slices_are_checked(self):
        first, second = binary(2), binary(7)
        header = struct.pack('>II', 0xcafebabe, 2)
        header += struct.pack('>5I', 0x0100000c, 0, 48, len(first), 0)
        header += struct.pack('>5I', 0x0100000c, 0, 48 + len(first), len(second), 0)
        self.assertEqual(macho_platforms(io.BytesIO(header + first + second)), [2, 7])

    def test_missing_platform_is_rejected(self):
        with self.assertRaises(ValueError):
            macho_platforms(io.BytesIO(struct.pack('<8I', 0xfeedfacf, 0x0100000c, 0, 2, 0, 0, 0, 0)))

    def test_device_plist_cannot_hide_simulator_framework(self):
        info = dict(CFBundleDisplayName='AuraGram', CFBundleName='AuraGram',
                    CFBundleIdentifier='fun.auragram.client', CFBundleExecutable='AuraGram',
                    CFBundleIconName='AuraGram', CFBundleSupportedPlatforms=['iPhoneOS'])
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'test.ipa'
            for framework_platform in (7, 2):
                with zipfile.ZipFile(path, 'w') as archive:
                    archive.writestr('Payload/AuraGram.app/Info.plist', plistlib.dumps(info))
                    archive.writestr('Payload/AuraGram.app/AuraGramLogo.jpg', b'logo')
                    archive.writestr('Payload/AuraGram.app/aura_loader.png', b'\x89PNG\r\n\x1a\n' + bytes(8) + struct.pack('>II', 1728, 1536))
                    archive.writestr('Payload/AuraGram.app/AuraGram', binary(2))
                    archive.writestr('Payload/AuraGram.app/Frameworks/Core.framework/Core', binary(framework_platform))
                if framework_platform == 7:
                    with self.assertRaisesRegex(ValueError, 'Wrong Mach-O platform.*Core'):
                        verify(path, 'device')
                else:
                    self.assertEqual(len(verify(path, 'device')['verified_binary_platforms']), 2)
