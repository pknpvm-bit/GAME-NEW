extends CharacterBody3D
## One AI combatant. Perceives with vision + hearing (never knows where the player is),
## loots weapons/gear, travels to the safe zone, fights other bots and the player,
## takes cover, flanks, retreats, heals, reloads, switches weapons, throws grenades.
## Level of detail: near bots use full physics; far bots are cheap kinematic walkers with
## abstract (dice-based) fights, so 49 bots stay affordable on a phone.

enum S { LOOT, TRAVEL, INVESTIGATE, ENGAGE, COVER, FLANK, RETREAT, HEAL, REGROUP, WAIT, DEAD }

const WeaponDB := preload("res://scripts/combat/weapon_db.gd")
const InventoryScript := preload("res://scripts/combat/inventory.gd")
const HitboxScript := preload("res://scripts/combat/hitbox.gd")
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
const AssetLib := preload("res://scripts/assets/asset_lib.gd")
const AnimDriver := preload("res://scripts/assets/anim_driver.gd")
const Humanoid := preload("res://scripts/ai/humanoid_mesh.gd")
const DropScript := preload("res://scripts/world/drop_sequence.gd")

const WALK := 2.6
const RUN := 5.0
const SPRINT := 7.0
const BOT_DMG := 0.75
const NOISE := {"ar": 120.0, "smg": 90.0, "shotgun": 110.0, "sniper": 170.0, "pistol": 70.0, "melee": 0.0}
const PREF_RANGE := {"ar": 40.0, "smg": 20.0, "shotgun": 10.0, "sniper": 100.0, "pistol": 25.0, "melee": 2.0}

var manager
var loot
var fx
var inv
var bot_name := "Bot"
var team := -1               # Phase 6 squads use this
var dead := false
var downed := false
var downed_left := 0.0
var health := 100.0
var kills := 0
var state: int = S.LOOT

var aggression := 0.5
var skill := 0.5
var caution := 0.5
var greed := 0.7
var reaction := 0.4
var sociability := 0.5
var squad = null
var squad_role := ""
var sep_t := 0.0
var _flank_side := 0.0
var _last_flank_t := -100.0
var _last_wait_t := -100.0
var _zone_ver := -1
var airborne := false
var _dbg_t := -10.0
var _drop_state := 0
var _drop_wait := 0.0
var _drop_t := 0.0
var _drop_dur := 36.0
var _drop_from := Vector3.ZERO
var _drop_to := Vector3.ZERO
var _chute: Node3D

var target = null
var last_seen_pos := Vector3.ZERO
var last_seen_t := -100.0
var noise_pos := Vector3.ZERO
var heard_t := -100.0

var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _acc := 0.0
var _last_phys := 0.016
var _lod := 0
var _state_t := 0.0
var _think_t := 0.0
var _perc_t := 0.0
var _path: Array = []
var _goal_pos := Vector3.ZERO
var _travel_goal := Vector3.ZERO
var _has_travel := false
var _ignored := {}
var _target_visible := false
var _react_t := 0.0
var _cooldown := 0.0
var _burst := 4
var _reload_left := 0.0
var _heal_left := 0.0
var _heal_id := ""
var _strafe_dir := 1.0
var _strafe_t := 0.0
var _cover_goal := Vector3.ZERO
var _has_cover := false
var _flank_goal := Vector3.ZERO
var _has_flank := false
var _detour_t := 0.0
var _detour_ang := 0.0
var _stuck_t := 0.0
var _stuck_pos := Vector3.ZERO
var _stuck_n := 0
var _vy := 0.0
var _moving := false
var _intent := false
var _nade_t := 2.0
var _abstract_t := 0.0
var _visual: Node3D
var _anim
var _ap
var _excl: Array = []
var _hitboxes: Array = []
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func setup(mgr, p_name: String, seed_val: int) -> void:
    manager = mgr
    loot = mgr.loot
    fx = mgr.fx
    bot_name = p_name
    _rng.seed = seed_val
    aggression = _rng.randf()
    skill = _rng.randf_range(0.25, 0.9)
    caution = _rng.randf()
    greed = _rng.randf_range(0.4, 1.0)
    reaction = 0.0
    sociability = _rng.randf()
    _think_t = _rng.randf() * 0.35
    _perc_t = _rng.randf() * 0.25
    inv = InventoryScript.new()

func _ready() -> void:
    collision_layer = 8
    collision_mask = 1
    var cs := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.3
    cap.height = 1.8
    cs.shape = cap
    cs.position.y = 0.9
    add_child(cs)
    _build_visual()
    _hitbox(Vector3(0.6, 1.5, 0.35), Vector3(0.0, 0.75, 0.0), 1.0, false)
    _hitbox(Vector3(0.34, 0.34, 0.34), Vector3(0.0, 1.65, 0.0), 2.0, true)
    _excl.append(get_rid())
    add_to_group("damageable")
    _stuck_pos = global_position

func _build_visual() -> void:
    _visual = Node3D.new()
    add_child(_visual)
    var holder: Node3D = null
    if AssetLib.count("characters") > 0:
        holder = AssetLib.make_character()
    if holder != null:
        _visual.add_child(holder)
        var ap = holder.get_meta("anim", null)
        if ap != null:
            _ap = ap
            _anim = AnimDriver.new()
            _anim.setup(ap)
    else:
        var mi := MeshInstance3D.new()
        var shirt := Color.from_hsv(_rng.randf(), 0.55, 0.8)
        mi.mesh = Humanoid.build(shirt, Color(0.2, 0.22, 0.3))
        var m := StandardMaterial3D.new()
        m.vertex_color_use_as_albedo = true
        m.roughness = 1.0
        mi.material_override = m
        _visual.add_child(mi)

func _hitbox(size: Vector3, pos: Vector3, mult: float, head: bool) -> void:
    var hb := StaticBody3D.new()
    hb.set_script(HitboxScript)
    hb.set("target", self)
    hb.set("mult", mult)
    hb.set("is_head", head)
    hb.collision_layer = 2
    hb.collision_mask = 0
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    cs.position = pos
    hb.add_child(cs)
    add_child(hb)
    _hitboxes.append(hb)
    _excl.append(hb.get_rid())

func give_loadout() -> void:
    var ids := ["arjun", "shakti", "bhima", "nakul", "vajra", "kavach", "garuda"]
    var id: String = ids[_rng.randi() % ids.size()]
    inv.add_item({"kind": "weapon", "id": id, "rarity": _rng.randi() % 3})
    var wd: Dictionary = WeaponDB.WEAPONS[id]
    inv.ammo[wd["ammo"]] = 60
    inv.heal["bandage"] = 2
    if _rng.randf() < 0.5:
        inv.grenades = 1

# ======================= main loop =======================
func _physics_process(delta: float) -> void:
    if downed:
        downed_left -= delta
        if downed_left <= 0.0:
            downed = false
            _die(null)
        return
    if dead:
        return
    if _drop_state > 0:
        _update_drop(delta)
        return
    _now += delta
    _last_phys = delta
    var pp: Vector3 = manager.player_pos()
    var d := global_position.distance_to(pp)
    var ls: float = manager.lod_scale
    var lod := 0 if d < 70.0 * ls else (1 if d < 150.0 * ls else 2)
    if lod != _lod:
        _on_lod_change(lod)
    var vis := d < 260.0 * ls
    if _visual.visible != vis:
        _visual.visible = vis
    if _ap != null:
        _ap.active = d < 80.0
    var interval := 0.0 if lod == 0 else (0.066 if lod == 1 else 0.25)
    _acc += delta
    if _acc < interval:
        return
    var dt := _acc
    _acc = 0.0
    _step(dt)

func _on_lod_change(new_lod: int) -> void:
    if _lod == 2 and new_lod < 2:
        _snap_to_ground()
    _lod = new_lod

func _snap_to_ground() -> void:
    var p := global_position
    var gy: float = manager.ground_y(p.x, p.z)
    var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, gy + 25.0, p.z), Vector3(p.x, gy - 5.0, p.z), 1)
    var r := get_world_3d().direct_space_state.intersect_ray(q)
    var y := gy
    if not r.is_empty():
        var hp: Vector3 = r["position"]
        if hp.y < gy + 2.5:
            y = hp.y
    global_position = Vector3(p.x, y + 0.05, p.z)
    _vy = 0.0

func _step(dt: float) -> void:
    _state_t += dt
    _cooldown = maxf(0.0, _cooldown - dt)
    _react_t -= dt
    _perc_t -= dt
    _think_t -= dt
    if _perc_t <= 0.0:
        _perc_t = 0.12 if _target_visible else 0.2
        _perceive()
    if _think_t <= 0.0:
        _think_t = 0.2
        _think()
    _act(dt)

# ======================= perception =======================
func _is_ally(c) -> bool:
    if team < 0:
        return false
    var ct = c.get("team")
    return ct != null and int(ct) == team

func _los(from: Vector3, to: Vector3) -> bool:
    var q := PhysicsRayQueryParameters3D.create(from, to, 1)
    return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _perceive() -> void:
    var eye := global_position + Vector3(0.0, 1.6, 0.0)
    var fwd := -global_transform.basis.z
    var vr := 80.0 + 60.0 * skill
    var seen = null
    var best := 1.0e12
    for c in manager.combatants:
        if c == self or bool(c.dead) or bool(c.get("airborne")) or _is_ally(c):
            continue
        var cp: Vector3 = c.global_position + Vector3(0.0, 1.0, 0.0)
        var to := cp - eye
        var d2 := to.length_squared()
        var range_m := vr * (0.5 if _lod == 2 else 1.0)
        if d2 > range_m * range_m:
            continue
        var dist := sqrt(d2)
        if dist > 12.0 and to.dot(fwd) / dist < 0.1:
            continue
        if _lod < 2 and not _los(eye, cp):
            continue
        if d2 < best:
            best = d2
            seen = c
    if seen != null:
        if not _target_visible or seen != target:
            _react_t = 0.0
        target = seen
        _target_visible = true
        last_seen_pos = seen.global_position
        last_seen_t = _now
        if squad != null:
            squad.share_enemy(seen, last_seen_pos, _clock())
        if state != S.ENGAGE and state != S.COVER and state != S.FLANK and state != S.RETREAT and state != S.DEAD and _has_ammo_gun():
            _set_state(S.ENGAGE)
    else:
        _target_visible = false
        if squad != null and _clock() - squad.enemy_t < 4.0 and squad.enemy != null and not bool(squad.enemy.dead) and not _enemy_recent():
            if global_position.distance_to(squad.enemy_pos) < 110.0:
                target = squad.enemy
                last_seen_pos = squad.enemy_pos
                last_seen_t = _now - 1.5
    # hearing
    var bus = manager.bus
    if bus != null:
        for ev in bus.events:
            if ev["src"] == self:
                continue
            var er: float = float(ev["radius"]) * (0.5 + 0.5 * skill)
            var ep: Vector3 = ev["pos"]
            var dd := global_position.distance_to(ep)
            if dd < er and _now - heard_t > 1.0:
                var err := dd * 0.12
                noise_pos = ep + Vector3(_rng.randf_range(-err, err), 0.0, _rng.randf_range(-err, err))
                heard_t = _now
                if squad != null and _rng.randf() < 0.5:
                    squad.share_noise(noise_pos, _clock())
    if squad != null and _clock() - squad.noise_t < 3.0 and _now - heard_t > 1.0:
        noise_pos = squad.noise_pos
        heard_t = _now

func in_combat() -> bool:
    return _enemy_recent()

func _clock() -> float:
    return Time.get_ticks_msec() / 1000.0

func _is_follower() -> bool:
    return squad != null and squad.leader != null and squad.leader != self and not bool(squad.leader.dead)

func _enemy_recent() -> bool:
    return target != null and not bool(target.dead) and _now - last_seen_t < 3.5

func _dist_to_target() -> float:
    if target == null:
        return 1000.0
    return global_position.distance_to(target.global_position)

# ======================= inventory helpers =======================
func _gun_count() -> int:
    var n := 0
    for i in 3:
        if inv.slots[i] != null:
            n += 1
    return n

func _has_ammo_gun() -> bool:
    for i in 3:
        var w = inv.slots[i]
        if w == null:
            continue
        var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
        if int(w["ammo"]) > 0 or int(inv.ammo[wd["ammo"]]) > 0:
            return true
    return false

func _worst_rarity() -> int:
    var r := 99
    for i in 3:
        var w = inv.slots[i]
        if w != null:
            r = mini(r, int(w["rarity"]))
    return r

func _uses_ammo(t: String) -> bool:
    if _gun_count() == 0:
        return true
    for i in 3:
        var w = inv.slots[i]
        if w != null and WeaponDB.WEAPONS[w["id"]]["ammo"] == t:
            return true
    return false

func _wants(it: Dictionary) -> bool:
    var k: String = it["kind"]
    match k:
        "weapon":
            if _gun_count() < 2:
                return true
            return int(it["rarity"]) > _worst_rarity()
        "ammo":
            var t: String = it["type"]
            return int(inv.ammo[t]) < 90 and _uses_ammo(t)
        "heal":
            return int(inv.heal[it["id"]]) < 3
        "armor":
            return int(it["level"]) > inv.armor_level
        "grenade":
            return inv.grenades < 3
        "backpack":
            return int(it["level"]) > inv.backpack
    return false

func _key(p: Vector3) -> String:
    return "%d,%d" % [int(p.x * 2.0), int(p.z * 2.0)]

func _choose_weapon(dist: float) -> void:
    var best: int = inv.cur
    var best_score := -1.0e9
    for i in 4:
        var w = inv.slots[i]
        if w == null:
            continue
        var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
        var type: String = wd["type"]
        var score := 0.0
        if type == "melee":
            score = -5.0 + (30.0 if (dist >= 0.0 and dist < 3.0) else 0.0)
        else:
            if int(w["ammo"]) <= 0 and int(inv.ammo[wd["ammo"]]) <= 0:
                continue
            var pref: float = PREF_RANGE[type]
            var d := dist if dist >= 0.0 else pref
            var dps: float = float(wd["dmg"]) * float(wd["pellets"]) * minf(float(wd["rpm"]), 700.0) / 60.0
            score = dps * 0.05 - absf(d - pref) * 0.15 + float(w["rarity"]) * 0.3
        if score > best_score:
            best_score = score
            best = i
    if best != inv.cur:
        inv.cur = best
        _reload_left = 0.0
        _cooldown = 0.4

# ======================= decisions =======================
func _set_state(s: int) -> void:
    if s == state:
        return
    state = s
    _state_t = 0.0
    _path.clear()
    _has_cover = false
    _has_flank = false

func _outside_zone() -> bool:
    var zc: Vector2 = manager.goal_center
    var zr: float = manager.goal_radius
    return Vector2(global_position.x, global_position.z).distance_to(zc) > maxf(zr - 15.0, zr * 0.5)

func _think() -> void:
    var dist := _dist_to_target()
    var recent := _enemy_recent()
    var heals: int = int(inv.heal["bandage"]) + int(inv.heal["medkit"])
    _choose_weapon(dist if recent else -1.0)
    if recent:
        var armed := _has_ammo_gun()
        if not armed and dist > 3.0:
            _set_state(S.RETREAT)
        elif health < 30.0 and caution > 0.3:
            _set_state(S.RETREAT)
        elif state == S.RETREAT:
            pass
        elif squad != null and squad_role.begins_with("flank") and dist > 20.0 and state != S.FLANK and _now - _last_flank_t > 12.0:
            _flank_side = 1.0 if squad_role == "flank_l" else -1.0
            _last_flank_t = _now
            _set_state(S.FLANK)
        elif state == S.LOOT or state == S.TRAVEL or state == S.INVESTIGATE or state == S.HEAL or state == S.REGROUP or state == S.WAIT:
            if caution > 0.7 and _rng.randf() < 0.5:
                _set_state(S.COVER)
            else:
                _set_state(S.ENGAGE)
        elif _state_t > 4.0:
            var roll := _rng.randf()
            if health < 65.0 and roll < caution * 0.7:
                _set_state(S.COVER)
            elif dist > 25.0 and roll < aggression * 0.5 + 0.1:
                _set_state(S.FLANK)
            else:
                _set_state(S.ENGAGE)
                _state_t = 0.0
        return
    if state == S.ENGAGE or state == S.COVER or state == S.FLANK:
        noise_pos = last_seen_pos
        heard_t = _now
        _set_state(S.INVESTIGATE)
        return
    if state == S.RETREAT:
        if health < 80.0 and heals > 0:
            _set_state(S.HEAL)
        else:
            _set_state(S.LOOT)
        return
    if squad != null:
        var lead = squad.leader
        if lead != null and lead != self and not bool(lead.dead):
            var ld := global_position.distance_to(lead.global_position)
            var thr := 18.0 if _clock() - squad.fight_t < 20.0 else 30.0
            if ld > thr and state != S.HEAL and state != S.REGROUP:
                _set_state(S.REGROUP)
                return
        elif lead == self:
            var far: float = squad.max_member_dist(self)
            if far > 55.0 and state != S.WAIT and _now - _last_wait_t > 20.0:
                _last_wait_t = _now
                _set_state(S.WAIT)
                return
            if state == S.WAIT and (far < 30.0 or _state_t > 10.0):
                _set_state(S.LOOT)
        if state == S.REGROUP or state == S.WAIT:
            return
    if health < 55.0 and heals > 0 and state != S.HEAL:
        _set_state(S.HEAL)
    elif state == S.INVESTIGATE or state == S.HEAL:
        return
    elif _now - heard_t < 6.0 and _rng.randf() < 0.3 + aggression * 0.5 and (_has_ammo_gun() or aggression > 0.7):
        _set_state(S.INVESTIGATE)
    elif _outside_zone():
        _set_state(S.TRAVEL)
    elif state != S.LOOT and state != S.TRAVEL:
        _set_state(S.LOOT)

# ======================= acting =======================
func _act(dt: float) -> void:
    # reload / heal progress
    if _reload_left > 0.0:
        _reload_left -= dt
        if _reload_left <= 0.0:
            _finish_reload()
    if _heal_left > 0.0:
        _heal_left -= dt
        if _heal_left <= 0.0:
            _finish_heal()
    elif _reload_left <= 0.0:
        var w: Dictionary = inv.current()
        var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
        if wd["type"] != "melee":
            var mag := int(w["ammo"])
            if mag == 0 or (not _target_visible and mag < int(inv.mag_size(w) * 0.4)):
                _try_reload()

    var v := Vector3.ZERO
    match state:
        S.LOOT:
            v = _do_loot()
        S.TRAVEL:
            v = _do_travel()
        S.INVESTIGATE:
            v = _do_investigate()
        S.ENGAGE:
            v = _do_engage(dt)
        S.COVER:
            v = _do_cover()
        S.FLANK:
            v = _do_flank()
        S.RETREAT:
            v = _do_retreat()
        S.HEAL:
            v = _do_heal()
        S.REGROUP:
            v = _do_regroup()
        S.WAIT:
            v = Vector3.ZERO
    _stuck_check(dt, v)

    # combat actions
    var shooting := false
    if target != null and _target_visible and not bool(target.dead):
        var tp: Vector3 = target.global_position
        var dist := global_position.distance_to(tp)
        var fighting := state == S.ENGAGE or state == S.FLANK or state == S.COVER or state == S.RETREAT
        if fighting and _react_t <= 0.0 and _heal_left <= 0.0:
            _face(tp - global_position, dt)
            shooting = true
            _fire(dist)
            _maybe_grenade(dt, dist)
    if not shooting and v.length() > 0.1:
        _face(v, dt)
    _apply_motion(v, dt)
    _animate(v)

func _face(dir: Vector3, dt: float) -> void:
    var flat := Vector3(dir.x, 0.0, dir.z)
    if flat.length() < 0.01:
        return
    var yaw := atan2(-flat.x, -flat.z)
    rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, dt * (5.0 + skill * 6.0)))

func _animate(v: Vector3) -> void:
    var s := v.length()
    if _anim == null:
        if _lod < 2 and not dead:
            var k := minf(s / 5.0, 1.0)
            _visual.position.y = absf(sin(_now * (6.0 + s))) * 0.07 * k
            _visual.rotation.z = sin(_now * (6.0 + s)) * 0.06 * k
        return
    if _lod > 0:
        return
    _anim.play("run" if s > 3.2 else ("walk" if s > 0.5 else "idle"))

func _apply_motion(v: Vector3, dt: float) -> void:
    _moving = v.length() > 0.3
    if _lod == 2:
        var np := global_position + Vector3(v.x, 0.0, v.z) * dt
        np.x = clampf(np.x, -680.0, 680.0)
        np.z = clampf(np.z, -680.0, 680.0)
        var gy: float = manager.ground_y(np.x, np.z)
        np.y = gy
        global_position = np
        return
    var sc := dt / maxf(_last_phys, 0.0001)
    if is_on_floor():
        _vy = -0.5
    else:
        _vy -= _gravity * dt
    velocity = Vector3(v.x * sc, _vy * sc, v.z * sc)
    move_and_slide()
    var p := global_position
    if absf(p.x) > 685.0 or absf(p.z) > 685.0:
        global_position = Vector3(clampf(p.x, -685.0, 685.0), p.y, clampf(p.z, -685.0, 685.0))

func _stuck_check(dt: float, v: Vector3) -> void:
    _detour_t = maxf(0.0, _detour_t - dt)
    _intent = _intent or v.length() > 0.3
    _stuck_t += dt
    if _stuck_t < 1.0:
        return
    _stuck_t = 0.0
    if _intent and global_position.distance_to(_stuck_pos) < 0.5 and _heal_left <= 0.0:
        _stuck_n += 1
        _detour_t = 1.3
        _detour_ang = (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.8, 1.7)
        if _stuck_n >= 3 and state == S.LOOT:
            _ignored[_key(_goal_pos)] = _now + 90.0
            _path.clear()
            _stuck_n = 0
    else:
        _stuck_n = 0
    _stuck_pos = global_position
    _intent = false

## Desired velocity toward `goal` with simple obstacle avoidance.
func _steer(goal: Vector3, speed: float) -> Vector3:
    var to := goal - global_position
    to.y = 0.0
    var dist := to.length()
    if dist < 0.4:
        return Vector3.ZERO
    var dir := to / dist
    if _detour_t > 0.0:
        dir = dir.rotated(Vector3.UP, _detour_ang)
    elif _lod == 0:
        var from := global_position + Vector3(0.0, 0.6, 0.0)
        var space := get_world_3d().direct_space_state
        if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 2.2, 1)).is_empty():
            var left := dir.rotated(Vector3.UP, 0.9)
            var right := dir.rotated(Vector3.UP, -0.9)
            var lfree := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + left * 2.2, 1)).is_empty()
            var rfree := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + right * 2.2, 1)).is_empty()
            if lfree and not rfree:
                dir = left
            elif rfree and not lfree:
                dir = right
            elif lfree and rfree:
                dir = left if _strafe_dir > 0.0 else right
            else:
                dir = dir.rotated(Vector3.UP, 1.5)
    return dir * speed

# ---------------- state behaviours ----------------
func _nearest_wanted(radius: float) -> int:
    var best := -1
    var bd := radius
    var pos := global_position
    var lead = squad.leader if _is_follower() else null
    for i in loot.items.size():
        var it: Dictionary = loot.items[i]
        var ip: Vector3 = it["pos"]
        var d := ip.distance_to(pos)
        if d >= bd:
            continue
        if lead != null and ip.distance_to(lead.global_position) > 45.0:
            continue
        var k := _key(ip)
        if _ignored.has(k) and float(_ignored[k]) > _now:
            continue
        if not _wants(it):
            continue
        bd = d
        best = i
    return best

func _pick_loot_goal() -> bool:
    var idx := _nearest_wanted(35.0 + 60.0 * greed)
    if idx >= 0:
        var it: Dictionary = loot.items[idx]
        var ip: Vector3 = it["pos"]
        _goal_pos = ip
        _path.clear()
        if it.has("door"):
            var door: Array = it["door"]
            if door.size() == 2:
                _path.append(door[0])
                _path.append(door[1])
        _path.append(ip)
        return true
    if _is_follower():
        return false
    var pts: Array = manager.loot_points
    if pts.is_empty():
        return false
    for k in 14:
        var p: Dictionary = pts[_rng.randi() % pts.size()]
        var pp: Vector3 = p["pos"]
        var d := pp.distance_to(global_position)
        if d < 15.0 or d > 320.0:
            continue
        if int(p["tier"]) < 2 and _rng.randf() < 0.5:
            continue
        _goal_pos = pp
        _path.clear()
        var door: Array = p["door"]
        if door.size() == 2:
            _path.append(door[0])
            _path.append(door[1])
        _path.append(pp)
        return true
    return false

func _do_loot() -> Vector3:
    if _path.is_empty():
        if not _pick_loot_goal():
            _set_state(S.REGROUP if _is_follower() else S.TRAVEL)
            return Vector3.ZERO
    var wp: Vector3 = _path[0]
    var flat := Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
    if flat.length() < (1.6 if _path.size() == 1 else 1.1):
        _path.pop_front()
        if _path.is_empty():
            _arrive_loot()
        return Vector3.ZERO
    return _steer(wp, RUN)

func _arrive_loot() -> void:
    for n in 5:
        var idx := _nearest_wanted(3.0)
        if idx < 0:
            break
        var it: Dictionary = loot.items[idx]
        var r: Dictionary = inv.add_item(it)
        if bool(r["ok"]):
            var left := int(r["left"])
            if left > 0:
                it["n"] = left
            else:
                loot.remove(idx)
            var drop: Dictionary = r["drop"]
            if not drop.is_empty():
                loot.drop(drop, global_position + Vector3(1.0, 0.3, 0.0))
        else:
            _ignored[_key(it["pos"])] = _now + 60.0
    _choose_weapon(-1.0)
    _path.clear()
    _think_t = 0.0

func _do_travel() -> Vector3:
    if _is_follower():
        _set_state(S.REGROUP)
        return Vector3.ZERO
    if _zone_ver != int(manager.zone_version):
        _zone_ver = int(manager.zone_version)
        _has_travel = false
    if not _has_travel:
        var zc: Vector2 = manager.goal_center
        var zr: float = manager.goal_radius
        var a := _rng.randf() * TAU
        var r := zr * 0.5 * sqrt(_rng.randf())
        _travel_goal = Vector3(zc.x + cos(a) * r, 0.0, zc.y + sin(a) * r)
        _has_travel = true
    if Vector2(global_position.x, global_position.z).distance_to(Vector2(_travel_goal.x, _travel_goal.z)) < 8.0:
        _has_travel = false
        _set_state(S.LOOT)
        return Vector3.ZERO
    return _steer(_travel_goal, RUN)

func _do_investigate() -> Vector3:
    if global_position.distance_to(noise_pos) < 7.0 or _state_t > 14.0:
        heard_t = -100.0
        _set_state(S.LOOT)
        return Vector3.ZERO
    return _steer(noise_pos, RUN)

func _cur_type() -> String:
    var w: Dictionary = inv.current()
    return String(WeaponDB.WEAPONS[w["id"]]["type"])

func _do_engage(dt: float) -> Vector3:
    if target == null:
        return Vector3.ZERO
    var tp: Vector3 = target.global_position
    if not _target_visible:
        return _steer(last_seen_pos, RUN)
    var to := tp - global_position
    to.y = 0.0
    var dist := to.length()
    var dir := to / maxf(dist, 0.01)
    var pref: float = PREF_RANGE[_cur_type()]
    _strafe_t -= dt
    if _strafe_t <= 0.0:
        _strafe_t = _rng.randf_range(0.8, 2.2)
        _strafe_dir = 1.0 if _rng.randf() < 0.5 else -1.0
    if dist > pref + 10.0:
        return _steer(tp, RUN)
    if dist < pref - 10.0 and pref > 5.0:
        return -dir * WALK
    var perp := Vector3(-dir.z, 0.0, dir.x)
    return perp * _strafe_dir * WALK * (0.6 + skill * 0.6)

func _pick_cover() -> void:
    _has_cover = false
    var enemy: Vector3 = last_seen_pos
    if target != null:
        enemy = target.global_position
    var best := 1.0e9
    for c in manager.cover_points:
        var cp: Vector3 = c
        var d := cp.distance_to(global_position)
        if d > 40.0:
            continue
        var score := d
        if cp.distance_to(enemy) >= global_position.distance_to(enemy):
            score += 30.0
        if score < best:
            best = score
            var away := cp - enemy
            away.y = 0.0
            _cover_goal = cp + away.normalized() * 1.8
            _has_cover = true

func _do_cover() -> Vector3:
    if not _has_cover:
        _pick_cover()
        if not _has_cover:
            _set_state(S.RETREAT)
            return Vector3.ZERO
    if global_position.distance_to(_cover_goal) > 1.6 and _state_t < 6.0:
        return _steer(_cover_goal, SPRINT)
    if _state_t > 3.0 + caution * 2.0:
        _set_state(S.ENGAGE)
    elif health < 60.0 and _heal_left <= 0.0 and not _target_visible:
        _start_heal()
    return Vector3.ZERO

func _do_flank() -> Vector3:
    if target == null:
        _set_state(S.ENGAGE)
        return Vector3.ZERO
    var tp: Vector3 = target.global_position
    if not _has_flank:
        var to := tp - global_position
        to.y = 0.0
        var dir := to.normalized()
        var side := _flank_side if absf(_flank_side) > 0.5 else (1.0 if _rng.randf() < 0.5 else -1.0)
        var perp := Vector3(-dir.z, 0.0, dir.x) * side
        var pref: float = PREF_RANGE[_cur_type()]
        _flank_goal = tp + (perp * 0.9 - dir * 0.35).normalized() * maxf(pref, 18.0)
        _has_flank = true
        _last_flank_t = _now
    if global_position.distance_to(_flank_goal) < 4.0 or _state_t > 7.0:
        _set_state(S.ENGAGE)
        return Vector3.ZERO
    return _steer(_flank_goal, RUN)

func _do_retreat() -> Vector3:
    var enemy: Vector3 = last_seen_pos
    if target != null:
        enemy = target.global_position
    if not _has_cover and _state_t < 0.2:
        _pick_cover()
    var goal := global_position
    if _has_cover and global_position.distance_to(_cover_goal) > 1.6:
        goal = _cover_goal
    else:
        var away := global_position - enemy
        away.y = 0.0
        goal = global_position + away.normalized() * 30.0
    return _steer(goal, SPRINT)

func _do_heal() -> Vector3:
    if _heal_left <= 0.0:
        if not _start_heal():
            _set_state(S.LOOT)
    return Vector3.ZERO

# ======================= weapons, healing =======================
func _try_reload() -> bool:
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    if wd["type"] == "melee" or _reload_left > 0.0:
        return false
    if int(w["ammo"]) >= inv.mag_size(w) or int(inv.ammo[wd["ammo"]]) <= 0:
        return false
    _reload_left = float(wd["reload"]) * 1.15
    return true

func _finish_reload() -> void:
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    var need: int = inv.mag_size(w) - int(w["ammo"])
    var take: int = mini(need, int(inv.ammo[wd["ammo"]]))
    w["ammo"] = int(w["ammo"]) + take
    inv.ammo[wd["ammo"]] = int(inv.ammo[wd["ammo"]]) - take

func _start_heal() -> bool:
    if health < 75.0 and int(inv.heal["bandage"]) > 0:
        _heal_id = "bandage"
        _heal_left = 3.0
    elif health < 100.0 and int(inv.heal["medkit"]) > 0:
        _heal_id = "medkit"
        _heal_left = 6.0
    else:
        return false
    _reload_left = 0.0
    return true

func _finish_heal() -> void:
    inv.heal[_heal_id] = int(inv.heal[_heal_id]) - 1
    if _heal_id == "bandage":
        health = minf(health + 15.0, 75.0)
    else:
        health = 100.0

func _spread_dir(dir: Vector3, deg: float) -> Vector3:
    var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
    var cb := Basis.looking_at(dir, up)
    var ang := _rng.randf() * TAU
    var rad := tan(deg_to_rad(deg)) * sqrt(_rng.randf())
    return (dir + cb.x * cos(ang) * rad + cb.y * sin(ang) * rad).normalized()

func _fire(dist: float) -> void:
    if _cooldown > 0.0 or _reload_left > 0.0 or target == null:
        return
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    var type: String = wd["type"]
    var rpm := float(wd["rpm"])
    if type == "melee":
        if dist < 2.6:
            _cooldown = 60.0 / rpm
            if bool(target.take_damage(float(wd["dmg"]) * BOT_DMG, self)):
                kills += 1
        return
    if int(w["ammo"]) <= 0:
        _cooldown = 0.3
        _try_reload()
        return
    if dist > float(wd["range"]) * 0.9:
        return
    var burst_n := 1
    if _lod == 2:
        burst_n = mini(int(clampf(0.25 / (60.0 / rpm), 1.0, 5.0)), int(w["ammo"]))
    w["ammo"] = int(w["ammo"]) - burst_n
    _cooldown = 60.0 / rpm + _rng.randf() * 0.05
    _burst -= 1
    if _burst <= 0 and bool(wd["auto"]):
        _burst = _rng.randi_range(3, 8)
        _cooldown += _rng.randf_range(0.15, 0.7) * (1.2 - aggression * 0.5)
    var eye := global_position + Vector3(0.0, 1.5, 0.0)
    var aim: Vector3 = target.global_position + Vector3(0.0, 1.15, 0.0)
    var dir0 := (aim - eye).normalized()
    var spread := float(wd["spread"]) * (1.4 - skill * 0.7) + dist * 0.02 * (1.0 - skill * 0.8)
    if _moving:
        spread *= 1.3
    var dmg := float(wd["dmg"]) * float(WeaponDB.RARITY_DMG[w["rarity"]]) * BOT_DMG * float(burst_n)
    var range_m := float(wd["range"])
    var muzzle := eye + dir0 * 0.7
    var space := get_world_3d().direct_space_state
    var ex: Array[RID] = []
    ex.assign(_excl)
    for i in int(wd["pellets"]):
        var dir := _spread_dir(dir0, spread)
        var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * range_m, 3)
        q.exclude = ex
        var hit := space.intersect_ray(q)
        var end := eye + dir * minf(range_m, 150.0)
        if not hit.is_empty():
            end = hit["position"]
            var col = hit.get("collider")
            if col != null and col.has_method("take_damage"):
                var fall := lerpf(1.0, 0.55, clampf(eye.distance_to(end) / range_m, 0.0, 1.0))
                if bool(col.take_damage(dmg * fall, self)):
                    kills += 1
            if _lod < 2:
                fx.impact(end, Color(0.9, 0.5, 0.3))
        if _lod < 2:
            fx.tracer(muzzle, end)
    if _lod < 2:
        fx.flash(muzzle)
        Sfx.play3d("gun_" + type, global_position + Vector3(0.0, 1.3, 0.0), 0.9, _rng.randf_range(0.95, 1.05))
    if _now - _dbg_t > 4.0:
        _dbg_t = _now
        print("BOTDBG %s fires %s at d=%d state=%d lod=%d" % [bot_name, type, int(dist), int(state), _lod])
    var bus = manager.bus
    if bus != null:
        bus.call("noise", global_position, float(NOISE.get(type, 80.0)), self)

func _maybe_grenade(dt: float, dist: float) -> void:
    _nade_t -= dt
    if _nade_t > 0.0:
        return
    _nade_t = 2.0
    if inv.grenades <= 0 or dist < 14.0 or dist > 38.0:
        return
    if _rng.randf() > 0.12 + aggression * 0.15:
        return
    inv.grenades -= 1
    var tp: Vector3 = target.global_position
    var flat := Vector3(tp.x - global_position.x, 0.0, tp.z - global_position.z)
    var g := Node3D.new()
    g.set_script(GrenadeScript)
    g.set("thrower", self)
    g.set("vel", flat / 1.22 + Vector3(0.0, 6.0, 0.0))
    get_parent().add_child(g)
    g.global_position = global_position + Vector3(0.0, 1.6, 0.0)

# ======================= damage / death =======================
func take_damage(amount: float, src = null) -> bool:
    if dead:
        return false
    if downed:
        downed_left = maxf(0.0, downed_left - 2.0)
        return false
    if src != null and src != self and _is_ally(src):
        return false
    var a := amount
    if inv.armor_dur > 0.0:
        var red: float = WeaponDB.ARMOR_REDUCTION[inv.armor_level]
        var absorbed := minf(a * red, float(inv.armor_dur))
        inv.armor_dur -= absorbed
        a -= absorbed
        if inv.armor_dur <= 0.0:
            inv.armor_level = 0
            inv.armor_max = 0.0
    health -= a
    _heal_left = 0.0
    if squad != null and src != null and src != self:
        squad.report_attack(self, src, _clock())
    if src != null and src != self:
        var sp: Vector3 = src.global_position
        var err := _rng.randf_range(6.0, 18.0) * (1.4 - skill)
        noise_pos = sp + Vector3(_rng.randf_range(-err, err), 0.0, _rng.randf_range(-err, err))
        heard_t = _now
        if not _target_visible and not _enemy_recent():
            target = src
            last_seen_pos = noise_pos
            last_seen_t = _now - 1.0
    if health <= 0.0:
        health = 0.0
        if squad != null and squad.members.size() > 1:
            downed = true
            downed_left = 22.0
            velocity = Vector3.ZERO
            _visual.rotation_degrees.x = -65.0
            _visual.position.y = 0.25
            if manager != null:
                manager.feed.emit("%s is down — revive your squad mate!" % bot_name)
            return false
        _die(src)
        return true
    return false


func revive_from_squad() -> void:
    if not downed or dead:
        return
    downed = false
    downed_left = 0.0
    health = 45.0
    state = S.REGROUP
    collision_layer = 8
    collision_mask = 1
    for hb in _hitboxes:
        hb.collision_layer = 2
    _visual.rotation_degrees.x = 0.0
    _visual.position.y = 0.0
    _visual.visible = true

func _die(killer) -> void:
    dead = true
    state = S.DEAD
    collision_layer = 0
    collision_mask = 0
    for hb in _hitboxes:
        hb.collision_layer = 0
    _drop_loot()
    if _anim != null:
        _ap.active = true
        _anim.play("death")
    else:
        _visual.rotation_degrees.x = -85.0
        _visual.position.y = 0.2
    manager.on_death(self, killer)
    get_tree().create_timer(20.0).timeout.connect(_hide_corpse)

func _hide_corpse() -> void:
    _visual.visible = false
    set_physics_process(false)

func _scatter() -> Vector3:
    return global_position + Vector3(_rng.randf_range(-1.0, 1.0), 0.3, _rng.randf_range(-1.0, 1.0))

func _drop_loot() -> void:
    for i in 3:
        var w = inv.slots[i]
        if w != null:
            loot.drop({"kind": "weapon", "id": w["id"], "rarity": w["rarity"]}, _scatter())
    for t in WeaponDB.AMMO_TYPES:
        var n := int(inv.ammo[t])
        if n >= 10:
            loot.drop({"kind": "ammo", "type": t, "n": mini(n, 40)}, _scatter())
    for id in ["bandage", "medkit"]:
        if int(inv.heal[id]) > 0:
            loot.drop({"kind": "heal", "id": id}, _scatter())
    if inv.armor_level > 0 and inv.armor_dur > 20.0:
        loot.drop({"kind": "armor", "level": inv.armor_level}, _scatter())
    if inv.grenades > 0:
        loot.drop({"kind": "grenade", "n": inv.grenades}, _scatter())

func _do_regroup() -> Vector3:
    if not _is_follower():
        _set_state(S.LOOT)
        return Vector3.ZERO
    var slot: Vector3 = squad.slot_for(self)
    var d := Vector2(slot.x - global_position.x, slot.z - global_position.z).length()
    if d < 3.5:
        if _nearest_wanted(25.0) >= 0:
            _set_state(S.LOOT)
        return Vector3.ZERO
    return _steer(slot, RUN if d > 12.0 else WALK)

func zone_damage(a: float) -> void:
    if dead:
        return
    health -= a
    _heal_left = 0.0
    if health <= 0.0:
        health = 0.01
        take_damage(1.0, null)

# ---------------- parachute drop (match start) ----------------
func setup_drop(from_pos: Vector3, to_pos: Vector3, delay: float, dur: float) -> void:
    airborne = true
    _drop_state = 1
    _drop_wait = delay
    _drop_dur = dur
    _drop_from = from_pos
    _drop_to = to_pos
    _visual.visible = false
    for hb in _hitboxes:
        hb.collision_layer = 0
    global_position = from_pos

func _update_drop(delta: float) -> void:
    if _drop_state == 1:
        _drop_wait -= delta
        if _drop_wait <= 0.0:
            _drop_state = 2
            _drop_t = 0.0
            _visual.visible = true
            var cols := [Color("ff9933"), Color(0.95, 0.95, 0.95), Color("138808")]
            _chute = DropScript.make_chute(cols[_rng.randi() % 3])
            add_child(_chute)
            _chute.position = Vector3(0.0, 2.8, 0.0)
            _chute.visible = false
        return
    _drop_t += delta
    var u := clampf(_drop_t / _drop_dur, 0.0, 1.0)
    var y := _drop_to.y + (_drop_from.y - _drop_to.y) * pow(1.0 - u, 2.0)
    global_position = Vector3(lerpf(_drop_from.x, _drop_to.x, u), y, lerpf(_drop_from.z, _drop_to.z, u))
    if _chute != null:
        _chute.visible = u > 0.4
    if u >= 1.0:
        _land_from_drop()

func _land_from_drop() -> void:
    _drop_state = 0
    airborne = false
    if _chute != null:
        _chute.queue_free()
        _chute = null
    for hb in _hitboxes:
        hb.collision_layer = 2
    _snap_to_ground()
    _lod = 0
    _acc = 0.0

## Practice mode: the bot starts the fight already aware of (and aggressive toward) this target.
func alert_to(c) -> void:
    aggression = 0.9
    target = c
    last_seen_pos = c.global_position
    last_seen_t = _now
    _react_t = 0.0

func give_pistol() -> void:
    inv.add_item({"kind": "weapon", "id": "kavach", "rarity": 0})
    inv.ammo["9mm"] = 24
    _choose_weapon(-1.0)
