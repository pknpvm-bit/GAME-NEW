extends Node3D
## Owns the combatants: spawns the AI, tracks who is alive, holds the safe-zone circle
## (static for now; Phase 7 makes it shrink) and announces kills involving the player.

signal feed(text: String)
signal match_ended(rec: Dictionary)

const BotScript := preload("res://scripts/ai/ai_bot.gd")
const SquadMgr := preload("res://scripts/ai/squad_manager.gd")
const PHASES := [
    {"wait": 140.0, "shrink": 60.0, "radius": 520.0, "dmg": 1.0},
    {"wait": 80.0, "shrink": 50.0, "radius": 330.0, "dmg": 2.0},
    {"wait": 60.0, "shrink": 45.0, "radius": 190.0, "dmg": 4.0},
    {"wait": 45.0, "shrink": 35.0, "radius": 100.0, "dmg": 7.0},
    {"wait": 30.0, "shrink": 30.0, "radius": 45.0, "dmg": 10.0},
    {"wait": 20.0, "shrink": 25.0, "radius": 10.0, "dmg": 15.0},
]
const MapData := preload("res://scripts/world/map_data.gd")
const NAMES := ["Arjun", "Bhim", "Karan", "Rohan", "Vikram", "Aarav", "Dev", "Ishaan", "Kabir", "Raj",
    "Sameer", "Tara", "Meera", "Anika", "Riya", "Diya", "Priya", "Neha", "Sita", "Lata",
    "Yash", "Nikhil", "Manish", "Gopal", "Suresh", "Anand", "Harsh", "Veer", "Om", "Jai"]

var player_combat
var loot
var fx
var bus
var loot_points: Array = []
var cover_points: Array = []
var flat_ground := false
var zone_center := Vector2.ZERO
var zone_radius := 1200.0
var goal_center := Vector2.ZERO
var goal_radius := 1200.0
var zone_version := 0
var zone_text := ""
var zone_dmg := 0.0
var zone_enabled := false
var match_time := 0.0
var match_over := false
var _zphase := -1
var _zstate := "idle"
var _zt := 0.0
var _from_c := Vector2.ZERO
var _from_r := 1200.0
var _dmg_t := 0.0
var _wall: MeshInstance3D
var bots: Array = []
var combatants: Array = []
var alive := 1
var squads
var drop = null
var lod_scale := 1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
    add_to_group("match")
    squads = SquadMgr.new(self)

func _process(delta: float) -> void:
    if squads != null and bots.size() > 0:
        squads.update(delta)
    if match_over:
        return
    if bots.size() > 0 and not flat_ground:
        match_time += delta
    _update_zone(delta)

func setup(pc, lp: Array, cp: Array, flat: bool) -> void:
    player_combat = pc
    loot = pc.loot
    fx = pc.fx
    bus = get_tree().get_first_node_in_group("bus")
    loot_points = lp
    cover_points = cp
    flat_ground = flat
    combatants.append(pc)
    if flat:
        zone_radius = 70.0
        goal_radius = 70.0

func player_pos() -> Vector3:
    return player_combat.player.global_position

func ground_y(x: float, z: float) -> float:
    if flat_ground:
        return 0.0
    return MapData.height_at(x, z)

func _spawn_y(x: float, z: float) -> float:
    var gy := MapData.height_at(x, z)
    if gy < 0.8 or gy > 40.0:
        return -999.0
    var q := PhysicsRayQueryParameters3D.create(Vector3(x, gy + 60.0, z), Vector3(x, gy - 10.0, z), 1)
    var r := get_world_3d().direct_space_state.intersect_ray(q)
    if r.is_empty():
        return gy
    var hp: Vector3 = r["position"]
    if hp.y > gy + 1.2:
        return -999.0   # would be on a roof or tree trunk
    return hp.y

## Full match: bots are deployed as a random mix of solos and squads (new mix every match).
func spawn_bots(count: int, avoid_xz: Vector2) -> void:
    _rng.seed = int(Time.get_ticks_msec())
    var sizes: Array = []
    var left := count
    while left > 0:
        var r := _rng.randf()
        var s := 1 if r < 0.35 else (2 if r < 0.6 else (3 if r < 0.82 else 4))
        s = mini(s, left)
        sizes.append(s)
        left -= s
    var anchors: Array = []
    var idx := 0
    var n_squads := 0
    var n_solo := 0
    for gsize in sizes:
        var anchor := _find_anchor(avoid_xz, anchors)
        if is_inf(anchor.x):
            continue
        anchors.append(anchor)
        var members: Array = []
        for k in int(gsize):
            var p := anchor
            if k > 0:
                p = anchor + Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-12.0, 12.0))
            var y := _spawn_y(p.x, p.y)
            if y < -900.0:
                p = anchor
                y = _spawn_y(p.x, p.y)
                if y < -900.0:
                    continue
            members.append(_add_bot(Vector3(p.x, y + 0.05, p.y), idx, false))
            idx += 1
        if members.size() >= 2:
            squads.form(members)
            n_squads += 1
        elif members.size() == 1:
            n_solo += 1
    feed.emit("%d opponents: %d squads, %d solo" % [idx, n_squads, n_solo])

func _find_anchor(avoid_xz: Vector2, anchors: Array) -> Vector2:
    for t in 300:
        var x := _rng.randf_range(-650.0, 650.0)
        var z := _rng.randf_range(-650.0, 650.0)
        var p := Vector2(x, z)
        if p.distance_to(avoid_xz) < 150.0 or absf(x - MapData.river_x(z)) < 60.0:
            continue
        var ok := true
        for q in anchors:
            if p.distance_to(q) < 60.0:
                ok = false
        if not ok or _spawn_y(x, z) < -900.0:
            continue
        return p
    return Vector2(INF, INF)

## Practice arena: a few armed bots on a ring around the player.
func spawn_practice_bots(count: int) -> void:
    _rng.seed = int(Time.get_ticks_msec())
    for i in count:
        var ang := TAU * float(i) / float(count) + 0.4
        var pb := _add_bot(Vector3(cos(ang) * 32.0, 0.05, sin(ang) * 32.0), i, true)
        pb.call("alert_to", player_combat)
    if bots.size() >= 4:
        squads.form([bots[0], bots[1]])

func _add_bot(pos: Vector3, idx: int, loadout: bool) -> Node:
    var b := CharacterBody3D.new()
    b.set_script(BotScript)
    var nm := "%s_%02d" % [NAMES[idx % NAMES.size()], idx + 1]
    b.call("setup", self, nm, _rng.randi())
    b.position = pos
    add_child(b)
    if drop != null:
        var info: Dictionary = drop.call("plan_for", Vector2(pos.x, pos.z))
        b.call("setup_drop", info["from"], pos, info["delay"], _rng.randf_range(30.0, 42.0))
    if loadout:
        b.call("give_loadout")
    elif Game.BOTS_START_ARMED:
        b.call("give_pistol")
    bots.append(b)
    combatants.append(b)
    alive += 1
    return b

# ---------------- safe zone ----------------
func start_match() -> void:
    match_time = 0.0
    zone_enabled = not flat_ground
    if zone_enabled:
        zone_center = Vector2.ZERO
        zone_radius = 1200.0
        _build_wall()
        _begin_phase(0)

func _fmt(t: float) -> String:
    var secs := maxi(int(t), 0)
    return "%d:%02d" % [floori(float(secs) / 60.0), secs % 60]

func _begin_phase(i: int) -> void:
    _zphase = i
    var ph: Dictionary = PHASES[i]
    _from_c = zone_center
    _from_r = zone_radius
    var nr: float = ph["radius"]
    var max_off := maxf(_from_r - nr, 0.0)
    var nc := _from_c
    for t in 30:
        var a := _rng.randf() * TAU
        var d := max_off * sqrt(_rng.randf()) * 0.9
        var c := _from_c + Vector2(cos(a), sin(a)) * d
        if absf(c.x) + nr < 780.0 and absf(c.y) + nr < 780.0:
            nc = c
            break
    goal_center = nc
    goal_radius = nr
    zone_dmg = float(ph["dmg"])
    _zstate = "wait"
    _zt = float(ph["wait"])
    zone_version += 1
    feed.emit("Safe zone %d is marked on the map" % (i + 1))

func _build_wall() -> void:
    var cm := CylinderMesh.new()
    cm.top_radius = 1.0
    cm.bottom_radius = 1.0
    cm.height = 1.0
    cm.radial_segments = 72
    cm.rings = 1
    cm.cap_top = false
    cm.cap_bottom = false
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(0.2, 0.45, 1.0, 0.22)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    _wall = MeshInstance3D.new()
    _wall.mesh = cm
    _wall.material_override = mat
    _wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_wall)

func _update_zone(delta: float) -> void:
    if not zone_enabled:
        return
    _zt -= delta
    if _zstate == "wait":
        zone_text = "ZONE %d closes in %s" % [_zphase + 1, _fmt(_zt)]
        if _zt <= 0.0:
            _zstate = "shrink"
            var ph: Dictionary = PHASES[_zphase]
            _zt = float(ph["shrink"])
            feed.emit("The safe zone is shrinking!")
            Sfx.play2d("zone")
    elif _zstate == "shrink":
        var ph2: Dictionary = PHASES[_zphase]
        var total: float = ph2["shrink"]
        var t := clampf(1.0 - _zt / total, 0.0, 1.0)
        zone_center = _from_c.lerp(goal_center, t)
        zone_radius = lerpf(_from_r, goal_radius, t)
        zone_text = "ZONE %d SHRINKING %s" % [_zphase + 1, _fmt(_zt)]
        if _zt <= 0.0:
            zone_center = goal_center
            zone_radius = goal_radius
            if _zphase + 1 < PHASES.size():
                _begin_phase(_zphase + 1)
            else:
                _zstate = "final"
                zone_text = "FINAL ZONE"
    _dmg_t += delta
    if _dmg_t >= 1.0:
        _dmg_t = 0.0
        for c in combatants.duplicate():
            if bool(c.dead) or bool(c.get("airborne")):
                continue
            var p: Vector3 = c.global_position
            if Vector2(p.x, p.z).distance_to(zone_center) > zone_radius:
                c.zone_damage(zone_dmg)
    if _wall != null:
        _wall.scale = Vector3(zone_radius, 150.0, zone_radius)
        _wall.position = Vector3(zone_center.x, 60.0, zone_center.y)

# ---------------- match end ----------------
func end_match(won: bool, rank: int) -> void:
    if match_over:
        return
    match_over = true
    var pc = player_combat
    var shots := int(pc.shots)
    var acc := float(pc.hits) / float(shots) if shots > 0 else 0.0
    var rec := {"won": won, "rank": rank, "kills": int(pc.kills), "damage": int(pc.damage_dealt),
        "time": match_time, "accuracy": acc, "revive_used": bool(pc.revive_used),
        "date": Time.get_datetime_string_from_system()}
    match_ended.emit(rec)

func _name_of(n) -> String:
    if n == null:
        return "The storm"
    var bn = n.get("bot_name")
    if bn != null:
        return String(bn)
    return "You"

func on_death(victim, killer) -> void:
    alive = maxi(alive - 1, 0)
    combatants.erase(victim)
    if victim == player_combat or killer == player_combat:
        feed.emit("%s eliminated %s   (%d left)" % [_name_of(killer), _name_of(victim), alive])
    if flat_ground or match_over:
        return
    if victim == player_combat:
        end_match(false, alive + 1)
    elif alive <= 1 and not bool(player_combat.dead):
        end_match(true, 1)
