"""Compile AuraGram Mod Settings UI with warnings-as-errors and capture simulator screenshots."""
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'auragram/.build/settings-visual'
OUT.mkdir(parents=True, exist_ok=True)
APP = OUT / 'AuraGramSettingsPreview.app'
APP.mkdir(exist_ok=True)


def run(*args, capture=False):
    return subprocess.run(list(map(str, args)), check=True, text=True, capture_output=capture)


sdk = run('xcrun', '--sdk', 'iphonesimulator', '--show-sdk-path', capture=True).stdout.strip()
run(
    'xcrun', '--sdk', 'iphonesimulator', 'swiftc',
    '-D', 'AURAGRAM_PREVIEW', '-swift-version', '5', '-warnings-as-errors', '-parse-as-library',
    '-target', 'arm64-apple-ios18.0-simulator', '-sdk', sdk,
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramAppearance.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramCosmetics.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramSettingsTheme.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramNFTView.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramSettingsViews.swift',
    ROOT / 'submodules/AuthorizationUI/Sources/AuraGramOnboardingView.swift',
    ROOT / 'auragram/visual/SettingsPreview.swift',
    '-o', APP / 'AuraGramSettingsPreview'
)

logo = ROOT / 'Telegram/Telegram-iOS/Resources/AuraGramLogo.jpg'
if logo.exists():
    shutil.copyfile(logo, APP / 'AuraGramLogo.jpg')

with (APP / 'Info.plist').open('wb') as f:
    plistlib.dump({
        'CFBundleIdentifier': 'fun.auragram.settingspreview',
        'CFBundleExecutable': 'AuraGramSettingsPreview',
        'CFBundleName': 'AuraGramSettingsPreview',
        'CFBundlePackageType': 'APPL',
        'CFBundleVersion': '1',
        'CFBundleShortVersionString': '1.0',
        'MinimumOSVersion': '18.0',
        'UIDeviceFamily': [1],
        'UILaunchScreen': {},
        'UIRequiredDeviceCapabilities': ['arm64'],
        'UIApplicationSceneManifest': {
            'UIApplicationSupportsMultipleScenes': False,
            'UISceneConfigurations': {'UIWindowSceneSessionRoleApplication': [{'UISceneConfigurationName': 'Default'}]}
        }
    }, f)

run('codesign', '--force', '--sign', '-', APP)

runtimes = json.loads(run('xcrun', 'simctl', 'list', 'runtimes', '-j', capture=True).stdout)['runtimes']
runtime = next(r['identifier'] for r in runtimes if r.get('isAvailable') and '.iOS-' in r['identifier'])
types = json.loads(run('xcrun', 'simctl', 'list', 'devicetypes', '-j', capture=True).stdout)['devicetypes']
device_type = next((d['identifier'] for d in types if d['name'] == 'iPhone 17 Pro'), None)
if device_type is None:
    device_type = next(d['identifier'] for d in types if d['name'].startswith('iPhone'))

udid = run('xcrun', 'simctl', 'create', 'AuraGram settings visual check', device_type, runtime, capture=True).stdout.strip()
launcher = None
try:
    run('xcrun', 'simctl', 'boot', udid)
    run('xcrun', 'simctl', 'bootstatus', udid, '-b')
    run('xcrun', 'simctl', 'install', udid, APP)
    data_container = Path(run('xcrun', 'simctl', 'get_app_container', udid, 'fun.auragram.settingspreview', 'data', capture=True).stdout.strip())
    documents = data_container / 'Documents'
    launcher = subprocess.Popen(['xcrun', 'simctl', 'launch', udid, 'fun.auragram.settingspreview'])
    deadline = time.monotonic() + 60
    while not (documents / 'settings-done.txt').exists():
        if time.monotonic() > deadline:
            raise RuntimeError('Settings preview did not finish capturing screens')
        time.sleep(0.25)
    for name in ['hub-top.png', 'hub-bottom.png', 'section-appearance.png', 'section-badges.png', 'section-privacy.png']:
        src = documents / name
        assert src.exists(), f'Missing screenshot {name}'
        shutil.copyfile(src, OUT / name)
finally:
    if launcher is not None and launcher.poll() is None:
        launcher.terminate()
        launcher.wait(timeout=15)
    run('xcrun', 'simctl', 'shutdown', udid)
print('Captured all AuraGram settings screenshots successfully.')
