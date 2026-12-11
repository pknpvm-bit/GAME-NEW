# Known issues and what is NOT verified

Honest list. The code was written without being able to run Godot, so the GitHub build is the first real test.

## Not verified by anyone yet
- Frame rate, memory, battery and heat on real phones (use Settings -> Show performance stats).
- How the AI plays over a whole 10-minute match (look at the BOTDBG lines and the bot debug lines on screen).
- Touch feel, sound quality, parachute handling.
- The automatic tests themselves (they may contain bugs; a failing test can be a test bug).

## Missing / simple
- The visual update is still stylized low-poly, not equivalent to Free Fire: high-quality licensed character, weapon, vehicle and environment GLB packs have not been bundled.
- Operator palette selection currently affects the built-in procedural character; imported character packs retain their own materials.
- Missions and achievements are offline match-progression systems; no online leaderboard or server-side anti-cheat exists.

- Bots steer with simple rays (no navmesh); they can get stuck on complex walls.
- No online play by design.


## Version 1.2.0 feature limits
- Vehicle physics is now based on VehicleBody3D but has no damage, fuel, gearbox or surface-specific tyre tuning.
- Radio ping markers are quick-command substitutes, not recorded/live squad voice. The project is offline single-player.
- Built-in characters remain stylized low-poly procedural meshes. Add properly licensed CC0/owned GLB/GLTF assets to reach a higher art standard; no Free Fire assets are included.
- New vehicle, airdrop, player squad and rescue features have not been run in Godot or on a phone in this environment.


## 1.3.0 notes
- Ground weapon models are assembled from the project's procedural weapon meshes; they are not high-detail scanned/AAA assets.
- Stair assistance targets low steps and does not guarantee traversal of every custom staircase or blocked building interior.
- AI firing is immediate after visual detection, but still depends on weapon range, ammunition, line of sight and its normal combat update.
- This is still an offline single-player game; no online multiplayer or voice chat is implied.


## 1.5.0 notes
- The three map variants rotate or mirror the same base island and alter terrain noise; they are not three completely hand-authored independent maps.
- Rigged character support searches common right-hand bone names. Unusual rigs may need a bone-name or attachment-offset adjustment. No high-poly realistic character GLB is bundled, so the built-in fallback remains stylized.
- VehicleBody3D suspension and tyre physics are now used, but the vehicle system does not include full damage, fuel, gearboxes, or per-surface tyre tuning. Physics behavior still requires Godot runtime testing.
- Engine audio is synthesized from the project's procedural sound generator, not a recorded real vehicle engine.
- Godot is not installed in this environment; GDScript parsing, runtime playtest, Android performance and APK export have not been verified.

## 1.4.0 notes
- Procedural operator refinements are not equivalent to a professionally rigged, high-poly Free Fire-grade character asset. Add properly licensed GLB/GLTF characters and weapon assets for that quality.
- The visible fallback weapon remains low-poly; imported rig alignment depends on the skeleton's hand bone names and model scale.
- Daily and weekly challenges are local/offline and use the device's system date; there is no server-authoritative reset.
- Quick Clash and Practice presets use the existing island layout with fewer bots; separate island maps are still not included.
- Vehicle physics has suspension and wheel traction, but no damage, fuel, gearbox or per-surface tyre tuning.
- No Godot executable is available in the build environment, so project parsing, runtime playtest and APK export could not be performed here.
