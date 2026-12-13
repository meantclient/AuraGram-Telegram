# Personal iPhone test

For the owner's own API credentials, use `--personal-test --own-api`. Values
come from `AURAGRAM_API_ID` / `AURAGRAM_API_HASH`, or the gitignored local config.
Incomplete environment credentials fail instead of silently using the sample.
The workflow's `api_source=own` reads repository Actions secrets and uploads only
the encrypted IPA. It never saves the compiler cache from a credentialed build,
because generated configuration and object files can contain API values.
This remains a personal sideload build with extensions disabled and private-storage
fallback enabled. It is not a signed distribution release.

The simulator IPA cannot be installed on an iPhone. Re-signing does not change its platform.

`python3 auragram/tool.py build --target device --personal-test` builds the full app
with `debug_arm64` (iPhoneOS), disables provisioning profiles/extensions and uses the
vendored rules_apple `disable_legacy_signing` feature. The result requires local
signing with the tester's installation tool. No Apple certificate is uploaded to CI.
The vendored iOS application rule omits the mandatory profile-embedding partial
only when `disable_legacy_signing` is explicitly selected and no profile is given;
normal signed builds still require their provisioning profile.
`tool.py` applies the checked-in `patches/unsigned-device.patch` to the pinned
rules_apple submodule for this invocation and reverses its own patch afterwards.

This explicitly selected mode uses only the official source tree's sample API ID 8.
It is restricted to personal testing, can encounter server-side limitations, and
must not be used for a public client release. Normal builds continue to require
the developer's own API credentials and reject the sample ID.
See [Telegram's API instructions](https://core.telegram.org/api/obtaining_api_id).

The `AuraGram personal iPhone test` workflow requires a public RSA X.509 recipient
certificate. It verifies the Info.plist and every Mach-O slice inside the completed
IPA: all must target iPhoneOS (platform 2), including every framework. Only then
does it encrypt the IPA with OpenSSL CMS AES-256-CBC and upload the ciphertext and
verification report. The recipient private key stays local in a gitignored
directory; it is never a workflow input. This avoids publishing a sample-API
client binary as a public release.

Device CI uses a separate compiler cache: restoring the simulator cache consumes
space without reusing the device object files. On disposable GitHub-hosted
runners it removes unused simulator devices/runtimes before compiling. After
packaging (including failed builds) it removes Bazel intermediate outputs before
archiving the persistent compiler cache, leaving space for the cache archive.

Decrypt the downloaded artifact locally:

```sh
openssl cms -decrypt -binary -inform DER -in AuraGram-personal-iphone.ipa.cms \
  -recip certificate.pem -inkey private.pem -out AuraGram-personal-iphone-unsigned.ipa
python3 auragram/verify_bundle.py AuraGram-personal-iphone-unsigned.ipa --platform device
```

The verification report validates platform and branding. It does not certify
physical installation, signing entitlements, or successful account login; those
must be checked on the tester's iPhone. No login code, password, or session file
should be sent to a build service or committed.

## Startup after personal signing

Personal builds are explicitly marked `AuraGramPersonalTest` in their Info.plist.
If the signing profile has no App Group, the main app uses its own Application
Support/AuraGram directory and its own signed keychain access group for passcode
credentials. Database encryption and keychain accessibility/biometric controls
remain in effect. Extensions are disabled for this build mode. Existing shared
storage is used when available; normal builds retain their original storage path.

`AuraGram full startup check` compiles the full app with disabled API credentials,
forces the missing-App-Group path in a fresh simulator, and requires private
storage, scene attachment, and authorization presentation before reporting success.
It records the real app's startup with simctl. The small startup-stage JSON contains
stage names only, without phone numbers, session data or API values. A simulator
pass still needs confirmation on the personally signed iPhone.
