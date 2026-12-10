# Bharat Battle Royale
Offline single-player Indian-themed battle royale (50 combatants: 1 player + 49 AI). Godot 4.3, GDScript.

## Build the APK without installing anything
1. Create a new GitHub repository and upload all files of this folder (keep the `.github` folder).
2. Open the Actions tab, choose "Build Android APK", click Run workflow (it also runs on every push).
3. When finished, open the run and download the artifact `BharatBattleRoyale-apk`. Unzip it.
4. Copy the APK to your phone and install it (allow "install unknown apps").

The workflow fails if the APK is missing or larger than 500 MB, and prints the real size.

## Versions
Godot 4.3-stable, JDK 17, Android build-tools 34.0.0, platform android-34, NDK 23.2.8568313, ubuntu-22.04.

## Status
See CHECKLIST.md. Current: Phase 9 (automated tests, performance governor, smoke test in CI). See TESTING.md. PLAY = full map with loot; PRACTICE MODE = weapon rack + shooting targets.
