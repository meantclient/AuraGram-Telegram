"""Launch the full no-login app in a fresh simulator with its App Group unavailable."""
# SPDX-License-Identifier: GPL-3.0-only
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import time
import zipfile
from verify_bundle import verify

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'auragram/.build/startup-smoke'
OUT.mkdir(parents=True, exist_ok=True)
ipa = ROOT / 'auragram/.build/compile-check-simulator/Telegram.ipa'
identity = verify(ipa, 'simulator')
assert identity['personal_test'], 'The startup test must explicitly enable the personal-test path'
with zipfile.ZipFile(ipa) as archive:
    archive.extractall(OUT / 'unpacked')
for name in identity['verified_binary_platforms']:
    (OUT / 'unpacked' / name).chmod(0o755)
app = next((OUT / 'unpacked/Payload').glob('*.app'))


def run(*args, capture=False):
    return subprocess.run(list(map(str, args)), check=True, text=True, capture_output=capture)


runtimes = json.loads(run('xcrun', 'simctl', 'list', 'runtimes', '-j', capture=True).stdout)['runtimes']
runtime = next(r['identifier'] for r in runtimes if r.get('isAvailable') and '.iOS-' in r['identifier'])
types = json.loads(run('xcrun', 'simctl', 'list', 'devicetypes', '-j', capture=True).stdout)['devicetypes']
device = next(d['identifier'] for d in types if d['name'] == 'iPhone 17 Pro')
udid = run('xcrun', 'simctl', 'create', 'AuraGram isolated startup check', device, runtime, capture=True).stdout.strip()
recorder = launcher = None
try:
    run('xcrun', 'simctl', 'boot', udid)
    run('xcrun', 'simctl', 'bootstatus', udid, '-b')
    run('xcrun', 'simctl', 'install', udid, app)
    container = Path(run('xcrun', 'simctl', 'get_app_container', udid, identity['bundle_id'], 'data', capture=True).stdout.strip())
    with (OUT / 'record.log').open('w') as log, (OUT / 'app.log').open('w') as app_log:
        recorder = subprocess.Popen(['xcrun', 'simctl', 'io', udid, 'recordVideo', '--codec=h264', '--force', str(OUT / 'startup.mp4')], stdout=log, stderr=log)
        deadline = time.monotonic() + 30
        while 'Recording started' not in (OUT / 'record.log').read_text():
            if recorder.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError('Simulator recording failed to start')
            time.sleep(0.1)
        environment = dict(os.environ, SIMCTL_CHILD_AURAGRAM_FORCE_PRIVATE_STORAGE='1')
        launcher = subprocess.Popen(['xcrun', 'simctl', 'launch', '--console', udid, identity['bundle_id'], '--auragram-preview-phone'], env=environment, stdout=app_log, stderr=subprocess.STDOUT)
        diagnostic = container / 'Documents/auragram-startup.json'
        required = {'private-storage', 'storage-ready', 'scene-attached', 'authorization-presented'}
        deadline = time.monotonic() + 120
        while True:
            stages = json.loads(diagnostic.read_text())['stages'] if diagnostic.exists() else []
            if any(stage.startswith('failure-') for stage in stages):
                raise RuntimeError('Startup failed: ' + str(stages))
            if required.issubset(stages):
                break
            if launcher.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError('Full app did not reach authorization: ' + str(stages))
            time.sleep(0.25)
        time.sleep(0.5)
        run('xcrun', 'simctl', 'io', udid, 'screenshot', OUT / 'authorization.png')
        phone_ready = container / 'Documents/auragram-phone-preview-ready.txt'
        deadline = time.monotonic() + 60
        while not phone_ready.exists():
            if launcher.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError('Native phone entry preview did not appear')
            time.sleep(0.25)
        time.sleep(1)
        run('xcrun', 'simctl', 'io', udid, 'screenshot', OUT / 'phone-entry.png')
        shutil.copyfile(diagnostic, OUT / 'startup.json')
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=30)
        recorder = None
    (OUT / 'scope.json').write_text(json.dumps({'scope': 'Full real app; fresh simulator; forced missing App Group; no account or login attempt.', 'runtime': runtime, 'required_stages': sorted(required)}))
finally:
    if recorder is not None and recorder.poll() is None:
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=30)
    if launcher is not None and launcher.poll() is None:
        launcher.terminate()
        launcher.wait(timeout=30)
    run('xcrun', 'simctl', 'shutdown', udid)
