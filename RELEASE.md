# How to make a release

## Normal builds (every upload to main)
Push to `main` -> the workflow builds a **debug-signed** APK, runs the tests and shows size + signature in the run Summary.
Download it from the run page (artifact `BharatBattleRoyale-apk`).

## Release build (final APK)
Either
- create a tag like `v1.0.0` (GitHub -> Releases -> "Draft a new release" -> choose "Create new tag" -> Publish), or
- Actions -> "Build Android APK" -> "Run workflow" -> tick **release_build**.

The workflow then exports with `--export-release`, checks the file exists, is signed (apksigner) and is **<= 500 MB**
(it fails otherwise), prints the real size and the largest files, uploads the APK + sha256, and for tags attaches them
to a GitHub Release with notes from CHANGELOG.md.

## Signing
- No signing key is committed to this project.
- Debug builds without secrets use a temporary CI debug key. Each run can have a different signature, so uninstall the previous debug APK before installing a new one.
- Release builds require repository secrets: `ANDROID_KEYSTORE_BASE64` (base64 of your private `.keystore`), `ANDROID_KEYSTORE_PASSWORD`, and `ANDROID_KEY_ALIAS`.
- Back up your private keystore securely. Losing it prevents in-place updates of the published app. Never commit it to GitHub.

## Versions
`version/name` comes from the tag (v1.0.1 -> 1.0.1), `version/code` from the run number (always increasing).

## Size budget
The APK is far below 500 MB because everything is generated in code. If you add models, watch the
"Largest files inside the APK" list in the Summary.
