"""Compile AuraGram Mod Settings UI with warnings-as-errors and capture simulator screenshots."""
import json
from pathlib import Path
import plistlib
import platform
import signal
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
    '-target', f'{platform.machine()}-apple-ios18.0-simulator', '-sdk', sdk,
    ROOT / 'submodules/TelegramCore/Sources/AuraTimeline.swift',
    ROOT / 'submodules/TelegramCore/Sources/AuraStarMode.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraOptions.swift',
    ROOT / 'submodules/TabBarUI/Sources/AuraGramDockView.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramAppearance.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramCosmetics.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramMarket.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramSettingsTheme.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramCloudGiftsController.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramGiftDesigner.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramProxyPicker.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramMAX.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramNFTView.swift',
    ROOT / 'submodules/SettingsUI/Sources/AuraGramSettingsViews.swift',
    ROOT / 'submodules/AuthorizationUI/Sources/AuraGramOnboardingView.swift',
    ROOT / 'submodules/Display/Source/AuraLoaderView.swift',
    ROOT / 'submodules/Display/Source/AuraChatBrand.swift',
    ROOT / 'auragram/visual/SettingsPreview.swift',
    '-o', APP / 'AuraGramSettingsPreview'
)

logo = ROOT / 'Telegram/Telegram-iOS/Resources/AuraGramLogo.jpg'
shutil.copyfile(logo.with_name('aura_loader.png'), APP / 'aura_loader.png')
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
        'UIRequiredDeviceCapabilities': ['arm64'] if platform.machine() == 'arm64' else [],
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
recorder = None
try:
    run('xcrun', 'simctl', 'boot', udid)
    run('xcrun', 'simctl', 'bootstatus', udid, '-b')
    run('xcrun', 'simctl', 'install', udid, APP)
    data_container = Path(run('xcrun', 'simctl', 'get_app_container', udid, 'fun.auragram.settingspreview', 'data', capture=True).stdout.strip())
    documents = data_container / 'Documents'
    with (OUT / 'record.log').open('w') as log:
        recorder = subprocess.Popen(['xcrun', 'simctl', 'io', udid, 'recordVideo', '--codec=h264', '--force', str(OUT / 'settings.mp4')], stdout=log, stderr=log)
        deadline = time.monotonic() + 120
        while 'Recording started' not in (OUT / 'record.log').read_text():
            if recorder.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError('Settings recorder failed to start')
            time.sleep(0.1)
    launcher = subprocess.Popen(['xcrun', 'simctl', 'launch', udid, 'fun.auragram.settingspreview'])
    deadline = time.monotonic() + 180
    while not (documents / 'settings-done.txt').exists():
        if time.monotonic() > deadline:
            for src in documents.glob("*.png"):
                shutil.copyfile(src, OUT / src.name)
            raise RuntimeError('Settings preview did not finish capturing screens')
        time.sleep(0.25)
    for name in ['connections.png', 'max-chats.png', 'cloud-connect.png', 'cloud-creator.png', 'cloud-design.png', 'cloud-bottom-light.png', 'hub-top.png', 'hub-bottom.png', 'section-appearance.png', 'section-badges.png', 'section-tabbar.png', 'aura-loader.png', 'section-visual.png', 'section-confirm.png', 'section-cancel.png', 'section-balance.png', 'section-studio.png', 'section-telegram.png', 'section-chats.png', 'section-cards.png', 'section-privacy.png', 'onboarding-0.png', 'onboarding-1.png', 'onboarding-2.png', 'onboarding-3.png']:
        src = documents / name
        assert src.exists(), f'Missing screenshot {name}'
        shutil.copyfile(src, OUT / name)
    time.sleep(0.5)
    recorder.send_signal(signal.SIGINT)
    recorder.wait(timeout=30)
    recorder = None
finally:
    if recorder is not None and recorder.poll() is None:
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=30)
    if launcher is not None and launcher.poll() is None:
        launcher.terminate()
        launcher.wait(timeout=15)
    run('xcrun', 'simctl', 'shutdown', udid)
print('Captured all AuraGram settings screenshots successfully.')
