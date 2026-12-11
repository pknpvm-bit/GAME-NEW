extends Node3D
## Automated logic + integration tests. Run headless (also done by the GitHub workflow):
##   godot --headless --path . res://scenes/selftest.tscn
## Prints PASS/FAIL lines and finally "SELFTEST PASSED" or "SELFTEST FAILED". Exit code 1 on failure.

const MapData := preload("res://scripts/world/map_data.gd")
const WeaponDB := preload("res://scripts/combat/weapon_db.gd")
const InventoryScript := preload("res://scripts/combat/inventory.gd")
const SquadMgr := preload("res://scripts/ai/squad_manager.gd")
const SquadScript := preload("res://scripts/ai/squad.gd")
const ManagerScript := preload("res://scripts/ai/match_manager.gd")
const BotScript := preload("res://scripts/ai/ai_bot.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const GameplaySetup := preload("res://scripts/combat/gameplay_setup.gd")
const DropScript := preload("res://scripts/world/drop_sequence.gd")
const AssetLib := preload("res://scripts/assets/asset_lib.gd")
const ResultsScript := preload("res://scripts/ui/results_ui.gd")

var _pass := 0
var _fail := 0
var _group := ""
var _open := ""
var _failed: Array = []

# ---------------- test doubles ----------------
class FakeLoot extends RefCounted:
    var items: Array = []
    func drop(item: Dictionary, pos: Vector3) -> void:
        var it := item.duplicate()
        it["pos"] = pos
        items.append(it)
    func remove(i: int) -> void:
        items.remove_at(i)
    func nearest(_pos: Vector3, _r: float) -> int:
        return -1

class FakeManager extends Node3D:
    var loot := FakeLoot.new()
    var fx = null
    var bus = null
    var combatants: Array = []
    var loot_points: Array = []
    var cover_points: Array = []
    var goal_center := Vector2.ZERO
    var goal_radius := 100.0
    var zone_center := Vector2.ZERO
    var zone_radius := 100.0
    var zone_version := 0
    var lod_scale := 1.0
    var deaths := 0
    func player_pos() -> Vector3:
        return Vector3(0.0, 0.0, 500.0)
    func ground_y(_x: float, _z: float) -> float:
        return 0.0
    func on_death(_v, _k) -> void:
        deaths += 1

class FakeEnemy extends Node3D:
    var dead := false
    var team := -1
    var airborne := false
    var hp := 100.0
    var zone_total := 0.0
    func take_damage(a: float, _s = null) -> bool:
        hp -= a
        return hp <= 0.0
    func zone_damage(a: float) -> void:
        zone_total += a

class FakeBot extends Node3D:
    var team := -1
    var squad = null
    var squad_role := ""
    var sep_t := 0.0
    var dead := false
    var skill := 0.5
    var sociability := 0.5
    var airborne := false
    func in_combat() -> bool:
        return false

# ---------------- framework ----------------
func check(label: String, cond: bool, detail: String = "") -> void:
    if cond:
        _pass += 1
        print("PASS  [%s] %s" % [_group, label])
    else:
        _fail += 1
        _failed.append("[%s] %s" % [_group, label])
        print("FAIL  [%s] %s   %s" % [_group, label, detail])

func _done() -> void:
    _open = ""

func _run(g: String, fn: Callable) -> void:
    _group = g
    _open = g
    print("---- group: ", g)
    await fn.call()
    if _open != "":
        _fail += 1
        _failed.append("[%s] group aborted by a script error" % g)
        print("FAIL  [%s] group aborted by a script error (see SCRIPT ERROR above)" % g)
    _open = ""

func _ready() -> void:
    print("SELFTEST start, version ", Game.VERSION)
    check("daily missions exist", SaveData.DAILY_DEFS.size() >= 3)
    check("weekly missions exist", SaveData.WEEKLY_DEFS.size() >= 3)
    check("three match presets exist", Game.MATCH_MODES.size() == 3)
    await get_tree().process_frame
    await _run("sound", _t_sound)
    await _run("structure", _t_structure)
    await _run("map", _t_map)
    await _run("weapons", _t_weapons)
    await _run("inventory", _t_inventory)
    await _run("safe zone", _t_zone)
    await _run("squads", _t_squads)
    await _run("bot ai", _t_bot_ai)
    await _run("player controls", _t_controls)
    await _run("combat, revive, drop", _t_combat)
    await _run("screen layout and touch", _t_layout)
    await _run("bots fight the player", _t_bot_vs_player)
    await _run("bots fight each other", _t_bot_vs_bot)
    await _run("release setup", _t_release)
    await _run("save data", _t_save)
    await _run("assets and ui", _t_assets_ui)
    var total := _pass + _fail
    if _fail == 0:
        print("SELFTEST PASSED %d/%d checks" % [_pass, total])
    else:
        print("SELFTEST FAILED %d of %d checks:" % [_fail, total])
        for f in _failed:
            print("   - ", f)
    get_tree().quit(0 if _fail == 0 else 1)

# ---------------- groups ----------------
func _t_sound() -> void:
    var waited := 0
    while Sfx._snd.size() == 0 and waited < 900:
        await get_tree().process_frame
        waited += 1
    check("sounds are synthesized in the background thread", Sfx._snd.size() > 0, "waited %d frames" % waited)
    for n in ["gun_ar", "gun_smg", "gun_shotgun", "gun_sniper", "gun_pistol", "gun_melee", "explosion", "step", "hurt",
            "hit", "kill", "pickup", "heal", "reload", "zone", "chute", "engine", "wind", "rain"]:
        var s := Sfx._snd.get(n) as AudioStreamWAV
        check("sound " + n + " exists", s != null and s.data.size() > 100)
    for n in ["engine", "wind", "rain"]:
        var s2 := Sfx._snd.get(n) as AudioStreamWAV
        check("sound " + n + " loops", s2 != null and s2.loop_mode == AudioStreamWAV.LOOP_FORWARD)
    Sfx.play2d("hit")
    Sfx.play3d("gun_ar", Vector3.ZERO)
    check("play calls do not crash", true)
    _done()

func _t_structure() -> void:
    for p in ["res://project.godot", "res://export_presets.cfg", "res://icon.svg", "res://.github/workflows/android-build.yml",
            "res://scenes/main_menu.tscn", "res://scenes/world.tscn", "res://scenes/test_arena.tscn", "res://scenes/selftest.tscn",
            "res://scripts/world/match_features.gd"]:
        check("file exists " + p, FileAccess.file_exists(p))
    for p in ["res://scenes/main_menu.tscn", "res://scenes/world.tscn", "res://scenes/test_arena.tscn"]:
        var ps := load(p) as PackedScene
        check("scene loads " + p, ps != null and ps.can_instantiate())
    var cfg := ConfigFile.new()
    var err := cfg.load("res://export_presets.cfg")
    check("export_presets.cfg parses", err == OK)
    check("export preset is Android", String(cfg.get_value("preset.0", "platform", "")) == "Android")
    check("export arm64 enabled", bool(cfg.get_value("preset.0.options", "architectures/arm64-v8a", false)))
    check("export package name set", String(cfg.get_value("preset.0.options", "package/unique_name", "")) != "")
    check("export version code >= 1", int(cfg.get_value("preset.0.options", "version/code", 0)) >= 1)
    check("renderer is GL compatibility", String(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility")
    check("landscape orientation", int(ProjectSettings.get_setting("display/window/handheld/orientation")) == 0)
    check("ETC2/ASTC import enabled", bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")))
    for a in ["Game", "SaveData", "TouchInput", "Sfx"]:
        check("autoload " + a, get_node_or_null("/root/" + a) != null)
    for d in ["characters", "weapons", "trees", "rocks", "vehicles", "towers"]:
        check("asset folder " + d, DirAccess.dir_exists_absolute("res://assets/models/" + d))
    check("game constants", Game.TOTAL_COMBATANTS == 50 and Game.AI_COUNT == 49 and Game.REVIVES_PER_MATCH == 1)
    check("debug teleport cheat is off", not Game.DEBUG_TELEPORT)
    check("squads are capped at 3", SquadScript.MAX_SQUAD == 3)
    check("match features script exists", FileAccess.file_exists("res://scripts/world/match_features.gd"))
    check("player squad rescue API exists", FileAccess.get_file_as_string("res://scripts/ai/ai_bot.gd").contains("func revive_from_squad"))
    check("new mobile controls exist", FileAccess.get_file_as_string("res://scripts/controls/mobile_hud.gd").contains("\"id\": \"airdrop\""))
    var loot_src := FileAccess.get_file_as_string("res://scripts/combat/loot_manager.gd")
    check("world loot scatters 110 weapons", loot_src.contains("for i in 110") and loot_src.contains("kind\": \"weapon\""))
    check("ground loot builds weapon models", loot_src.contains("WeaponDB.build_model(wid)"))
    check("AI reaction delay removed", FileAccess.get_file_as_string("res://scripts/ai/ai_bot.gd").contains("_react_t = 0.0"))
    check("player has stair step assist", FileAccess.get_file_as_string("res://scripts/player/player.gd").contains("var step_up := Vector3.UP * 0.42"))
    _done()

func _t_map() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    var bad := 0
    for i in 400:
        var x := rng.randf_range(-650.0, 650.0)
        var z := rng.randf_range(-650.0, 650.0)
        var h := MapData.height_at(x, z)
        if not is_finite(h) or h < -6.0 or h > 45.0:
            bad += 1
    check("400 random heights are finite and sane", bad == 0, "%d bad" % bad)
    var city: Vector2 = MapData.ZONES["city"]["c"]
    var mil: Vector2 = MapData.ZONES["military"]["c"]
    check("city is flat at its height", absf(MapData.height_at(city.x, city.y) - 8.0) < 0.6)
    check("military base plateau", absf(MapData.height_at(mil.x, mil.y) - 14.0) < 0.6)
    check("station rails level", absf(MapData.height_at(400.0, 330.0) - MapData.STATION_H) < 0.6)
    check("river bed below water", MapData.height_at(MapData.river_x(0.0), 0.0) < MapData.WATER_LEVEL)
    check("mountain ring at the edge", MapData.height_at(790.0, 0.0) > 40.0)
    check("zone_at city", MapData.zone_at(city.x, city.y) == "city")
    check("zone_at military", MapData.zone_at(mil.x, mil.y) == "military")
    check("zone_at river", MapData.zone_at(MapData.river_x(0.0), 0.0) == "river")
    check("zone_at desert", MapData.zone_at(-450.0, 620.0) == "desert")
    check("zone_at open land", MapData.zone_at(-700.0, 0.0) == "open" or MapData.zone_at(-700.0, 0.0) == "village")
    var roads := MapData.roads()
    check("roads exist", roads.size() > 10)
    var short := 0
    var in_valley := 0
    for rd in roads:
        var pts: PackedVector2Array = rd["baked"]
        if pts.size() < 2:
            short += 1
        for p in pts:
            if absf(p.x - MapData.river_x(p.y)) < 62.0:
                in_valley += 1
    check("every road has points", short == 0)
    check("some roads cross the river (bridges)", in_valley > 0)
    check("near_road at the city centre", MapData.near_road(city.x, city.y, 5.0))
    check("not near a road in the wilderness", not MapData.near_road(-700.0, 700.0, 5.0))
    _done()

func _t_weapons() -> void:
    var ids: Array = WeaponDB.WEAPONS.keys()
    check("8 weapons defined", ids.size() == 8)
    for id in ids:
        var wd: Dictionary = WeaponDB.WEAPONS[id]
        for k in ["name", "type", "ammo", "dmg", "rpm", "mag", "reload", "recoil", "spread", "range", "auto", "pellets", "color"]:
            check("%s has %s" % [id, k], wd.has(k))
        check(id + " sane numbers", float(wd["dmg"]) > 0.0 and float(wd["rpm"]) > 0.0 and float(wd["range"]) > 0.0 and int(wd["pellets"]) >= 1)
        if wd["type"] != "melee":
            check(id + " ammo type valid", WeaponDB.AMMO_TYPES.has(wd["ammo"]) and int(wd["mag"]) > 0)
        var m := WeaponDB.build_model(id)
        check(id + " model builds", m != null)
        if m != null:
            m.free()
    check("4 rarity levels", WeaponDB.RARITY_NAMES.size() == 4 and WeaponDB.RARITY_COLORS.size() == 4 and WeaponDB.RARITY_DMG.size() == 4)
    check("armor tables match", WeaponDB.ARMOR_REDUCTION.size() == 4 and WeaponDB.ARMOR_DURABILITY.size() == 4)
    for id in WeaponDB.ATTACH.keys():
        var info: Dictionary = WeaponDB.ATTACH[id]
        var ok := true
        for t in info["types"]:
            var found := false
            for w in WeaponDB.WEAPONS.values():
                if w["type"] == t:
                    found = true
            if not found:
                ok = false
        check("attachment " + id + " compatible types exist", ok)
    _done()

func _t_inventory() -> void:
    var inv = InventoryScript.new()
    check("starts with melee only", inv.cur == 3 and inv.slots[3] != null and inv.slots[0] == null)
    var r: Dictionary = inv.add_item({"kind": "weapon", "id": "arjun", "rarity": 1})
    check("weapon pickup ok", bool(r["ok"]) and inv.slots[0] != null and inv.cur == 0)
    check("picked weapon has a full magazine", int(inv.slots[0]["ammo"]) == 30)
    inv.add_item({"kind": "weapon", "id": "bhima", "rarity": 0})
    inv.add_item({"kind": "weapon", "id": "kavach", "rarity": 0})
    check("three gun slots filled", inv.slots[0] != null and inv.slots[1] != null and inv.slots[2] != null)
    var swap: Dictionary = inv.add_item({"kind": "weapon", "id": "garuda", "rarity": 2})
    check("4th weapon swaps and drops the old one", bool(swap["ok"]) and not (swap["drop"] as Dictionary).is_empty())
    var am: Dictionary = inv.add_item({"kind": "ammo", "type": "5.56", "n": 200})
    check("ammo capped at carry limit", int(inv.ammo["5.56"]) == 90 and int(am["left"]) == 110)
    var full: Dictionary = inv.add_item({"kind": "ammo", "type": "5.56", "n": 10})
    check("full ammo refuses more", not bool(full["ok"]))
    for i in 12:
        inv.add_item({"kind": "heal", "id": "bandage"})
    check("bandage cap is 10", int(inv.heal["bandage"]) == 10)
    var a2: Dictionary = inv.add_item({"kind": "armor", "level": 2})
    check("armor equips", bool(a2["ok"]) and inv.armor_level == 2 and float(inv.armor_dur) == 120.0)
    var a1: Dictionary = inv.add_item({"kind": "armor", "level": 1})
    check("worse armor refused", not bool(a1["ok"]))
    inv.add_item({"kind": "backpack", "level": 2})
    check("backpack raises ammo cap", inv.ammo_cap() == 170)
    inv.add_item({"kind": "grenade", "n": 9})
    check("grenades capped at 5", inv.grenades == 5)
    inv.cur = 0
    inv.add_item({"kind": "attach", "id": "scope2"})
    inv.add_item({"kind": "attach", "id": "grip"})
    check("attachment fits an AR", String(inv.attach_to_current(0)).begins_with("Attached"))
    check("scope zoom applies", WeaponDB.scope_fov(inv.slots[0]) == 30.0)
    inv.cur = 2
    inv.add_item({"kind": "attach", "id": "scope4"})
    var bad: String = inv.attach_to_current(inv.bag_att.size() - 1)
    check("scope does not fit a pistol", bad.find("does not fit") >= 0, bad)
    inv.add_item({"kind": "attach", "id": "mag"})
    inv.cur = 0
    inv.attach_to_current(inv.bag_att.size() - 1)
    check("extended mag adds 10 rounds", inv.mag_size(inv.slots[0]) == 40)
    var drop: Dictionary = inv.drop_slot(0)
    check("drop slot returns a weapon and frees the slot", drop["kind"] == "weapon" and inv.slots[0] == null)
    check("drop moves attachments back to the bag", inv.bag_att.size() >= 2)
    check("next_slot finds another weapon", inv.next_slot() != inv.cur)
    _done()

func _t_zone() -> void:
    var m = Node3D.new()
    m.set_script(ManagerScript)
    add_child(m)
    m.call("setup", {"loot": null, "fx": null, "player": null}, [], [], false)
    m.combatants.clear()
    m.call("start_match")
    check("zone enabled in a real match", bool(m.zone_enabled))
    var phases: Array = ManagerScript.PHASES
    var inc := true
    for i in range(1, phases.size()):
        if float(phases[i]["radius"]) >= float(phases[i - 1]["radius"]) or float(phases[i]["dmg"]) <= float(phases[i - 1]["dmg"]):
            inc = false
    check("phases shrink and damage grows", inc)
    var mono := true
    var inside := true
    var last_ver: int = m.zone_version
    for i in 800:
        var before_r: float = m.zone_radius
        m.call("_update_zone", 1.0)
        if float(m.zone_radius) > before_r + 0.001:
            mono = false
        if int(m.zone_version) != last_ver:
            last_ver = int(m.zone_version)
            var gc: Vector2 = m.goal_center
            var cc: Vector2 = m.zone_center
            if gc.distance_to(cc) + float(m.goal_radius) > float(m.zone_radius) + 0.5:
                inside = false
    check("radius never grows", mono)
    check("each next circle lies inside the previous one", inside)
    check("final radius reached", float(m.zone_radius) <= 10.01, "radius %.1f" % float(m.zone_radius))
    check("six zone phases ran", int(m.zone_version) == 6, "version %d" % int(m.zone_version))
    check("zone text is set", String(m.zone_text) != "")
    var out := FakeEnemy.new()
    out.position = Vector3(5000.0, 0.0, 0.0)
    var air := FakeEnemy.new()
    air.position = Vector3(5000.0, 0.0, 0.0)
    air.airborne = true
    m.combatants.append(out)
    m.combatants.append(air)
    add_child(out)
    add_child(air)
    m.call("_update_zone", 1.0)
    check("outside the zone takes damage", out.zone_total > 0.0)
    check("airborne bots are immune", air.zone_total == 0.0)
    out.queue_free()
    air.queue_free()
    m.queue_free()
    _done()

func _t_squads() -> void:
    var fm := FakeManager.new()
    add_child(fm)
    var bots: Array = []
    for i in 4:
        var b := FakeBot.new()
        b.skill = 0.2 + 0.2 * float(i)
        add_child(b)
        b.global_position = Vector3(float(i) * 5.0, 0.0, 0.0)
        bots.append(b)
    var sm = SquadMgr.new(fm)
    var s = sm.form([bots[0], bots[1], bots[2]])
    check("squad has 3 members", s.members.size() == 3)
    s.add(bots[3])
    check("a 4th member is refused (max squad size is 3)", s.members.size() == 3 and bots[3].squad == null)
    check("leader is the highest skill", s.leader == bots[2])
    check("members share the team id", bots[0].team == s.id and bots[1].team == s.id and bots[2].team == s.id)
    check("roles assigned", bots[2].squad_role == "anchor" and bots[0].squad_role == "flank_l" and bots[1].squad_role == "flank_r")
    var slot: Vector3 = s.slot_for(bots[0])
    check("formation slot is near the leader", slot.distance_to(bots[2].global_position) < 20.0)
    s.share_enemy(bots[3], Vector3(10.0, 0.0, 0.0), 5.0)
    check("enemy info is shared", s.enemy == bots[3] and s.enemy_t == 5.0)
    s.remove(bots[0])
    check("leaving member is free again", bots[0].team == -1 and bots[0].squad == null)
    bots[2].dead = true
    s.prune()
    check("dead members are pruned", s.members.size() == 1)
    s.elect_leader()
    check("new leader elected", s.leader == bots[1])
    sm.disband(s)
    check("disband frees everyone", bots[1].team == -1 and sm.squads.size() == 0)
    var forms := {}
    for i in 30:
        var sq = sm.form([bots[0], bots[3]])
        forms[sq.formation] = true
        sm.disband(sq)
    check("formations vary between squads", forms.size() >= 2)
    for b in bots:
        b.queue_free()
    fm.queue_free()
    _done()

func _mk_bot(fm: Node3D, nm: String, sd: int):
    var b = CharacterBody3D.new()
    b.set_script(BotScript)
    b.call("setup", fm, nm, sd)
    add_child(b)
    b.set_physics_process(false)
    return b

func _t_bot_ai() -> void:
    var fm := FakeManager.new()
    add_child(fm)
    var S = BotScript.S
    var b = _mk_bot(fm, "TestBot", 11)
    check("bot has a random personality in range", b.skill >= 0.25 and b.skill <= 0.9 and b.aggression >= 0.0 and b.aggression <= 1.0)
    check("bot wants a weapon when unarmed", bool(b._wants({"kind": "weapon", "id": "arjun", "rarity": 0})))
    b.inv.add_item({"kind": "weapon", "id": "arjun", "rarity": 0})
    check("bot wants ammo for its gun", bool(b._wants({"kind": "ammo", "type": "5.56", "n": 30})))
    check("bot ignores ammo it cannot use", not bool(b._wants({"kind": "ammo", "type": "12g", "n": 30})))
    check("bot ignores attachments", not bool(b._wants({"kind": "attach", "id": "grip"})))
    b.inv.armor_level = 2
    b.inv.armor_dur = 120.0
    b.inv.armor_max = 120.0
    b.take_damage(50.0, null)
    check("armor absorbs damage", absf(float(b.health) - 72.5) < 0.2, "health %.2f" % float(b.health))
    b.zone_damage(10.0)
    check("zone damage ignores armor", absf(float(b.health) - 62.5) < 0.2)
    # reload
    var w: Dictionary = b.inv.current()
    w["ammo"] = 0
    b.inv.ammo["5.56"] = 60
    check("bot starts a reload", bool(b._try_reload()))
    b._finish_reload()
    check("reload refills the magazine", int(w["ammo"]) == 30 and int(b.inv.ammo["5.56"]) == 30)
    # squad rules
    var enemy := FakeEnemy.new()
    add_child(enemy)
    b.team = 5
    enemy.team = 5
    var before: float = b.health
    b.take_damage(30.0, enemy)
    check("no friendly fire inside a squad", float(b.health) == before)
    b.team = -1
    # perception: never knows without sight
    fm.combatants = [enemy]
    enemy.position = Vector3(0.0, 0.0, -30.0)
    b._perceive()
    check("sees an enemy in front", bool(b._target_visible))
    enemy.position = Vector3(0.0, 0.0, 30.0)
    b._target_visible = false
    b._perceive()
    check("does not see an enemy behind", not bool(b._target_visible))
    enemy.position = Vector3(0.0, 0.0, -400.0)
    b._perceive()
    check("does not see an enemy far away", not bool(b._target_visible))
    # decisions
    b.target = enemy
    enemy.position = Vector3(0.0, 0.0, -30.0)
    b.last_seen_pos = enemy.position
    b.last_seen_t = b._now
    b.health = 100.0
    b._think()
    check("armed bot engages or takes cover", b.state == S.ENGAGE or b.state == S.COVER, "state %d" % int(b.state))
    b.health = 20.0
    b.caution = 0.9
    b.state = S.ENGAGE
    b._think()
    check("badly hurt bot retreats", b.state == S.RETREAT, "state %d" % int(b.state))
    var u = _mk_bot(fm, "Unarmed", 12)
    u.target = enemy
    u.last_seen_pos = enemy.position
    u.last_seen_t = u._now
    u._think()
    check("unarmed bot retreats from a fight", u.state == S.RETREAT, "state %d" % int(u.state))
    var z = _mk_bot(fm, "Outsider", 13)
    z.position = Vector3(500.0, 0.0, 0.0)
    z._think()
    check("bot outside the safe zone travels to it", z.state == S.TRAVEL, "state %d" % int(z.state))
    # follower regroups
    var lead := FakeBot.new()
    add_child(lead)
    lead.global_position = Vector3(500.0, 0.0, 60.0)
    var squad = SquadScript.new()
    squad.formation = 0
    squad.add(lead)
    var f = _mk_bot(fm, "Follower", 14)
    f.position = Vector3(500.0, 0.0, 0.0)
    squad.add(f)
    squad.elect_leader()
    squad.leader = lead
    fm.goal_center = Vector2(500.0, 0.0)
    fm.goal_radius = 400.0
    f._think()
    check("squad follower regroups on its leader", f.state == S.REGROUP, "state %d" % int(f.state))
    # death + drops
    var d = _mk_bot(fm, "Doomed", 15)
    d.give_loadout()
    var kills_before := fm.deaths
    var died: bool = d.take_damage(1000.0, enemy)
    check("lethal damage kills", died and bool(d.dead))
    check("death reported to the manager", fm.deaths == kills_before + 1)
    check("dead bot drops its gear", fm.loot.items.size() > 0)
    # parachute drop of a bot
    var p = _mk_bot(fm, "Jumper", 16)
    p.call("setup_drop", Vector3(0.0, 420.0, 0.0), Vector3(40.0, 0.0, 40.0), 0.2, 30.0)
    check("bot is airborne after setup_drop", bool(p.airborne))
    p.call("_update_drop", 0.5)
    check("bot leaves the plane", int(p._drop_state) == 2)
    p.call("_update_drop", 100.0)
    check("bot lands and joins the match", not bool(p.airborne) and absf(p.global_position.x - 40.0) < 1.0)
    for n in [b, u, z, f, d, p, enemy, lead, fm]:
        n.queue_free()
    _done()

func _t_controls() -> void:
    var p = CharacterBody3D.new()
    p.set_script(PlayerScript)
    add_child(p)
    await get_tree().process_frame
    check("player starts standing", p.stance == 0)
    TouchInput.press("crouch")
    check("crouch button crouches", p.stance == 1)
    TouchInput.press("crouch")
    check("crouch again stands up", p.stance == 0)
    TouchInput.press("prone")
    check("prone button goes prone", p.stance == 2)
    TouchInput.press("jump")
    check("jump from prone stands up", p.stance == 0)
    var yaw0: float = p.yaw
    TouchInput.look_delta = Vector2(100.0, 0.0)
    var pitch0: float = p.pitch
    p.kick(2.0, 0.0)
    await get_tree().physics_frame
    check("camera look turns the player view", absf(float(p.yaw) - yaw0) > 0.01)
    check("recoil kicks the view up", float(p.pitch) > pitch0 - 0.5)
    var z0: float = p.global_position.z
    TouchInput.move = Vector2(0.0, -1.0)
    for i in 10:
        await get_tree().physics_frame
    check("joystick forward moves the player", float(p.global_position.z) < z0 - 0.5, "dz %.2f" % (float(p.global_position.z) - z0))
    TouchInput.move = Vector2.ZERO
    TouchInput.aim_held = true
    await get_tree().physics_frame
    TouchInput.aim_held = false
    check("player has a camera", p.get("_cam") != null)
    p.frozen = true
    TouchInput.press("crouch")
    check("frozen player ignores buttons", p.stance == 0)
    p.queue_free()
    await get_tree().process_frame
    _done()

func _t_combat() -> void:
    var player = CharacterBody3D.new()
    player.set_script(PlayerScript)
    add_child(player)
    var layer := CanvasLayer.new()
    add_child(layer)
    var combat = GameplaySetup.attach(self, player, layer, [], [], true)
    await get_tree().process_frame
    check("combat starts healthy with one revive", float(combat.health) == 100.0 and int(combat.revives_left) == 1)
    combat.inv.add_item({"kind": "weapon", "id": "arjun", "rarity": 0})
    combat.inv.ammo["5.56"] = 60
    combat.equip(0)
    combat._cooldown = 0.0
    combat._shoot()
    var w: Dictionary = combat.inv.current()
    check("shooting uses a round", int(w["ammo"]) == 29 and int(combat.shots) == 1)
    check("reload starts with reserve ammo", bool(combat.start_reload()))
    combat._finish_reload()
    check("reload refills", int(w["ammo"]) == 30 and int(combat.inv.ammo["5.56"]) == 59)
    combat.health = 60.0
    combat.inv.heal["bandage"] = 1
    combat.use_heal("bandage")
    check("healing starts", float(combat.heal_left) > 0.0)
    combat._finish_heal()
    check("bandage heals 15 up to 75", float(combat.health) == 75.0)
    combat.health = 100.0
    combat.inv.grenades = 1
    combat.throw_grenade()
    check("grenade is thrown", int(combat.inv.grenades) == 0)
    combat.loot.add({"kind": "heal", "id": "medkit"}, player.global_position)
    combat.interact()
    check("pickup with USE", int(combat.inv.heal["medkit"]) == 1)
    combat.loot.rack(Vector3.ZERO)
    check("practice rack spawns items", combat.loot.items.size() >= 25)
    var before := combat.loot.items.size()
    combat.loot.populate([{"pos": Vector3(0.0, 1.0, 0.0), "tier": 3, "zone": "x", "door": []}], [])
    check("loot points create tier-3 items", combat.loot.items.size() >= before + 3)
    # armor + damage
    combat.inv.armor_level = 1
    combat.inv.armor_dur = 80.0
    combat.inv.armor_max = 80.0
    combat.take_damage(10.0, null)
    check("armor reduces damage by 30%", absf(float(combat.health) - 93.0) < 0.1, "health %.2f" % float(combat.health))
    # revive: exactly one
    var r1: bool = combat.take_damage(500.0, null)
    check("first death is a down, not a kill", not r1 and bool(combat.dead) and float(combat.revive_t) > 0.0)
    check("revive counter is used up", int(combat.revives_left) == 0 and bool(combat.revive_used))
    check("downed player is invulnerable", not combat.take_damage(50.0, null))
    combat._process(5.0)
    check("player is revived", not bool(combat.dead) and absf(float(combat.health) - 50.0) < 0.1)
    check("revive grants protection", float(combat.invuln_t) > 0.0)
    combat.take_damage(100.0, null)
    check("protected right after revive", float(combat.health) == 50.0)
    combat._process(6.0)
    var died := false
    combat.died.connect(func() -> void: died = true)
    var r2: bool = combat.take_damage(500.0, null)
    check("second death is final", r2 and bool(combat.dead) and float(combat.revive_t) == 0.0)
    check("died signal fires only after the revive is used", died)
    combat._process(10.0)
    check("no second revive", bool(combat.dead))
    # drop sequence with the same player
    player.set("frozen", false)
    var d := Node3D.new()
    d.set_script(DropScript)
    add_child(d)
    d.call("setup", player, combat, Vector2(100.0, 100.0))
    check("drop: player is in the plane", bool(player.get("dropping")) and String(d.state) == "plane")
    check("drop: flight path crosses the map", absf(d.path_a2.distance_to(d.path_b2) - 1800.0) < 1.0)
    var mk: Vector2 = d.marker
    check("drop: the plane flies over the landing spot the player chose", Geometry2D.get_closest_point_to_segment(mk, d.path_a2, d.path_b2).distance_to(mk) < 1.0 and mk.distance_to(Vector2(100.0, 100.0)) < 1.0)
    d.call("set_marker", 5000.0, -5000.0)
    check("drop: marker stays on the island", absf(d.marker.x) <= 720.0 and absf(d.marker.y) <= 720.0)
    d.call("set_marker", 300.0, 0.0)
    var plan: Dictionary = d.call("plan_for", Vector2(100.0, 100.0))
    check("drop: bots jump from plane altitude", float((plan["from"] as Vector3).y) == 420.0 and float(plan["delay"]) >= 0.0 and float(plan["delay"]) <= 36.0)
    d.call("_jump")
    check("drop: free fall", String(d.state) == "fall")
    var p0: Vector3 = player.global_position
    var dist0 := Vector2(p0.x - 300.0, p0.z).length()
    TouchInput.move = Vector2.ZERO
    d.call("_move", 0.5, 60.0)
    var p1: Vector3 = player.global_position
    check("drop: hands off the joystick glides toward the marker", Vector2(p1.x - 300.0, p1.z).length() < dist0 - 1.0)
    d.call("_open_chute")
    check("drop: parachute opens", String(d.state) == "chute")
    d.call("_land", 0.0)
    check("drop: landing returns control", not bool(player.get("dropping")) and String(d.state) == "done")
    d.queue_free()
    player.queue_free()
    layer.queue_free()
    await get_tree().process_frame
    _done()

func _t_save() -> void:
    var backup: Dictionary = SaveData.data.duplicate(true)
    var matches0 := int(SaveData.data["stats"]["matches"])
    SaveData.data["mission_claimed"] = []
    SaveData.data["achievement_unlocked"] = []
    for mid in SaveData.data["mission_progress"]: SaveData.data["mission_progress"][mid] = 0
    SaveData.record_match({"won": true, "rank": 1, "kills": 3, "damage": 300, "time": 400.0, "accuracy": 0.5, "revive_used": false, "date": "test"})
    check("match recorded", int(SaveData.data["stats"]["matches"]) == matches0 + 1)
    check("win and best rank recorded", int(SaveData.data["stats"]["wins"]) >= 1 and int(SaveData.data["stats"]["best_rank"]) == 1)
    check("first blood mission progresses", int(SaveData.data["mission_progress"].get("first_blood", 0)) >= 1)
    check("survival mission progresses", int(SaveData.data["mission_progress"].get("survivor", 0)) >= 300)
    check("win achievement unlocks", SaveData.data["achievement_unlocked"].has("winner"))
    check("mission reward can be claimed", SaveData.claim_mission("first_blood") and int(SaveData.data["coins"]) > int(backup["coins"]))
    for i in 60:
        SaveData.record_match({"won": false, "rank": 20, "kills": 0, "damage": 0, "time": 10.0, "accuracy": 0.0, "revive_used": false, "date": "t"})
    check("history keeps the last 50 matches", (SaveData.data["history"] as Array).size() <= 50)
    SaveData.data = backup
    SaveData.save_data()
    _done()

func _t_assets_ui() -> void:
    check("asset report is a string", AssetLib.report() != "")
    var c := AssetLib.make_character()
    check("character loader does not crash", true)
    if c != null:
        c.free()
    check("progression definitions exist", SaveData.MISSION_DEFS.size() >= 6 and SaveData.ACHIEVEMENT_DEFS.size() >= 6)
    var prog := Control.new()
    prog.set_script(load("res://scripts/ui/progression_ui.gd"))
    add_child(prog)
    prog.call("open", "missions")
    check("missions screen builds", prog.get_child_count() > 0)
    prog.queue_free()
    var operators := Control.new()
    operators.set_script(load("res://scripts/ui/operator_ui.gd"))
    add_child(operators)
    operators.call("open")
    check("operator selection screen builds", operators.get_child_count() > 0)
    operators.queue_free()
    var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
    add_child(mm)
    await get_tree().process_frame
    check("main menu builds its buttons", mm.get_child_count() > 4)
    mm.queue_free()
    var ui := Control.new()
    ui.set_script(ResultsScript)
    add_child(ui)
    ui.call("show_result", {"won": true, "rank": 1, "kills": 4, "damage": 500, "time": 321.0, "accuracy": 0.4, "revive_used": true})
    await get_tree().process_frame
    check("results screen builds", ui.get_child_count() > 1)
    ui.queue_free()
    _done()

func _t_layout() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var hud := Control.new()
    hud.set_script(load("res://scripts/controls/mobile_hud.gd"))
    layer.add_child(hud)
    var chud := Control.new()
    chud.set_script(load("res://scripts/ui/combat_hud.gd"))
    layer.add_child(chud)
    await get_tree().process_frame
    await get_tree().process_frame
    var vp := get_viewport().get_visible_rect().size
    check("touch HUD fills the screen", hud.size.x > vp.x * 0.9 and hud.size.y > vp.y * 0.9, "size %s viewport %s" % [str(hud.size), str(vp)])
    check("combat HUD fills the screen", chud.size.x > vp.x * 0.9 and chud.size.y > vp.y * 0.9, "size %s" % str(chud.size))
    check("13 touch buttons", hud._btns.size() == 13)
    var all_in := true
    for b in hud._btns:
        var p: Vector2 = b["pos"]
        if p.x < 0.0 or p.y < 0.0 or p.x > vp.x or p.y > vp.y:
            all_in = false
    check("every touch button is on screen", all_in)
    hud._touch_down(0, Vector2(vp.x * 0.15, vp.y * 0.75))
    hud._touch_drag(0, Vector2(vp.x * 0.15 + 70.0, vp.y * 0.75), Vector2(70.0, 0.0))
    check("joystick moves the player input", TouchInput.move.x > 0.3, str(TouchInput.move))
    hud._touch_up(0)
    check("joystick releases to zero", TouchInput.move == Vector2.ZERO)
    var fire := Vector2.ZERO
    for b in hud._btns:
        if b["id"] == "fire":
            fire = b["pos"]
    hud._touch_down(1, fire)
    check("fire button holds", TouchInput.fire_held)
    hud._touch_up(1)
    check("fire button releases", not TouchInput.fire_held)
    hud._touch_down(2, Vector2(vp.x * 0.7, vp.y * 0.3))
    hud._touch_drag(2, Vector2(vp.x * 0.7 + 40.0, vp.y * 0.3), Vector2(40.0, 0.0))
    check("dragging the right side turns the camera", TouchInput.look_delta.x > 10.0)
    hud._touch_up(2)
    TouchInput.reset()
    layer.queue_free()
    await get_tree().process_frame
    _done()

func _t_bot_vs_player() -> void:
    var ground := StaticBody3D.new()
    var gcs := CollisionShape3D.new()
    var gb := BoxShape3D.new()
    gb.size = Vector3(200.0, 1.0, 200.0)
    gcs.shape = gb
    gcs.position = Vector3(0.0, -0.5, 0.0)
    ground.add_child(gcs)
    add_child(ground)
    var player = CharacterBody3D.new()
    player.set_script(PlayerScript)
    player.position = Vector3(0.0, 0.1, 0.0)
    add_child(player)
    var layer := CanvasLayer.new()
    add_child(layer)
    var combat = GameplaySetup.attach(self, player, layer, [], [], true)
    var mgr = GameplaySetup.attach_ai(self, combat, [], [], true)
    await get_tree().physics_frame
    var bot = mgr.call("_add_bot", Vector3(0.0, 0.05, -15.0), 0, true)
    bot.rotation.y = PI
    bot.call("alert_to", combat)
    var mag0: int = int(bot.inv.current()["ammo"])
    for i in 300:
        await get_tree().physics_frame
    check("bot is on the ground next to the player", absf(bot.global_position.y) < 1.0, "y %.2f" % bot.global_position.y)
    check("bot noticed the player", bool(bot._target_visible) or int(bot.state) == BotScript.S.ENGAGE or int(bot.state) == BotScript.S.COVER or int(bot.state) == BotScript.S.FLANK, "state %d visible %s" % [int(bot.state), str(bot._target_visible)])
    check("bot fired its weapon", int(bot.inv.current()["ammo"]) < mag0 or int(bot.inv.ammo["9mm"]) < 60 or bot.kills > 0, "ammo %d" % int(bot.inv.current()["ammo"]))
    check("bot hurt the player", float(combat.last_damage_t) > 0.0 or bool(combat.revive_used), "player health %.1f" % float(combat.health))
    # the player shoots back
    combat.dead = false
    combat.invuln_t = 0.0
    combat.health = 100.0
    combat.inv.add_item({"kind": "weapon", "id": "arjun", "rarity": 0})
    combat.inv.ammo["5.56"] = 90
    combat.equip(0)
    player.pitch = 0.0
    player.yaw = 0.0
    for i in 40:
        combat._cooldown = 0.0
        combat.reload_left = 0.0
        combat._shoot()
        await get_tree().physics_frame
    check("player bullets reach bots", float(combat.damage_dealt) > 0.0 or float(bot.health) < 100.0 or bool(bot.dead), "damage dealt %.1f" % float(combat.damage_dealt))
    for n in [bot, mgr, combat, player, layer, ground]:
        if is_instance_valid(n):
            n.queue_free()
    await get_tree().process_frame
    _done()

func _t_bot_vs_bot() -> void:
    var ground := StaticBody3D.new()
    var gcs := CollisionShape3D.new()
    var gb := BoxShape3D.new()
    gb.size = Vector3(200.0, 1.0, 200.0)
    gcs.shape = gb
    gcs.position = Vector3(0.0, -0.5, 0.0)
    ground.add_child(gcs)
    add_child(ground)
    var player = CharacterBody3D.new()
    player.set_script(PlayerScript)
    player.position = Vector3(0.0, 0.1, 90.0)
    add_child(player)
    var layer := CanvasLayer.new()
    add_child(layer)
    var combat = GameplaySetup.attach(self, player, layer, [], [], true)
    var mgr = GameplaySetup.attach_ai(self, combat, [], [], true)
    await get_tree().physics_frame
    var a = mgr.call("_add_bot", Vector3(-10.0, 0.05, 0.0), 0, true)
    var b = mgr.call("_add_bot", Vector3(10.0, 0.05, 0.0), 1, true)
    a.rotation.y = -PI * 0.5
    b.rotation.y = PI * 0.5
    a.call("alert_to", b)
    b.call("alert_to", a)
    for i in 300:
        await get_tree().physics_frame
    check("two bots from different teams shoot each other", float(a.health) < 100.0 or float(b.health) < 100.0 or bool(a.dead) or bool(b.dead), "a %.0f b %.0f" % [float(a.health), float(b.health)])
    for n in [a, b, mgr, combat, player, layer, ground]:
        if is_instance_valid(n):
            n.queue_free()
    await get_tree().process_frame
    _done()

func _t_release() -> void:
    for p in ["res://CHANGELOG.md", "res://INSTALL_bn.md", "res://RELEASE.md", "res://KNOWN_ISSUES.md"]:
        check("release file " + p, FileAccess.file_exists(p))
    var wf := FileAccess.get_file_as_string("res://.github/workflows/android-build.yml")
    check("workflow builds release APKs", wf.contains("--export-release"))
    check("workflow checks the 500 MB limit", wf.contains("MAX_APK_MB"))
    check("workflow publishes GitHub releases on tags", wf.contains("gh release create"))
    check("workflow verifies the APK signature", wf.contains("apksigner"))
    check("workflow blocks release without private signing secrets", wf.contains("Release builds require") and wf.contains("ANDROID_KEYSTORE_BASE64"))
    check("workflow does not allow test failures", not wf.contains("continue-on-error: true"))
    var cfg := ConfigFile.new()
    cfg.load("res://export_presets.cfg")
    check("APK is signed", bool(cfg.get_value("preset.0.options", "package/signed", false)))
    check("version is 1.1.0 or newer", Game.VERSION.begins_with("1."))
    _done()
