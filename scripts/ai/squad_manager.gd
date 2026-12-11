extends RefCounted
## Creates, grows, shrinks and dissolves squads while the match runs.
## Squads form at deployment (random mix every match) and also dynamically: friendly bots
## that meet while not fighting can team up; squads break up when they are old, split apart,
## or shrink below two members.

const SquadScript := preload("res://scripts/ai/squad.gd")

var manager
var squads: Array = []
var formed_total := 0
var disbanded_total := 0
var _next_id := 0
var _t := 0.0
var _form_t := 0.0
var _log_t := 0.0
var _rng := RandomNumberGenerator.new()

func _init(mgr) -> void:
    manager = mgr
    _rng.randomize()

func _clock() -> float:
    return Time.get_ticks_msec() / 1000.0

func form(members: Array):
    var s = SquadScript.new()
    s.id = _next_id
    _next_id += 1
    s.formation = _rng.randi() % 3
    s.lifetime = _rng.randf_range(150.0, 400.0)
    s.formed_t = _clock()
    for m in members:
        s.add(m)
    s.elect_leader()
    squads.append(s)
    formed_total += 1
    return s

func disband(s) -> void:
    for m in s.members.duplicate():
        s.remove(m)
    squads.erase(s)
    disbanded_total += 1

func update(dt: float) -> void:
    _t += dt
    _form_t += dt
    _log_t += dt
    if _t >= 1.0:
        _t = 0.0
        _cleanup()
    if _form_t >= 4.0:
        _form_t = 0.0
        _try_form()
    if _log_t >= 30.0:
        _log_t = 0.0
        print("Squads: %d active, %d formed, %d disbanded, alive %d" % [squads.size(), formed_total, disbanded_total, manager.alive])

func _cleanup() -> void:
    var now := _clock()
    for s in squads.duplicate():
        s.prune()
        if s.members.size() < 2:
            disband(s)
            continue
        if s.leader == null or bool(s.leader.dead):
            s.elect_leader()
        for m in s.members.duplicate():
            if m == s.leader:
                continue
            var d: float = m.global_position.distance_to(s.leader.global_position)
            if d > 200.0:
                m.sep_t += 1.0
            else:
                m.sep_t = 0.0
            if m.sep_t > 25.0:
                s.remove(m)
        if s.members.size() < 2:
            disband(s)
            continue
        s.assign_roles()
        if now - s.formed_t > s.lifetime and not s.in_fight(now) and _rng.randf() < 0.15:
            disband(s)

func _try_form() -> void:
    var made := 0
    for a in manager.bots:
        if made >= 2:
            break
        if bool(a.dead) or bool(a.airborne) or a.squad != null or float(a.sociability) < 0.45 or a.in_combat():
            continue
        var best = null
        var bd := 30.0
        for o in manager.bots:
            if o == a or bool(o.dead) or bool(o.airborne) or o.in_combat():
                continue
            if o.squad != null:
                if o.squad.members.size() >= SquadScript.MAX_SQUAD or float(o.squad.leader.sociability) < 0.4:
                    continue
            elif float(o.sociability) < 0.45:
                continue
            var d: float = a.global_position.distance_to(o.global_position)
            if d < bd:
                bd = d
                best = o
        if best == null or _rng.randf() > float(a.sociability) * 0.8:
            continue
        if best.squad != null:
            best.squad.add(a)
            best.squad.assign_roles()
        else:
            form([best, a])
        made += 1
