## 1.5.1 - CI self-test timeout diagnostics

- Increased the self-test timeout from 5 to 15 minutes while preserving failure behavior.
- Added actionable failure details to the GitHub Actions summary.
- Uploads the self-test log artifact even when the self-test fails.

# Changelog

## 1.5.0
- Replaced kinematic arcade cars with VehicleBody3D rigid-body vehicles, four suspension wheels, traction/steering wheels, collision bodies, braking and physics-driven handling.
- Added a synthesized positional engine loop whose pitch and volume respond to vehicle speed.
- Added automatic right-hand Skeleton3D/BoneAttachment3D weapon mounting for compatible imported character rigs; the combat weapon model now uses that mount.
- Added three island orientation/terrain-seed variants (normal, 180-degree rotated and mirrored) while retaining the same base island design.
- Improved imported GLB/GLTF character animation compatibility through existing Idle/Walk/Run/Jump/Death animation discovery.
- No high-poly character asset pack is bundled; Free Fire-equivalent visual quality still requires licensed/owned rigged character and environment assets.

## 1.4.0
- Added rotating daily and weekly offline challenges with separate progress and claimable coin rewards.
- Added Classic (50 combatants), Quick Clash (20 combatants) and Practice (10 combatants) match presets.
- Added two more selectable operator outfit palettes, plus extra procedural gear details and a visible low-poly rifle prop.
- Improved fallback idle, aiming and running pose blending.
- Added building fascia, corner trim and terrain material refinements.
- Improved arcade vehicle acceleration, coasting, steering response and wheel rotation.

## 1.3.0
- Added scattered weapon pickups and 3D ground weapon models.
- Removed AI visual-acquisition reaction delay.
- Added player stair/step-up assistance and improved floor snapping.
- Confirmed 3D gunshot sound playback for player and nearby bots.

## 1.2.0
- Added arcade drivable vehicles, timed parachute supply drops, player-led AI squads, quick radio pings, and downed squad-mate rescue.
- Improved built-in low-poly operator detail (helmet, vest, backpack, pads and boots).
- Added mobile HUD controls for DRIVE, SQUAD, PING, REVIVE and DROP.
- Voice chat and Free Fire-grade licensed character assets are not included; the project remains offline and uses original procedural fallback models until compatible GLB/GLTF assets are supplied.

## 1.1.0
- Added six offline missions with claimable coin rewards and six persistent achievements.
- Added four selectable operator uniform palettes for the built-in character.
- Added filmic colour grading and restrained glow on medium/high graphics presets.
- Made CI self-test and smoke-test failures block APK export.
- Removed the publicly committed signing key; release builds now require private GitHub signing secrets.

## 1.0.0
- Complete offline battle royale: 1 player + 49 AI, Indian-themed 1600 m map (village, city, residential, military base, railway station, industrial zone, desert, forests, river with bridges, open land).
- Match start: choose your landing spot on the map, plane flies over it, jump when you like, free-fall, parachute, hands-off auto-glide to your marker (or steer yourself). Bots drop from the same plane.
- 8 original weapons + grenades, loot with rarities, attachments, armor, healing, inventory.
- AI: vision and hearing, looting, travelling to the zone, cover, flanking, retreating, healing, grenades; temporary squads of at most 3 that share information and coordinate attacks.
- Shrinking safe zone (6 phases), exactly one revive per match, victory / defeat results, local match history.
- Synthesized sound, weather (clear / overcast / rain), procedural animations, optional free 3D models.
- Automatic tests in the GitHub build, performance governor, signed release APK with 500 MB check.
