extends Node3D
## Player combat component (child of the player): shooting, recoil, reload, weapon switching,
## healing, grenades, pickups, health/armor and damage intake.

signal toast(text: String)
signal died
signal hit_marker(head: bool, kill: bool)

const WeaponDB := preload("res://scripts/combat/weapon_db.gd")
const InventoryScript := preload("res://scripts/combat/inventory.gd")
const GrenadeScript := preload("res://scripts/combat/grenade.gd")

var player
var inv
var loot
var fx
var open_inventory_cb := Callable()

var health := 100.0
var dead := false
var prompt := ""
var reload_left := 0.0
var reload_total := 1.0
var heal_left := 0.0
var heal_total := 1.0
var heal_id := ""
var heat := 0.0
var last_damage_t := -10.0
var kills := 0
var revives_left := 1
var revive_used := false
var revive_t := 0.0
var invuln_t := 0.0
var damage_dealt := 0.0
var shots := 0
var hits := 0
var _shot_hit := false
var _gun_kick := 0.0

var _excl: Array = []
var _hb_body: StaticBody3D
var _hb_head: StaticBody3D
var _last_stance := -1
var _bus
var _cooldown := 0.0
var _gun: Node3D
var _model_for := ""
var _rng := RandomNumberGenerator.new()
var _prompt_t := 0.0

func setup(p: CharacterBody3D, loot_mgr, fx_pool) -> void:
    player = p
    loot = loot_mgr
    fx = fx_pool
    inv = InventoryScript.new()
    _rng.randomize()
    add_to_group("damageable")
    add_to_group("combatant")
    _make_hitboxes()
    TouchInput.action_pressed.connect(_on_action)
    _refresh_model()

func _refresh_model() -> void:
    var w: Dictionary = inv.current()
    if w["id"] == _model_for:
        return
    _model_for = w["id"]
    if _gun != null:
        _gun.queue_free()
    _gun = WeaponDB.build_model(w["id"])
    var mount: Node3D = player.get("_weapon_mount")
    if mount != null:
        mount.add_child(_gun)
        _gun.position = Vector3.ZERO
        _gun.rotation = Vector3.ZERO
    else:
        var vis: Node3D = player.get("_visual")
        _gun.position = Vector3(0.36, 1.15, -0.3)
        vis.add_child(_gun)

func _muzzle_pos() -> Vector3:
    var vis: Node3D = player.get("_visual")
    return vis.global_transform * Vector3(0.36, 1.2, -0.8)

func _physics_process(delta: float) -> void:
    if dead:
        return
    _cooldown = maxf(0.0, _cooldown - delta)
    _update_hitboxes()
    heat = move_toward(heat, 0.0, 5.0 * delta)
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    _refresh_model()
    player.set("aim_fov", WeaponDB.scope_fov(w))
    if _gun != null:
        _gun_kick = move_toward(_gun_kick, 0.0, 0.9 * delta)
        if _gun.get_parent() == player.get("_visual"):
            _gun.position.z = -0.3 + _gun_kick
        else:
            _gun.position.z = _gun_kick
        _gun.rotation.x = lerpf(_gun.rotation.x, -0.9 if reload_left > 0.0 else 0.0, 10.0 * delta)
        _gun.visible = heal_left <= 0.0
    if reload_left > 0.0:
        reload_left -= delta
        if reload_left <= 0.0:
            _finish_reload()
    if heal_left > 0.0:
        heal_left -= delta
        if heal_left <= 0.0:
            _finish_heal()
    if TouchInput.fire_held and bool(wd["auto"]):
        _shoot()
    _prompt_t -= delta
    if _prompt_t <= 0.0:
        _prompt_t = 0.2
        var idx: int = loot.nearest(player.global_position, 2.6)
        prompt = "" if idx < 0 else WeaponDB.item_name(loot.items[idx])

func _on_action(action: String) -> void:
    if dead or bool(player.get("dropping")):
        return
    match action:
        "fire":
            var wd: Dictionary = WeaponDB.WEAPONS[inv.current()["id"]]
            if not bool(wd["auto"]):
                _shoot()
        "reload":
            if not start_reload():
                toast.emit("Can't reload")
        "switch":
            equip(inv.next_slot())
        "heal":
            quick_heal()
        "interact":
            interact()
        "grenade":
            throw_grenade()
        "inventory":
            if open_inventory_cb.is_valid():
                open_inventory_cb.call()

# ---------------- shooting ----------------
func _cast(origin: Vector3, dir: Vector3, range_m: float) -> Dictionary:
    var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * range_m, 3)
    var ex: Array[RID] = []
    ex.assign(_excl)
    q.exclude = ex
    return get_world_3d().direct_space_state.intersect_ray(q)

func _spread_for(w: Dictionary, wd: Dictionary) -> float:
    var m := 1.0
    if TouchInput.aim_held:
        m *= 0.5
    elif wd["type"] == "sniper":
        m *= 4.0
    var st: int = player.stance
    if st == 1:
        m *= 0.8
    elif st == 2:
        m *= 0.6
    var vel: Vector3 = player.velocity
    if Vector2(vel.x, vel.z).length() > 1.0:
        m *= 1.4
    var att: Dictionary = w["att"]
    if att.has("muzzle"):
        m *= 0.9
    return float(wd["spread"]) * m + heat

func _apply_hit(col, dmg: float) -> void:
    if col != null and col.has_method("take_damage"):
        damage_dealt += dmg
        if not _shot_hit:
            hits += 1
            _shot_hit = true
        var killed = col.take_damage(dmg, self)
        hit_marker.emit(bool(col.get("is_head")), bool(killed))
        Sfx.play2d("kill" if bool(killed) else "hit")
        if bool(killed):
            kills += 1

func _shoot() -> void:
    if dead or reload_left > 0.0 or heal_left > 0.0 or _cooldown > 0.0 or bool(player.get("dropping")):
        return
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    if wd["type"] == "melee":
        _melee(w, wd)
        return
    if int(w["ammo"]) <= 0:
        _cooldown = 0.4
        if not start_reload():
            toast.emit("No ammo")
        return
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    w["ammo"] = int(w["ammo"]) - 1
    shots += 1
    _shot_hit = false
    _gun_kick = 0.12
    _cooldown = 60.0 / float(wd["rpm"])
    var origin := cam.global_position
    var forward := -cam.global_transform.basis.z
    var cb := Basis.looking_at(forward, Vector3.UP)
    var spread := _spread_for(w, wd)
    var dmg := float(wd["dmg"]) * float(WeaponDB.RARITY_DMG[w["rarity"]])
    var range_m := float(wd["range"])
    var muzzle := _muzzle_pos()
    _emit_noise(wd, w)
    fx.flash(muzzle)
    Sfx.play3d("gun_" + String(wd["type"]), player.global_position + Vector3(0.0, 1.3, 0.0), 1.0, _rng.randf_range(0.95, 1.05))
    for i in int(wd["pellets"]):
        var ang := _rng.randf() * TAU
        var rad := deg_to_rad(spread) * sqrt(_rng.randf())
        var dir := (forward + cb.x * cos(ang) * tan(rad) + cb.y * sin(ang) * tan(rad)).normalized()
        var hit := _cast(origin, dir, range_m)
        var end := origin + dir * minf(range_m, 200.0)
        if not hit.is_empty():
            end = hit["position"]
            var col = hit.get("collider")
            var fall := lerpf(1.0, 0.55, clampf(origin.distance_to(end) / range_m, 0.0, 1.0))
            _apply_hit(col, dmg * fall)
            var spark := Color(1.0, 0.3, 0.2) if (col != null and col.has_method("take_damage")) else Color(0.8, 0.8, 0.7)
            fx.impact(end, spark)
        fx.tracer(muzzle, end)
    var rc := float(wd["recoil"])
    var att: Dictionary = w["att"]
    if att.has("grip"):
        rc *= 0.75
    if att.has("muzzle"):
        rc *= 0.85
    if TouchInput.aim_held:
        rc *= 0.8
    player.kick(rc, _rng.randf_range(-rc * 0.35, rc * 0.35))
    heat = minf(heat + rc * 0.35, 6.0)
    if int(w["ammo"]) <= 0:
        start_reload()

func _melee(w: Dictionary, wd: Dictionary) -> void:
    _cooldown = 60.0 / float(wd["rpm"])
    Sfx.play3d("gun_melee", player.global_position + Vector3(0.0, 1.3, 0.0))
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    var origin: Vector3 = player.global_position + Vector3(0.0, 1.2, 0.0)
    var dir := -cam.global_transform.basis.z
    var hit := _cast(origin, dir, float(wd["range"]))
    if hit.is_empty():
        return
    var col = hit.get("collider")
    _apply_hit(col, float(wd["dmg"]))
    fx.impact(hit["position"], Color(0.9, 0.9, 1.0))

# ---------------- reload / switch / heal ----------------
func start_reload() -> bool:
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    if wd["type"] == "melee" or reload_left > 0.0:
        return false
    if int(w["ammo"]) >= inv.mag_size(w):
        return false
    if int(inv.ammo[wd["ammo"]]) <= 0:
        return false
    heal_left = 0.0
    reload_total = float(wd["reload"])
    reload_left = reload_total
    Sfx.play2d("reload")
    return true

func _finish_reload() -> void:
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    var need: int = inv.mag_size(w) - int(w["ammo"])
    var take: int = mini(need, int(inv.ammo[wd["ammo"]]))
    w["ammo"] = int(w["ammo"]) + take
    inv.ammo[wd["ammo"]] = int(inv.ammo[wd["ammo"]]) - take

func equip(i: int) -> void:
    if i < 0 or i > 3 or inv.slots[i] == null:
        return
    inv.cur = i
    reload_left = 0.0
    heal_left = 0.0
    _cooldown = 0.35
    toast.emit(WeaponDB.WEAPONS[inv.slots[i]["id"]]["name"])

func drop_slot(i: int) -> void:
    var d: Dictionary = inv.drop_slot(i)
    if d.is_empty():
        return
    reload_left = 0.0
    loot.drop(d, _drop_pos())

func _drop_pos() -> Vector3:
    var vis: Node3D = player.get("_visual")
    var f := vis.global_transform.basis * Vector3(0.0, 0.0, -1.2)
    return player.global_position + Vector3(f.x, 0.3, f.z)

func use_heal(id: String) -> void:
    if dead or heal_left > 0.0:
        return
    if int(inv.heal[id]) <= 0:
        toast.emit("No %s" % id)
        return
    if health >= (75.0 if id == "bandage" else 100.0):
        toast.emit("Health too high for %s" % id)
        return
    reload_left = 0.0
    heal_id = id
    heal_total = 3.0 if id == "bandage" else 6.0
    heal_left = heal_total
    Sfx.play2d("heal")

func quick_heal() -> void:
    if health < 75.0 and int(inv.heal["bandage"]) > 0:
        use_heal("bandage")
    elif health < 100.0 and int(inv.heal["medkit"]) > 0:
        use_heal("medkit")
    else:
        toast.emit("Nothing to heal with")

func _finish_heal() -> void:
    inv.heal[heal_id] = int(inv.heal[heal_id]) - 1
    if heal_id == "bandage":
        health = minf(health + 15.0, 75.0)
    else:
        health = 100.0

func attach_bag(idx: int) -> void:
    toast.emit(inv.attach_to_current(idx))

# ---------------- pickups / grenades ----------------
func interact() -> void:
    var idx: int = loot.nearest(player.global_position, 2.6)
    if idx < 0:
        toast.emit("Nothing nearby")
        return
    var it: Dictionary = loot.items[idx]
    var r: Dictionary = inv.add_item(it)
    toast.emit(r["msg"])
    if not r["ok"]:
        return
    Sfx.play2d("pickup")
    var left := int(r["left"])
    if left > 0:
        it["n"] = left
    else:
        loot.remove(idx)
    var drop: Dictionary = r["drop"]
    if not drop.is_empty():
        loot.drop(drop, _drop_pos())

func throw_grenade() -> void:
    if int(inv.grenades) <= 0:
        toast.emit("No grenades")
        return
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    inv.grenades -= 1
    var fwd := -cam.global_transform.basis.z
    var g := Node3D.new()
    g.set_script(GrenadeScript)
    g.set("thrower", self)
    g.set("vel", fwd * 14.0 + Vector3(0.0, 4.5, 0.0))
    player.get_parent().add_child(g)
    g.global_position = player.global_position + Vector3(0.0, 1.5, 0.0) + fwd * 0.6

# ---------------- damage intake ----------------
func take_damage(amount: float, src = null) -> bool:
    if dead or invuln_t > 0.0:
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
    heal_left = 0.0
    last_damage_t = Time.get_ticks_msec() / 1000.0
    Sfx.play2d("hurt")
    if health <= 0.0:
        if revives_left > 0:
            revives_left -= 1
            revive_used = true
            _go_down()
            return false
        health = 0.0
        dead = true
        player.set("frozen", true)
        player.set("dead_anim", true)
        died.emit()
        _set_hitboxes(false)
        var mm = get_tree().get_first_node_in_group("match")
        if mm != null:
            mm.call("on_death", self, src)
        _tilt(true)
        toast.emit("ELIMINATED")
        return true
    return false

# ---------------- hitboxes (so bots can shoot the player) and noise ----------------
const HitboxScript := preload("res://scripts/combat/hitbox.gd")
const NOISE := {"ar": 120.0, "smg": 90.0, "shotgun": 110.0, "sniper": 170.0, "pistol": 70.0, "melee": 0.0}

func _make_hitboxes() -> void:
    _excl = [player.get_rid()]
    _hb_body = _hitbox(Vector3(0.6, 1.5, 0.5), Vector3(0.0, 0.75, 0.0), 1.0, false)
    _hb_head = _hitbox(Vector3(0.34, 0.34, 0.34), Vector3(0.0, 1.65, 0.0), 2.0, true)

func _hitbox(size: Vector3, pos: Vector3, mult: float, head: bool) -> StaticBody3D:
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
    player.add_child(hb)
    _excl.append(hb.get_rid())
    return hb

func _update_hitboxes() -> void:
    var st: int = player.stance
    if st == _last_stance:
        return
    _last_stance = st
    var h: float = [1.8, 1.2, 0.6][st]
    var bc: CollisionShape3D = _hb_body.get_child(0)
    (bc.shape as BoxShape3D).size = Vector3(0.6, h * 0.83, 0.5)
    bc.position.y = h * 0.42
    var hc: CollisionShape3D = _hb_head.get_child(0)
    hc.position.y = h - 0.17

func _set_hitboxes(on: bool) -> void:
    _hb_body.collision_layer = 2 if on else 0
    _hb_head.collision_layer = 2 if on else 0

func _emit_noise(wd: Dictionary, w: Dictionary) -> void:
    if _bus == null:
        _bus = get_tree().get_first_node_in_group("bus")
    if _bus == null:
        return
    var r: float = NOISE.get(wd["type"], 80.0)
    var att: Dictionary = w["att"]
    if att.has("muzzle"):
        r *= 0.6
    _bus.call("noise", player.global_position, r, self)

# ---------------- revive (exactly one per match), zone damage ----------------
const REVIVE_TIME := 4.0
const REVIVE_HEALTH := 50.0

func _process(delta: float) -> void:
    if invuln_t > 0.0:
        invuln_t -= delta
    if revive_t > 0.0:
        revive_t -= delta
        if revive_t <= 0.0:
            _revive()

func _go_down() -> void:
    health = 0.0
    dead = true
    revive_t = REVIVE_TIME
    reload_left = 0.0
    heal_left = 0.0
    player.set("frozen", true)
    _set_hitboxes(false)
    _tilt(true)
    toast.emit("DOWN! Reviving in %d s - this is your only revive" % int(REVIVE_TIME))

func _revive() -> void:
    dead = false
    health = REVIVE_HEALTH
    invuln_t = 5.0
    player.set("frozen", false)
    _set_hitboxes(true)
    _tilt(false)
    toast.emit("REVIVED with %d HP - no more revives" % int(health))

func _tilt(on: bool) -> void:
    if player.get("_anim") != null:
        return
    var vis: Node3D = player.get("_visual")
    vis.rotation_degrees.x = -80.0 if on else 0.0

func zone_damage(a: float) -> void:
    if dead or invuln_t > 0.0:
        return
    health -= a
    last_damage_t = Time.get_ticks_msec() / 1000.0
    heal_left = 0.0
    if health <= 0.0:
        health = 0.01
        take_damage(1.0, null)
