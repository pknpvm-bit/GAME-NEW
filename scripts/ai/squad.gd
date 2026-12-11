extends RefCounted
## A temporary team of bots: shared enemy / noise info, a leader, formation slots, roles.

const MAX_SQUAD := 3    # no team-ups bigger than three

const SLOTS := [
    [Vector3(-4, 0, 4), Vector3(4, 0, 4), Vector3(0, 0, 8)],     # wedge
    [Vector3(-5, 0, 0), Vector3(5, 0, 0), Vector3(10, 0, 0)],    # line
    [Vector3(0, 0, 5), Vector3(0, 0, 10), Vector3(0, 0, 15)],    # column
]

var id := 0
var members: Array = []
var leader = null
var formation := 0
var lifetime := 250.0
var formed_t := 0.0
var enemy = null
var enemy_pos := Vector3.ZERO
var enemy_t := -100.0
var noise_pos := Vector3.ZERO
var noise_t := -100.0
var fight_t := -100.0

func add(m) -> bool:
    if members.has(m):
        return true
    if members.size() >= MAX_SQUAD:
        return false
    members.append(m)
    m.team = id
    m.squad = self
    m.sep_t = 0.0
    return true

func remove(m) -> void:
    members.erase(m)
    m.team = -1
    m.squad = null
    m.squad_role = ""
    if leader == m:
        elect_leader()

func prune() -> void:
    members = members.filter(func(m) -> bool: return not bool(m.dead))

func elect_leader() -> void:
    var best = null
    var bs := -1.0
    for m in members:
        if not bool(m.dead) and float(m.skill) > bs:
            bs = float(m.skill)
            best = m
    leader = best
    assign_roles()

func assign_roles() -> void:
    var f := 0
    for m in members:
        if m == leader:
            m.squad_role = "anchor"
        else:
            m.squad_role = ["flank_l", "flank_r", "support"][mini(f, 2)]
            f += 1

func slot_for(member) -> Vector3:
    if leader == null:
        return member.global_position
    var followers := members.filter(func(m) -> bool: return m != leader and not bool(m.dead))
    var i := followers.find(member)
    if i < 0:
        return member.global_position
    var off: Vector3 = SLOTS[formation][mini(i, 2)]
    var b: Basis = leader.global_transform.basis
    return leader.global_position + b * off

func max_member_dist(from) -> float:
    var far := 0.0
    for m in members:
        if m != from and not bool(m.dead):
            far = maxf(far, from.global_position.distance_to(m.global_position))
    return far

func share_enemy(e, pos: Vector3, now: float) -> void:
    enemy = e
    enemy_pos = pos
    enemy_t = now
    fight_t = now

func share_noise(pos: Vector3, now: float) -> void:
    noise_pos = pos
    noise_t = now

func report_attack(victim, attacker, now: float) -> void:
    var err := 10.0
    var p: Vector3 = attacker.global_position + Vector3(randf_range(-err, err), 0.0, randf_range(-err, err))
    share_enemy(attacker, p, now)

func in_fight(now: float) -> bool:
    return now - fight_t < 20.0
