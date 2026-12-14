"""Compile the actual UIKit dock in an isolated simulator fixture and record passive evidence."""
import json
import os
from pathlib import Path
import plistlib
import platform
import signal
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'auragram/.build/visual'
OUT.mkdir(parents=True, exist_ok=True)
APP = OUT / 'AuraGramPreview.app'
APP.mkdir(exist_ok=True)

def run(*args, capture=False):
    return subprocess.run(list(map(str, args)), check=True, text=True, capture_output=capture)

sdk = run('xcrun', '--sdk', 'iphonesimulator', '--show-sdk-path', capture=True).stdout.strip()
run('xcrun', '--sdk', 'iphonesimulator', 'swiftc', '-D', 'AURAGRAM_PREVIEW', '-swift-version', '5', '-parse-as-library',
    '-target', f'{platform.machine()}-apple-ios18.0-simulator', '-sdk', sdk,
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramAppearance.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraOptions.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramCosmetics.swift',
    ROOT / 'submodules/TelegramPresentationData/Sources/AuraGramMarket.swift',
    ROOT / 'submodules/TabBarUI/Sources/AuraGramDockView.swift',
    ROOT / 'auragram/visual/Preview.swift', '-o', APP / 'AuraGramPreview')
with (APP / 'Info.plist').open('wb') as f:
    plistlib.dump({'CFBundleIdentifier': 'fun.auragram.visualcheck', 'CFBundleExecutable': 'AuraGramPreview',
        'CFBundleName': 'AuraGramPreview', 'CFBundlePackageType': 'APPL', 'CFBundleVersion': '1',
        'CFBundleShortVersionString': '1.0', 'MinimumOSVersion': '18.0', 'UIDeviceFamily': [1],
        'UILaunchScreen': {}, 'UIRequiredDeviceCapabilities': ['arm64'] if platform.machine() == 'arm64' else [],
        'UIApplicationSceneManifest': {'UIApplicationSupportsMultipleScenes': False,
            'UISceneConfigurations': {'UIWindowSceneSessionRoleApplication': [{'UISceneConfigurationName': 'Default'}]}}}, f)
run('codesign', '--force', '--sign', '-', APP)
if '--compile-only' in sys.argv:
    print('Actual UIKit dock compiled successfully. Simulator recording was not requested.')
    raise SystemExit(0)
runtimes = json.loads(run('xcrun', 'simctl', 'list', 'runtimes', '-j', capture=True).stdout)['runtimes']
runtime = next(r['identifier'] for r in runtimes if r.get('isAvailable') and '.iOS-' in r['identifier'])
types = json.loads(run('xcrun', 'simctl', 'list', 'devicetypes', '-j', capture=True).stdout)['devicetypes']
device_type = next((d['identifier'] for d in types if d['name'] == 'iPhone 17 Pro'), None)
if device_type is None:
    device_type = next(d['identifier'] for d in types if d['name'].startswith('iPhone'))
udid = run('xcrun', 'simctl', 'create', 'AuraGram isolated visual check', device_type, runtime, capture=True).stdout.strip()
recording = None
launcher = None
app_log = None
try:
    run('xcrun', 'simctl', 'boot', udid)
    run('xcrun', 'simctl', 'bootstatus', udid, '-b')
    run('xcrun', 'simctl', 'install', udid, APP)
    data_container = Path(run('xcrun', 'simctl', 'get_app_container', udid, 'fun.auragram.visualcheck', 'data', capture=True).stdout.strip())
    documents = data_container / 'Documents'
    app_log = (OUT / 'app.log').open('w')
    launcher = subprocess.Popen(['xcrun', 'simctl', 'launch', '--console', udid, 'fun.auragram.visualcheck'], stdout=app_log, stderr=subprocess.STDOUT)
    deadline = time.monotonic() + 180
    while not (documents / 'ready.txt').exists():
        if launcher.poll() is not None:
            raise RuntimeError('Preview exited before its window was ready')
        if time.monotonic() > deadline:
            raise RuntimeError('Preview window did not become ready in 180 seconds')
        time.sleep(0.25)
    with (OUT / 'record.log').open('w') as log:
        recording = subprocess.Popen(['xcrun', 'simctl', 'io', udid, 'recordVideo', '--codec=h264', '--force', str(OUT / 'dock.mp4')], stdout=log, stderr=log)
        deadline = time.monotonic() + 60
        while 'Recording started' not in (OUT / 'record.log').read_text():
            if recording.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError('Simulator recorder did not become ready')
            time.sleep(0.1)
        (documents / 'start.txt').write_text('recording ready')
        deadline = time.monotonic() + 60
        while not (documents / 'completed.txt').exists():
            if launcher.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError('Preview did not complete its recorded phases')
            time.sleep(0.25)
        time.sleep(1)
        recording.send_signal(signal.SIGINT)
        recording.wait(timeout=30)
        recording = None
    run('xcrun', 'simctl', 'io', udid, 'screenshot', OUT / 'final-scrolled-list.png')
    geometry = data_container / 'Documents/geometry.json'
    assert json.loads(geometry.read_text()) == {'status': 'pass', 'cases': 36}, 'Native geometry assertions did not complete'
    assert (data_container / 'Documents/completed.txt').exists(), 'Fixture crashed or did not complete all phases'
    shutil.copyfile(geometry, OUT / 'geometry.json')
    run('xcrun', 'simctl', 'spawn', udid, 'log', 'show', '--last', '2m', '--style', 'compact', '--predicate', 'process == "AuraGramPreview"')
    (OUT / 'scope.json').write_text(json.dumps({'scope': 'Actual production AuraGramDockView, UIKit fixture. Not an authenticated Telegram session.',
        'runtime': runtime, 'device_type': device_type, 'udid': udid, 'phases_seconds': [0, 3, 5, 7, 9, 11, 13, 15, 17]}, indent=2))
finally:
    if recording is not None:
        recording.send_signal(signal.SIGINT)
        recording.wait(timeout=30)
    if launcher is not None and launcher.poll() is None:
        launcher.terminate()
        launcher.wait(timeout=30)
    if app_log is not None:
        app_log.close()
        print((OUT / 'app.log').read_text(errors='replace'))
    for path in (Path.home() / 'Library/Logs/DiagnosticReports').glob('AuraGramPreview*'):
        shutil.copyfile(path, OUT / (path.name + '.log'))
    run('xcrun', 'simctl', 'shutdown', udid)
