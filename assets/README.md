# Optional 3D models (free, CC0)

The game works without anything in these folders (it then draws simple built-in shapes).
Put **glTF/GLB** files (low-poly!) into these FLAT folders, commit, and run the GitHub build again:

| folder                 | what goes in                                  | notes |
|------------------------|-----------------------------------------------|-------|
| `models/characters/`   | rigged, animated human characters             | animations named like Idle / Walk / Run / Jump / Death are picked automatically |
| `models/weapons/`      | gun / knife models                            | **file name must contain**: `rifle`, `smg`, `shotgun`, `sniper`, `pistol`, `knife` (rename files if needed) |
| `models/trees/`        | trees                                         | 3-8 variants are plenty |
| `models/rocks/`        | rocks / boulders                              | |
| `models/vehicles/`     | cars (one model is used for cars, trucks, buses with different scale) | |
| `models/towers/`       | tall city buildings / skyscrapers             | stretched to fit the lot |

Suggested free sources (CC0, no attribution required; check each pack's licence file):
- https://kenney.nl/assets  (e.g. Nature Kit, Car Kit, City Kit Commercial, Blaster Kit, Animated Characters)
- https://quaternius.com    (e.g. Ultimate Animated Character Pack, Ultimate Guns, Stylized Nature, low-poly nature/rock packs)

Pack names change; search the sites. Always download the **glTF / GLB** version.
If a model comes with a `Textures` folder, keep it next to the model file.
Keep it light: a few MB per category is enough (the APK limit is 500 MB).

Main menu shows "3D models found: ..." so you can check that the files were detected.


## Rigged character and hand-weapon setup (v1.5.0)
- Put a rigged, animated GLB/GLTF in `models/characters/`.
- Include an `AnimationPlayer` with animation names containing Idle, Walk, Run, Jump and/or Death.
- The player scans `Skeleton3D` for common right-hand bone names (`hand_r`, `RightHand`, `mixamorig:RightHand`, etc.) and attaches the equipped weapon with a `BoneAttachment3D`.
- If your rig uses a different bone name or hand orientation, adjust `_make_rig_weapon_mount()` in `scripts/player/player.gd`.
- Use only assets you own or are licensed to redistribute. No Free Fire proprietary models or textures are included.
