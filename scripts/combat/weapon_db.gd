extends RefCounted
## Static weapon and item definitions. All names and stats are original.

const AssetLib := preload("res://scripts/assets/asset_lib.gd")
const RARITY_NAMES := ["COMMON", "RARE", "EPIC", "LEGENDARY"]
const RARITY_COLORS := [Color(0.75, 0.75, 0.75), Color(0.3, 0.55, 1.0), Color(0.7, 0.35, 0.95), Color(1.0, 0.75, 0.15)]
const RARITY_DMG := [1.0, 1.08, 1.16, 1.25]
const ARMOR_REDUCTION := [0.0, 0.30, 0.45, 0.60]
const ARMOR_DURABILITY := [0.0, 80.0, 120.0, 160.0]
const AMMO_TYPES := ["5.56", "7.62", "9mm", "12g"]
const ZOOM_FOV := {"scope2": 30.0, "scope4": 16.0}

const ATTACH := {
    "scope2": {"name": "2x Scope", "slot": "scope", "types": ["ar", "smg", "sniper"]},
    "scope4": {"name": "4x Scope", "slot": "scope", "types": ["ar", "sniper"]},
    "grip": {"name": "Vertical Grip", "slot": "grip", "types": ["ar", "smg"]},
    "muzzle": {"name": "Muzzle Brake", "slot": "muzzle", "types": ["ar", "smg", "pistol", "sniper"]},
    "mag": {"name": "Extended Mag", "slot": "mag", "types": ["ar", "smg", "shotgun", "sniper", "pistol"]},
}

const WEAPONS := {
    "arjun": {"name": "Arjun AR", "type": "ar", "ammo": "5.56", "dmg": 30.0, "rpm": 600.0, "mag": 30, "reload": 2.4,
        "recoil": 1.0, "spread": 1.6, "range": 140.0, "auto": true, "pellets": 1, "color": Color(0.25, 0.27, 0.22)},
    "shakti": {"name": "Shakti AR", "type": "ar", "ammo": "7.62", "dmg": 40.0, "rpm": 450.0, "mag": 25, "reload": 2.8,
        "recoil": 1.5, "spread": 1.8, "range": 150.0, "auto": true, "pellets": 1, "color": Color(0.3, 0.25, 0.2)},
    "bhima": {"name": "Bhima SMG", "type": "smg", "ammo": "9mm", "dmg": 20.0, "rpm": 850.0, "mag": 35, "reload": 2.0,
        "recoil": 0.7, "spread": 2.4, "range": 70.0, "auto": true, "pellets": 1, "color": Color(0.2, 0.2, 0.25)},
    "nakul": {"name": "Nakul SMG", "type": "smg", "ammo": "9mm", "dmg": 17.0, "rpm": 1000.0, "mag": 30, "reload": 1.9,
        "recoil": 0.6, "spread": 2.8, "range": 60.0, "auto": true, "pellets": 1, "color": Color(0.35, 0.3, 0.15)},
    "vajra": {"name": "Vajra Shotgun", "type": "shotgun", "ammo": "12g", "dmg": 12.0, "rpm": 70.0, "mag": 6, "reload": 3.0,
        "recoil": 4.0, "spread": 5.0, "range": 35.0, "auto": false, "pellets": 8, "color": Color(0.4, 0.22, 0.15)},
    "garuda": {"name": "Garuda Sniper", "type": "sniper", "ammo": "7.62", "dmg": 95.0, "rpm": 40.0, "mag": 5, "reload": 3.4,
        "recoil": 5.0, "spread": 0.2, "range": 400.0, "auto": false, "pellets": 1, "color": Color(0.2, 0.3, 0.2)},
    "kavach": {"name": "Kavach Pistol", "type": "pistol", "ammo": "9mm", "dmg": 24.0, "rpm": 400.0, "mag": 12, "reload": 1.6,
        "recoil": 1.2, "spread": 1.2, "range": 60.0, "auto": false, "pellets": 1, "color": Color(0.15, 0.15, 0.18)},
    "khukri": {"name": "Khukri", "type": "melee", "ammo": "", "dmg": 55.0, "rpm": 90.0, "mag": 0, "reload": 0.0,
        "recoil": 0.0, "spread": 0.0, "range": 2.4, "auto": false, "pellets": 1, "color": Color(0.7, 0.7, 0.75)},
}

static func scope_fov(w: Dictionary) -> float:
    var att: Dictionary = w["att"]
    if att.has("scope"):
        return float(ZOOM_FOV[att["scope"]])
    if WEAPONS[w["id"]]["type"] == "sniper":
        return 28.0
    return 50.0

static func item_name(it: Dictionary) -> String:
    var k: String = it["kind"]
    match k:
        "weapon":
            return "%s [%s]" % [WEAPONS[it["id"]]["name"], RARITY_NAMES[it["rarity"]]]
        "ammo":
            return "%s ammo x%d" % [it["type"], it["n"]]
        "heal":
            return "Bandage" if it["id"] == "bandage" else "Medkit"
        "armor":
            return "Armor Lv%d" % it["level"]
        "attach":
            return ATTACH[it["id"]]["name"]
        "grenade":
            return "Agni Grenade x%d" % it["n"]
        "backpack":
            return "Backpack Lv%d" % it["level"]
    return "?"

static func item_color(it: Dictionary) -> Color:
    var k: String = it["kind"]
    match k:
        "weapon":
            return RARITY_COLORS[it["rarity"]]
        "ammo":
            return Color(0.9, 0.75, 0.2)
        "heal":
            return Color(0.3, 0.85, 0.4) if it["id"] == "bandage" else Color(0.95, 0.95, 0.95)
        "armor":
            return Color(0.3, 0.5, 0.8)
        "attach":
            return Color(1.0, 0.5, 0.15)
        "grenade":
            return Color(0.25, 0.4, 0.2)
        "backpack":
            return Color(0.55, 0.38, 0.2)
    return Color.WHITE

static func item_size(it: Dictionary) -> Vector3:
    var k: String = it["kind"]
    match k:
        "weapon":
            return Vector3(0.8, 0.15, 0.22)
        "ammo":
            return Vector3(0.3, 0.2, 0.3)
        "heal":
            return Vector3(0.3, 0.25, 0.3)
        "armor":
            return Vector3(0.5, 0.5, 0.25)
        "attach":
            return Vector3(0.25, 0.15, 0.25)
        "grenade":
            return Vector3(0.2, 0.2, 0.2)
        "backpack":
            return Vector3(0.45, 0.5, 0.3)
    return Vector3(0.3, 0.3, 0.3)

static func build_model(id: String) -> Node3D:
    var wd: Dictionary = WEAPONS[id]
    var t: String = wd["type"]
    var asset_model := AssetLib.make_weapon(t)
    if asset_model != null:
        return asset_model
    var root := Node3D.new()
    var dims := Vector3(0.07, 0.12, 0.8)
    match t:
        "smg":
            dims = Vector3(0.07, 0.12, 0.5)
        "shotgun":
            dims = Vector3(0.08, 0.1, 0.85)
        "sniper":
            dims = Vector3(0.06, 0.1, 1.1)
        "pistol":
            dims = Vector3(0.05, 0.14, 0.25)
        "melee":
            dims = Vector3(0.04, 0.05, 0.5)
    var col: Color = wd["color"]
    _box(root, dims, Vector3.ZERO, col)
    if t == "ar" or t == "smg":
        _box(root, Vector3(0.05, 0.16, 0.08), Vector3(0.0, -0.12, dims.z * 0.1), col.darkened(0.3))
    if t == "sniper":
        _box(root, Vector3(0.05, 0.05, 0.2), Vector3(0.0, 0.09, 0.0), Color(0.1, 0.1, 0.12))
    return root

static func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    mi.material_override = m
    mi.position = pos
    parent.add_child(mi)
