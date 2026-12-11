# Development checklist
Legend: [x] written, [T] tested for real, [ ] not done. Nothing here has been run yet (no Godot in authoring environment).

## Phase 1: architecture and Android build
- [x] project.godot (Godot 4.3, GL Compatibility, landscape, ETC2/ASTC)
- [x] export_presets.cfg (Android, arm64-v8a, non-Gradle debug-signed APK)
- [x] GitHub Actions workflow (SDK, Godot 4.3, templates, import, validate, export, size check, artifact)
- [x] tools/validate.gd, autoload game.gd, boot scene
- [ ] First real GitHub Actions run (NOT TESTED)
- [ ] APK installed on a phone (NOT TESTED)

## Phase 2: menu, player, mobile controls
- Phase 1 build: confirmed working by the user on GitHub Actions
- [x] main menu: PLAY, CHARACTER (4 operator outfits), MISSIONS (6 claimable missions), ACHIEVEMENTS (6 unlocks), SETTINGS, PRACTICE MODE)
- [x] settings: graphics LOW/MEDIUM/HIGH (shadows, MSAA in arena), control size, opacity, camera sensitivity, saved locally
- [x] player: primitive-mesh body, third-person camera with wall collision, walk/run/sprint (by stick distance), jump, crouch, prone, aim zoom
- [x] touch HUD: floating joystick, look area, 12 buttons, multi-touch, FPS counter
- [x] test arena (crates, stairs, wall) as practice area
- [ ] NOT built yet: shooting, reload, swap, inventory, heal, map, interact (buttons exist but only show a notice)
- [ ] NOT built yet: drag-to-reposition buttons (only size/opacity/sensitivity are customizable now)
- [ ] Phase 2 code NOT TESTED in Godot yet
## Phase 3: map, terrain, buildings, environment
- [x] 1600 x 1600 m terrain (chunked mesh + heightmap collision), mountain ring at the edge, river valley with water
- [x] zones: village, modern city (grid, towers, enterable shops), residential, military base (wall, barracks, hangar, towers, crates, trucks), railway station (tracks, platform, canopy, train, water tower), industrial (warehouses, tanks, chimneys, containers), desert (dunes, cacti, rocks, huts), dense forests (+cabins), open land (barns, ruins)
- [x] roads (asphalt/gravel/dirt), 2+ river bridges with piers and collision, parked vehicles (static), trees/rocks with collision
- [x] full-screen MAP overlay with zone names, roads, loot points, player arrow (tap = DEBUG teleport)
- [x] loot point and cover point lists generated (used by Phase 4/5)
- [x] fog, quality-dependent shadows/MSAA/draw distance
- [ ] NOT TESTED: all of Phase 3 (never run in Godot; expect possible script errors on first run)
- [ ] NOT TESTED: load time on a phone, FPS, heightmap collision vs visual mismatch, building doors/stepping
- [ ] NOT built yet: weather effects, driving vehicles, swimming, real loot items (Phase 4), minimap in HUD (Phase 8)
## Phase 4: weapons, loot, inventory, combat
- [x] 8 original weapons (2 AR, 2 SMG, shotgun, sniper, pistol, khukri melee) + Agni grenade, 4 ammo types, 4 rarities (damage bonus)
- [x] hitscan shooting from the camera crosshair, spread (aim/crouch/prone/move/heat), recoil (camera kick), damage falloff, headshots (x2 on targets), shotgun pellets
- [x] reload (needs reserve ammo), auto-reload on empty, weapon switch, 3 gun slots + melee, drop/swap weapons
- [x] health, armor Lv1-3 (absorbs damage, has durability), bandage / medkit healing with cast time
- [x] attachments: 2x/4x scope (zoom), grip, muzzle brake, extended mag; backpack levels raise carry limits
- [x] loot: items generated from the Phase 3 loot points (tier 1-3) and cover spots, pickup with USE, pooled item visuals + labels
- [x] inventory screen (BAG): equip, drop, use heal, attach; combat HUD (health, armor, ammo, crosshair, hit marker, prompts)
- [x] practice mode: weapon rack with one of everything + 9 targets (3 moving)
- [x] death: player is frozen with a message (real revive logic is Phase 7)
- [ ] NOT TESTED: all of Phase 4 (and Phase 3, not built by the user yet) - never run in Godot
- [ ] NOT built yet: weapon/reload/footstep sounds and muzzle flash (Phase 8), enemies to shoot at (Phase 5), vehicle driving
## Phase 5: 49 AI opponents
- [x] 49 independent bots with randomized personality (aggression, skill, caution, greed, reaction time)
- [x] perception: vision cone + line-of-sight rays, gunshot hearing (radius depends on weapon and skill); bots never get the player's position for free
- [x] behaviours: loot (incl. walking through building doors), travel to the safe-zone circle, investigate noise, engage (strafe / keep preferred range), take cover, flank, retreat, heal, reload, switch weapon, throw grenades
- [x] bots shoot the player and each other (hitboxes, damage, armor, headshots); drop their gear when killed
- [x] level of detail: near bots full physics, far bots cheap kinematic with abstract fights; hidden when far
- [x] player hitboxes, gunshot noise, kill counter, ALIVE/KILLS HUD, kill feed for the player
- [x] practice mode: 4 armed bots around you
- [ ] NOT TESTED: everything in Phase 5 (and 3/4); expect tuning (bot accuracy/aggression, speed, stuck cases)
- [ ] NOT built yet: squads (Phase 6), shrinking zone + damage + victory screen (Phase 7), bot animation attachment of guns, navmesh pathfinding (bots steer with raycasts only, may get stuck on complex walls)
## Phase 6: dynamic squads and AI-vs-AI combat
- [x] random deployment mix every match: solos and squads of 2-4 (about 35% solo)
- [x] dynamic squads: friendly bots that meet while not fighting can team up or join a squad (max 4); squads break up when old, when a member drifts 200 m away for 25 s, or when fewer than 2 remain; leader re-elected when the leader dies
- [x] regroup: followers keep a formation slot (wedge / line / column) around the leader, the leader waits if the squad is spread out, bigger regroup after fights
- [x] share tactical info: seen enemies and heard gunshots are shared; an attacked member alerts the others (protect squad mates)
- [x] coordinated attacks: members take roles (anchor, flank left, flank right, support) and flank an enemy from opposite sides
- [x] no friendly fire inside a squad; squads fight other squads, solos and the player (AI vs AI was already in Phase 5)
- [x] far-away fights fire several shots per slow tick so they still resolve
- [x] practice mode: 2 of the 4 bots form a squad
- [ ] NOT TESTED: all of Phase 6 (and 3/4/5)
- [ ] NOT built yet: squad voice/pings, reviving downed squad mates, the player joining a squad
## Phase 7: safe zone, revive system, match completion
- [x] shrinking safe zone: 6 phases (about 10 minutes), next circle shown on the map before it closes, damage per second grows each phase, blue wall in the world, zone timer + direction arrow + "outside the zone" warning on the HUD
- [x] bots head for the next safe circle and take zone damage too (zone damage ignores armor)
- [x] revive: the player gets exactly ONE revive. First death -> downed for 4 s (invulnerable, enemies ignore you) -> back up with 50 HP and 5 s protection. Second death -> eliminated. HUD shows revive status
- [x] victory when only the player is left; defeat on the second death; results screen (rank, time survived, eliminations, damage, accuracy, revive used) with PLAY AGAIN / MAIN MENU
- [x] local save: match history (last 50) and totals shown on the main menu
- [x] practice mode has no zone and no match end (revive still works)
- [ ] NOT TESTED: all of Phase 7 (and 3-6)
- [ ] NOT built yet: deployment/drop sequence at match start (player simply spawns on the map), achievements/missions screens, airdrops, vehicles you can drive
## Phase 8: drop sequence, graphics, animation, sound, UI
- [x] DROP SEQUENCE: match starts in a plane (Indian tricolour livery) crossing the map; JUMP to leave (auto-jump at the end), free-fall with steering, JUMP again or automatic at 140 m opens the parachute, landing detection on terrain/roofs; bots appear from the same plane and glide down under parachutes before their AI starts; plane path + plane position shown on the map
- [x] sound: ALL synthesized in code (no files): 6 weapon types, reload, explosion, footsteps, hurt, hit/kill ticks, pickup, heal, zone warning, parachute, plane engine, wind, rain; positional 3D sound for shots/steps/explosions; volume slider in Settings
- [x] weather per match: clear / overcast / rain (rain particles + sound, fog and sky colour change)
- [x] animations: procedural walk / run / jump limb animation for the built-in character, gun kick on firing, reload gun-lower, bots sway while moving, death tilt, imported characters keep their own animations
- [x] effects: muzzle flash (pooled), tracers/impacts (Phase 4), explosion fireball, low-health red pulse
- [x] UI: shared theme (navy panels, saffron borders, rounded buttons) for menu, inventory and results; HUD additions
- [ ] NOT TESTED: all of Phase 8 (and 3-7); synthesized sounds are simple and may need tuning
- [ ] Graphics are still simple low-poly unless you add the CC0 models (assets/README.md). NOT done: character customization screen, missions/achievements screens, vehicles you can drive, vehicle sounds, grass/foliage detail, LOD for imported models beyond distance culling
## Phase 9: optimization and testing
- [x] automated self-test (scripts/tests/selftest.gd, ~250 checks): project structure, export settings, scenes, map data, weapons, inventory, safe-zone schedule + damage, squads, bot decisions/perception, player controls, shooting/reload/heal/armor, exactly-one revive, parachute drop, save data, sound synthesis, UI
- [x] CI smoke test: arena and full world run headless; SCRIPT ERROR / Parse Error fail the step; logs uploaded (test-logs artifact) and summarized on the run page; APK size shown in the summary
- [x] performance governor: measures FPS and lowers shadows / draw distance / bot update distance / tree range in 4 tiers (and raises them again); Settings toggles "Auto performance mode" and "Show performance stats" (FPS, draw calls, nodes, tier)
- [x] startup: sounds are generated in a background thread; world is built in visible stages so Android does not see one long freeze; FPS capped at 60 (battery/heat)
- [x] earlier optimizations kept: chunked terrain, MultiMesh batches, object pools (tracers, impacts, flashes, loot visuals), bot level of detail, shared collider body, texture compression ETC2/ASTC
- [ ] NOT VERIFIED: real-phone FPS, memory, battery, touch feel, full-match AI quality, sound quality. The tests were never executed by me; first CI run may show failing checks or test-code bugs
- [ ] Phase 10: final release APK, version/signing notes, release configuration
## Phase 10: final release configuration
- [x] workflow: debug builds on every push; RELEASE build (`--export-release`) on tags `v*` or manual run with release_build
- [x] removed public signing key; debug CI uses temporary key, release requires private GitHub signing secrets
- [x] version name from the tag, version code from the run number
- [x] checks: APK exists, signature verified (apksigner), size <= 500 MB (fails otherwise), real size + largest files + sha256 in the run summary
- [x] GitHub Release created automatically for tags with APK, checksum and notes from CHANGELOG.md
- [x] docs: INSTALL_bn.md (Bangla install guide), RELEASE.md, CHANGELOG.md, KNOWN_ISSUES.md, TESTING.md
- [ ] NOT VERIFIED: the workflow and release steps have never run; first run may need small fixes. Final APK size unknown until the first build (expected far below 500 MB)


## Graphics upgrade (asset-ready build, 0.4.1)
- [x] loader for free glTF/GLB models (characters with animation, weapons, trees, rocks, vehicles, city towers); automatic fallback to built-in shapes
- [x] sky colours, warm sun, filmic tonemapping; main menu shows how many model files were found
- [ ] NO models added yet (user must download CC0 packs into assets/models/*, see assets/README.md)
- [ ] NOT TESTED: loader, scale/orientation of real models (may need constants tuned), animations
- [ ] Known limits: guns are not attached to the character's hand bone; houses/barracks you can enter stay simple boxes


## Fixes 0.9.1 (after the first on-phone test of Phase 8)
- [x] FIXED: touch controls / HUD did nothing - full-screen Controls were created with set_anchors_preset (keeps size 0) instead of set_anchors_and_offsets_preset; the HUD had zero size so buttons were off-screen. Same fix applied to every full-screen UI (menu background, inventory, results, map, toasts)
- [x] bots: shots use a typed exclude array (possible cause of bots never damaging you), practice bots start aware and aggressive, world bots start with a pistol + 24 rounds (Game.BOTS_START_ARMED), debug lines for the 3 nearest bots under "Show performance stats"
- [x] new self-tests: HUD fills the screen / buttons on screen / joystick + fire + look logic; a bot facing the player must fire and hurt the player, player bullets must reach the bot
- [ ] NOT VERIFIED on a phone


## 1.0.0 changes (after on-phone feedback)
- [x] choose your landing spot (map select at match start, plane flies over it, marker beam, auto-glide, longer glide range, marker can be moved in the air); the debug teleport cheat is removed from normal play
- [x] squads capped at 3 (also when bots team up dynamically)
- [x] bots engage the moment they see you (wider view cone, faster reaction, more frequent perception) and shoot other bots; BOTDBG log lines
- [x] new self-tests: plane over chosen spot, auto-glide, squad cap, bots shoot each other, release setup


## 1.1.0 progression and visual update
- [x] 6 offline missions with match progress and claimable coin rewards
- [x] 6 persistent achievements
- [x] 4 selectable built-in operator uniform palettes
- [x] save persistence for mission progress, rewards, achievements and operator choice
- [x] medium/high graphics colour grading and glow
- [x] CI self-test and smoke-test failures now block APK export
- [ ] Godot parser/self-test run and Android device verification (not available in this authoring environment)


## Version 1.2.0 additions
- [x] Arcade driveable vehicles (6 roadside spawns; enter/exit and joystick steering).
- [x] Timed airdrop with parachute descent, beacon and high-tier loot.
- [x] Player-led squad: recruit up to two nearby unteamed AI bots.
- [x] Quick radio pings: enemy / loot / regroup / danger. Not live voice chat.
- [x] Squad bots enter downed state and can be rescued within 22 seconds.
- [x] Extra procedural tactical character details.
- [ ] NOT TESTED: Godot parsing/runtime, Android build, vehicle handling/collision, airdrop interaction, squad recruiting/rescue, FPS and memory.
- [ ] NOT INCLUDED: actual live voice chat (requires network voice infrastructure), external high-detail GLB/GLTF character packs, and commercial-game/Free Fire-equivalent art quality.


## 1.3.0 additions
- [x] Scattered weapon pickups with ground 3D weapon models and USE pickup interaction.
- [x] Zero deliberate bot reaction delay after visual target acquisition.
- [x] 3D gunfire audio path retained for player and nearby bots.
- [x] Low-step stair assistance and increased floor snap.
- [ ] Run Godot headless self-test and Android device playtest (Godot executable/device not available in this build environment).


## 1.4.0 additions (code added; runtime test pending)
- [x] Daily and weekly offline challenges with progress and coin claims
- [x] Classic, Quick Clash and Practice match-size presets
- [x] Procedural operator gear details and fallback rifle prop
- [x] Procedural idle/aim/run pose refinements
- [x] Building trim and terrain material polish
- [x] Arcade vehicle acceleration, coasting, steering and wheel rotation
- [ ] Separate map layouts and biome-specific gameplay
- [ ] Imported production-quality character/weapon assets and rig-specific attachment
- [ ] Full vehicle rigid-body physics and engine audio
- [ ] Android device performance and gameplay QA
