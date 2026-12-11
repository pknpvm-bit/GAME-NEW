extends Node3D
## World loot: a plain list of item dictionaries + a small pool of meshes/labels that are
## re-used for whatever items are near the player (hundreds of items, ~48 nodes).

const WeaponDB := preload("res://scripts/combat/weapon_db.gd")
const MapData := preload("res://scripts/world/map_data.gd")

const TABLES := {
    1: [[30, "ammo"], [20, "bandage"], [14, "weapon"], [10, "armor"], [8, "grenade"], [8, "attach"], [5, "medkit"], [5, "backpack"]],
    2: [[24, "ammo"], [12, "bandage"], [20, "weapon"], [10, "armor"], [8, "grenade"], [10, "attach"], [10, "medkit"], [6, "backpack"]],
    3: [[20, "ammo"], [8, "bandage"], [30, "weapon"], [12, "armor"], [8, "grenade"], [12, "attach"], [10, "medkit"], [8, "backpack"]],
}
const WEAPON_POOL := {
    1: ["kavach", "bhima", "vajra", "arjun"],
    2: ["arjun", "shakti", "bhima", "nakul", "vajra", "kavach"],
    3: ["arjun", "shakti", "nakul", "garuda", "vajra", "shakti"],
}

var player
var items: Array = []
var _rng := RandomNumberGenerator.new()
var _vis: Array = []
var _labels: Array = []
var _weapon_roots: Array = []
var _weapon_ids: Array = []
var _t := 0.0

func _ready() -> void:
    _rng.seed = 4242
    var bm := BoxMesh.new()
    for i in 40:
        var mi := MeshInstance3D.new()
        mi.mesh = bm
        var m := StandardMaterial3D.new()
        m.emission_enabled = true
        mi.material_override = m
        mi.visible = false
        add_child(mi)
        _vis.append(mi)
        var wr := Node3D.new()
        wr.visible = false
        add_child(wr)
        _weapon_roots.append(wr)
        _weapon_ids.append("")
    for i in 8:
        var l := Label3D.new()
        l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        l.pixel_size = 0.006
        l.font_size = 48
        l.outline_size = 12
        l.no_depth_test = true
        l.visible = false
        add_child(l)
        _labels.append(l)

func add(item: Dictionary, pos: Vector3) -> void:
    item["pos"] = pos
    items.append(item)

func drop(item: Dictionary, pos: Vector3) -> void:
    add(item.duplicate(), pos)

func remove(i: int) -> void:
    if i >= 0 and i < items.size():
        items.remove_at(i)

func nearest(pos: Vector3, radius: float) -> int:
    var best := -1
    var bd := radius
    for i in items.size():
        var ip: Vector3 = items[i]["pos"]
        var d := ip.distance_to(pos)
        if d < bd:
            bd = d
            best = i
    return best

func _process(delta: float) -> void:
    _t += delta
    if _t > 0.25:
        _t = 0.0
        _update()

func _update() -> void:
    if player == null:
        return
    var pp: Vector3 = player.global_position
    var near: Array = []
    for i in items.size():
        var ip: Vector3 = items[i]["pos"]
        var d := ip.distance_squared_to(pp)
        if d < 900.0:
            near.append([d, i])
    near.sort_custom(func(a, b): return a[0] < b[0])
    for k in _vis.size():
        var mi: MeshInstance3D = _vis[k]
        if k < near.size():
            var it: Dictionary = items[near[k][1]]
            var ip2: Vector3 = it["pos"]
            var sz := WeaponDB.item_size(it)
            var col := WeaponDB.item_color(it)
            mi.scale = sz
            mi.position = ip2 + Vector3(0.0, sz.y * 0.5, 0.0)
            var m := mi.material_override as StandardMaterial3D
            m.albedo_color = col
            m.emission = col * 0.5
            var is_weapon := String(it.get("kind", "")) == "weapon"
            mi.visible = not is_weapon
            var wr: Node3D = _weapon_roots[k]
            if is_weapon:
                var wid := String(it.get("id", "arjun"))
                if _weapon_ids[k] != wid:
                    for child in wr.get_children():
                        child.queue_free()
                    wr.add_child(WeaponDB.build_model(wid))
                    _weapon_ids[k] = wid
                wr.position = ip2 + Vector3(0.0, 0.18, 0.0)
                wr.rotation = Vector3(PI * 0.5, float(k) * 0.31, 0.0)
                wr.visible = true
            else:
                wr.visible = false
        else:
            mi.visible = false
            _weapon_roots[k].visible = false
    for k in _labels.size():
        var l: Label3D = _labels[k]
        if k < near.size() and float(near[k][0]) < 100.0:
            var it2: Dictionary = items[near[k][1]]
            var ip3: Vector3 = it2["pos"]
            l.text = WeaponDB.item_name(it2)
            l.modulate = WeaponDB.item_color(it2)
            l.position = ip3 + Vector3(0.0, 0.8, 0.0)
            l.visible = true
        else:
            l.visible = false

# ---------------- generation ----------------
func _pick(table: Array) -> String:
    var total := 0
    for e in table:
        total += int(e[0])
    var r := _rng.randi() % total
    for e in table:
        r -= int(e[0])
        if r < 0:
            return str(e[1])
    return "ammo"

func _rarity(tier: int) -> int:
    var r := _rng.randf()
    if tier == 1:
        return 0 if r < 0.8 else 1
    if tier == 2:
        return 0 if r < 0.5 else (1 if r < 0.85 else 2)
    return 1 if r < 0.35 else (2 if r < 0.75 else 3)

func _roll(tier: int) -> Dictionary:
    var kind := _pick(TABLES[tier])
    match kind:
        "ammo":
            var t: String = WeaponDB.AMMO_TYPES[_rng.randi() % 4]
            return {"kind": "ammo", "type": t, "n": _rng.randi_range(20, 45) + (15 if tier > 1 else 0)}
        "bandage":
            return {"kind": "heal", "id": "bandage"}
        "medkit":
            return {"kind": "heal", "id": "medkit"}
        "weapon":
            var pool: Array = WEAPON_POOL[tier]
            return {"kind": "weapon", "id": pool[_rng.randi() % pool.size()], "rarity": _rarity(tier)}
        "armor":
            var r := _rng.randf()
            var lv := 1
            if tier == 2:
                lv = 1 if r < 0.3 else (2 if r < 0.85 else 3)
            elif tier == 3:
                lv = 2 if r < 0.4 else 3
            elif r > 0.8:
                lv = 2
            return {"kind": "armor", "level": lv}
        "grenade":
            return {"kind": "grenade", "n": 1}
        "attach":
            var ids: Array = WeaponDB.ATTACH.keys()
            return {"kind": "attach", "id": ids[_rng.randi() % ids.size()]}
    return {"kind": "backpack", "level": clampi(_rng.randi_range(tier - 1, tier), 1, 3)}

func populate(points: Array, cover: Array) -> void:
    for p in points:
        var pos: Vector3 = p["pos"]
        var tier: int = p["tier"]
        var n := 2 if tier == 1 else 3
        var door: Array = p.get("door", [])
        for k in n:
            var it := _roll(tier)
            if door.size() == 2:
                it["door"] = door
            add(it, Vector3(pos.x + _rng.randf_range(-0.8, 0.8), pos.y - 0.35, pos.z + _rng.randf_range(-0.8, 0.8)))
    for cp in cover:
        if _rng.randf() < 0.3:
            var c: Vector3 = cp
            var gx := c.x + _rng.randf_range(-2.0, 2.0)
            var gz := c.z + _rng.randf_range(-2.0, 2.0)
            add(_roll(1), Vector3(gx, MapData.height_at(gx, gz) + 0.3, gz))
    # Scatter real weapon pickups across fields, roadsides and outskirts, not only buildings.
    var gun_ids := ["arjun", "shakti", "bhima", "nakul", "vajra", "garuda", "kavach"]
    for i in 110:
        var gx := _rng.randf_range(-690.0, 690.0)
        var gz := _rng.randf_range(-690.0, 690.0)
        if absf(gx - MapData.river_x(gz)) < 52.0:
            gx += 90.0 if gx < 0.0 else -90.0
        var gy := MapData.height_at(gx, gz)
        if gy < 0.5 or gy > 45.0:
            continue
        var wid: String = gun_ids[_rng.randi_range(0, gun_ids.size() - 1)]
        add({"kind": "weapon", "id": wid, "rarity": _rng.randi_range(0, 2)}, Vector3(gx, gy + 0.16, gz))

## Practice-mode weapon rack: one of everything.
func rack(o: Vector3) -> void:
    var list: Array = []
    var ids := ["arjun", "shakti", "bhima", "nakul", "vajra", "garuda", "kavach"]
    for i in ids.size():
        list.append({"kind": "weapon", "id": ids[i], "rarity": i % 4})
    for t in WeaponDB.AMMO_TYPES:
        list.append({"kind": "ammo", "type": t, "n": 60})
    for i in 3:
        list.append({"kind": "heal", "id": "bandage"})
    for i in 2:
        list.append({"kind": "heal", "id": "medkit"})
    for lv in range(1, 4):
        list.append({"kind": "armor", "level": lv})
    for id in WeaponDB.ATTACH.keys():
        list.append({"kind": "attach", "id": id})
    for i in 2:
        list.append({"kind": "grenade", "n": 2})
    for lv in range(1, 3):
        list.append({"kind": "backpack", "level": lv})
    for i in list.size():
        var row := floori(float(i) / 10.0)
        var col := i % 10
        add(list[i], o + Vector3(-6.5 + 1.3 * float(col), 0.3, 1.4 * float(row)))
