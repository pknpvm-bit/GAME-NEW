# Testing

Nothing here replaces playing the game on a real phone, but the GitHub workflow now checks a lot automatically.

## What runs on every GitHub build (Actions tab)
1. **Validate project** - every .gd and .tscn must load.
2. **Self-test** (`scripts/tests/selftest.gd`) - about 250 logic/integration checks: map data, weapons, inventory,
   safe-zone schedule, squads, bot decisions (never sees the player without sight, retreats, travels to the zone...),
   player controls, shooting/reload/heal, armor, the ONE revive (second death is final), parachute drop,
   save data, sound synthesis, export settings.
3. **Smoke test** - the practice arena and the full world are started headless and run for a while; any
   `SCRIPT ERROR` / `Parse Error` fails the step. The log also has `PERF` lines.
4. **Export + APK size check** (500 MB limit) - real size printed in the run summary.

Self-test and smoke test are marked "continue on error" so a test failure never blocks the APK; look at the
**Summary** page of the run. All logs are in the `test-logs` artifact.

## What to send back
Open the run, copy the **Summary** section (Self-test, Smoke test, APK size) and send it. If a step is red,
send the red lines of its log.

## What is still NOT verified by anyone
Frame rate on real phones, touch feel, how the AI plays over a whole match, sound quality, battery/heat,
memory on low-end devices. Use Settings -> "Show performance stats" while playing and report FPS.

## Layout / touch checks (added in 0.9.1)
`screen layout and touch` and `bots fight the player` in the self-test reproduce the two problems found on the phone
(HUD with zero size; bots not shooting). If either fails in the Summary, send me those lines.

## 1.4.0 manual checks still required
- Launch the main menu and switch between Classic, Quick Clash and Practice; confirm the expected bot counts (49, 19 and 9).
- Complete matches on separate days/weeks and verify daily/weekly challenge progress and claimable rewards.
- Select all six operator outfits and inspect both procedural and imported-character paths.
- Inspect rifle prop alignment from third-person and aiming camera angles.
- Drive vehicles on flat ground and slopes; check acceleration, braking/coasting and wheel rotation.
- Test on a real Android device at Low, Medium and High graphics settings.


## Version 1.5.0 manual checks
- Start a match three times and confirm the island appears in normal, rotated and mirrored layouts; confirm river, road and zone labels align.
- Equip each weapon class while using a rigged GLB character with a recognized right-hand bone; check grip orientation and muzzle alignment.
- Enter a vehicle, accelerate, brake, reverse and steer; check wheel suspension, collision response and speed-sensitive engine loop.
- Repeat on Android hardware and check frame rate, thermal behavior, suspension stability and sound mix.
