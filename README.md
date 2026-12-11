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
See CHECKLIST.md. Current: 1.5.0 - offline battle royale with 49 AI opponents, three rotated/mirrored island variants, rig-aware weapon mounting and physics-driven vehicles. Choose your landing spot, parachute in, fight 49 bots, survive the shrinking zone. See INSTALL_bn.md, RELEASE.md, TESTING.md, KNOWN_ISSUES.md.


## Version 1.1.0 progression and visual update
- Functional offline operator outfit selection (4 built-in uniform palettes).
- Six match missions with coin rewards and six persistent achievements.
- Mission progress, unlocked achievements, coins and operator choice are saved locally.
- Higher graphics presets now add filmic colour grading and restrained glow; performance still needs device testing.
- CI tests now block APK export on self-test or smoke-test failure. Public signing key removed; release signing requires private GitHub secrets.


## Version 1.2.0 match features
- Six physics-driven vehicles spawn near roads; use DRIVE to enter/exit and the joystick to steer/throttle. VehicleBody3D, suspension wheels, traction, steering, braking and collision bodies are used.
- Supply airdrop arrives after 150 seconds, descends under a parachute, and releases a legendary sniper, Lv3 armor, medkit and ammo when opened.
- Player can recruit up to two nearby unteamed bots into a player-led squad.
- Quick radio ping wheel (sequential ENEMY / LOOT / REGROUP / DANGER markers) shares tactical noise with squad AI. This is not live voice chat.
- Squad bots can be downed and rescued within 22 seconds; use REVIVE nearby and remain close for the 4-second rescue.
- Procedural operator meshes have extra tactical gear detail. GLB/GLTF character packs are still required for high-end commercial-game character fidelity.
- Godot runtime, Android device performance, vehicle collision/handling and multiplayer voice have not been verified. The game remains offline single-player.


## Version 1.3.0 additions
- 110 additional scattered weapon pickups across land areas; nearby weapon pickups show their 3D weapon model and can be collected with USE.
- Bots now have no deliberate reaction delay after acquiring visual contact and begin firing as soon as their combat logic permits.
- Gunshot audio is played in 3D for player and nearby AI shots (existing synthesized weapon sounds).
- Player movement now includes a small step-up assist and longer floor snap for low stairs and uneven terrain.

## Version 1.4.0 additions
- Daily and weekly offline challenges with local progress and coin rewards.
- Classic, Quick Clash and Practice match-size presets.
- Six selectable procedural outfit palettes, extra character gear, and improved fallback movement poses.
- Refined building trim/terrain materials and improved arcade vehicle handling.

Three map variants rotate or mirror the same base island; they are not fully independent authored maps. Rigged GLB/GLTF characters with common right-hand bone names can mount weapons through BoneAttachment3D. Engine sound is synthesized. Production-quality Free Fire-level character assets are not bundled: add properly licensed/owned GLB/GLTF packs and run Godot/Android QA to reach that production level.
