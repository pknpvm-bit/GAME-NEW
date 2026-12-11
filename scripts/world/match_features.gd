extends Node3D
## Offline match extras: airdrops, drivable prototype vehicles, player-led squad,
## quick radio pings and teammate rescue. Voice chat requires network/audio infrastructure.

const MapData := preload("res://scripts/world/map_data.gd")
const SquadScript := preload("res://scripts/ai/squad.gd")

var player: CharacterBody3D
var combat
var manager
var loot
var toast: Callable
var _rng := RandomNumberGenerator.new()
var _airdrop_clock := 0.0
var _drop_nodes: Array[Node3D] = []
var _vehicles: Array[Node3D] = []
var _driving: VehicleBody3D
var _saved_player_visible := true
var _ping_clock := 0.0
var _ping_index := 0
var _ping_names := ["ENEMY HERE", "LOOT HERE", "REGROUP", "DANGER"]
var _revive_target
var _revive_left := 0.0
var _vehicle_speed := 0.0
var _vehicle_wheels: Array[VehicleWheel3D] = []
var _engine_audio: AudioStreamPlayer3D

func setup(p, c, m, l, notify: Callable) -> void:
    player = p
    combat = c
    manager = m
    loot = l
    toast = notify
    _rng.randomize()
    _spawn_vehicles()

func _process(delta: float) -> void:
    if player == null or combat == null:
        return
    _airdrop_clock += delta
    if _airdrop_clock >= 150.0:
        _airdrop_clock = 0.0
        _spawn_airdrop()
    for d in _drop_nodes:
        if is_instance_valid(d) and not bool(d.get_meta("landed", false)):
            d.position.y = move_toward(d.position.y, float(d.get_meta("ground_y")) + 0.4, 3.0 * delta)
            if d.position.y <= float(d.get_meta("ground_y")) + 0.41:
                d.set_meta("landed", true)
                var chute = d.get_node_or_null("Parachute")
                if chute != null:
                    chute.queue_free()
                _notify("Airdrop landed — orange beacon marked on the field")
    if _driving != null:
        _drive_tick(delta)
    if _revive_left > 0.0:
        _revive_left -= delta
        if _revive_left <= 0.0:
            _finish_rescue()

func handle_action(action: String) -> bool:
    match action:
        "drive":
            if _driving != null:
                _exit_vehicle()
            else:
                _enter_nearest_vehicle()
            return true
        "airdrop":
            _collect_airdrop()
            return true
        "squad":
            _form_player_squad()
            return true
        "ping":
            _send_ping()
            return true
        "rescue":
            _start_rescue()
            return true
    return false

func _notify(s: String) -> void:
    if toast.is_valid():
        toast.call(s)

func _make_mat(color: Color, metallic := 0.0, roughness := 0.65) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.metallic = metallic
    m.roughness = roughness
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = _make_mat(color, 0.25)
    parent.add_child(mi)
    return mi

func _spawn_vehicles() -> void:
    var roads: Array = MapData.roads()
    for i in 6:
        var p := Vector2(_rng.randf_range(-600.0, 600.0), _rng.randf_range(-600.0, 600.0))
        if not roads.is_empty():
            var rd: Dictionary = roads[_rng.randi_range(0, roads.size() - 1)]
            var pts: PackedVector2Array = rd.get("baked", PackedVector2Array())
            if pts.size() > 4:
                p = pts[_rng.randi_range(2, pts.size() - 3)]
        var v := VehicleBody3D.new()
        v.name = "DriveableVehicle_%02d" % i
        v.mass = 1150.0 + float(i % 3) * 260.0
        v.position = Vector3(p.x, MapData.height_at(p.x, p.y) + 1.1, p.y)
        v.rotation.y = _rng.randf() * TAU
        v.linear_damp = 0.12
        v.angular_damp = 1.8
        v.continuous_cd = true
        add_child(v)
        _build_vehicle(v, i % 3)
        _vehicles.append(v)

func _build_vehicle(v: VehicleBody3D, kind: int) -> void:
    var length := [4.2, 5.6, 7.2][kind]
    var width := [1.9, 2.1, 2.5][kind]
    var body_color := [Color("d64b32"), Color("e2b83f"), Color("465c49")][kind]
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(width, 0.85, length)
    collision.shape = shape
    collision.position.y = 0.72
    v.add_child(collision)
    _box(v, Vector3(width, 0.75, length), Vector3(0, 0.65, 0), body_color)
    _box(v, Vector3(width * 0.82, 0.7, length * 0.42), Vector3(0, 1.28, 0.15), Color("263b4a"))
    _vehicle_wheels.clear()
    for z in [-length * 0.32, length * 0.32]:
        for x in [-width * 0.52, width * 0.52]:
            var wheel := VehicleWheel3D.new()
            wheel.position = Vector3(x, 0.38, z)
            wheel.wheel_radius = 0.38
            wheel.wheel_rest_length = 0.22
            wheel.suspension_stiffness = 28.0
            wheel.suspension_max_force = 9000.0
            wheel.damping_compression = 3.2
            wheel.damping_relaxation = 4.4
            wheel.use_as_traction = true
            wheel.use_as_steering = absf(z + length * 0.32) < 0.01
            var tire := MeshInstance3D.new()
            var cyl := CylinderMesh.new()
            cyl.top_radius = 0.38
            cyl.bottom_radius = 0.38
            cyl.height = 0.24
            tire.mesh = cyl
            tire.rotation.z = PI * 0.5
            tire.material_override = _make_mat(Color("17191d"), 0.0, 0.92)
            wheel.add_child(tire)
            v.add_child(wheel)
            _vehicle_wheels.append(wheel)
    _box(v, Vector3(width * 0.9, 0.12, 0.12), Vector3(0, 0.35, -length * 0.49), Color("f5e6b0"))
    var label := Label3D.new()
    label.text = "DRIVE  •  USE"
    label.font_size = 36
    label.pixel_size = 0.006
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.position.y = 2.3
    label.modulate = Color("fff1bf")
    v.add_child(label)

func _nearest_vehicle() -> Node3D:
    var best: Node3D
    var bd := 5.5
    for v in _vehicles:
        var d := player.global_position.distance_to(v.global_position)
        if d < bd:
            best = v
            bd = d
    return best

func _enter_nearest_vehicle() -> void:
    var v := _nearest_vehicle()
    if v == null:
        _notify("No vehicle nearby")
        return
    _driving = v as VehicleBody3D
    _vehicle_speed = 0.0
    if _engine_audio != null:
        _engine_audio.queue_free()
    _engine_audio = Sfx.loop3d("engine", _driving, 0.32)
    player.frozen = true
    var visual = player.get("_visual")
    if visual != null:
        visual.visible = false
    _notify("Vehicle entered — DRIVE to exit, joystick to drive")

func _exit_vehicle() -> void:
    if _driving == null:
        return
    player.frozen = false
    player.global_position = _driving.global_position + _driving.global_transform.basis.x * 2.4 + Vector3.UP
    _driving.engine_force = 0.0
    _driving.brake = 8.0
    if _engine_audio != null:
        _engine_audio.stop()
        _engine_audio.queue_free()
        _engine_audio = null
    var visual = player.get("_visual")
    if visual != null:
        visual.visible = true
    _driving = null
    _vehicle_speed = 0.0
    TouchInput.move = Vector2.ZERO
    _notify("Vehicle exited")

func _drive_tick(delta: float) -> void:
    if _driving == null:
        return
    var steer := TouchInput.move.x
    var throttle := -TouchInput.move.y
    var forward_speed := _driving.linear_velocity.dot(-_driving.global_transform.basis.z)
    _driving.steering = lerpf(_driving.steering, steer * 0.48, 4.0 * delta)
    _driving.engine_force = throttle * 1900.0
    _driving.brake = 5.0 if absf(throttle) < 0.08 else 0.0
    if absf(throttle) < 0.08 and absf(forward_speed) < 0.8:
        _driving.brake = 18.0
    _vehicle_speed = forward_speed
    if _engine_audio != null:
        _engine_audio.pitch_scale = clampf(0.72 + absf(forward_speed) / 22.0, 0.72, 1.65)
        _engine_audio.volume_db = linear_to_db(clampf(0.12 + absf(forward_speed) / 40.0, 0.12, 0.48))
    player.global_position = _driving.global_position + Vector3.UP * 0.9
    player.yaw = _driving.rotation.y

func _spawn_airdrop() -> void:
    var p := Vector2(_rng.randf_range(-620.0, 620.0), _rng.randf_range(-620.0, 620.0))
    var ground := MapData.height_at(p.x, p.y)
    var crate := Node3D.new()
    crate.name = "SupplyAirdrop"
    crate.position = Vector3(p.x, ground + 55.0, p.y)
    add_child(crate)
    _box(crate, Vector3(1.8, 1.3, 1.8), Vector3(0, 0.8, 0), Color("#c58a32"))
    _box(crate, Vector3(1.95, 0.12, 1.95), Vector3(0, 1.5, 0), Color("#e6c15c"))
    var beam := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.12
    cylinder.bottom_radius = 0.12
    cylinder.height = 16.0
    beam.mesh = cylinder
    beam.position.y = 9.0
    beam.material_override = _make_mat(Color(1.0, 0.45, 0.08, 0.35))
    crate.add_child(beam)
    var label := Label3D.new()
    label.text = "SUPPLY DROP"
    label.font_size = 42
    label.pixel_size = 0.006
    label.position.y = 2.8
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    crate.add_child(label)
    var chute := Node3D.new()
    chute.name = "Parachute"
    chute.position.y = 5.5
    crate.add_child(chute)
    var canopy := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 3.2
    sphere.height = 1.4
    canopy.mesh = sphere
    canopy.material_override = _make_mat(Color("#f2eee2"))
    chute.add_child(canopy)
    crate.set_meta("ground_y", ground)
    crate.set_meta("landed", false)
    crate.set_meta("opened", false)
    _drop_nodes.append(crate)
    _notify("Supply airdrop inbound — parachute drop marked by an orange beacon")

func _collect_airdrop() -> void:
    var best: Node3D
    var bd := 4.5
    for d in _drop_nodes:
        if not is_instance_valid(d) or not bool(d.get_meta("landed", false)) or bool(d.get_meta("opened", false)):
            continue
        var dist := player.global_position.distance_to(d.global_position)
        if dist < bd:
            best = d
            bd = dist
    if best == null:
        _notify("No unopened airdrop nearby")
        return
    best.set_meta("opened", true)
    best.visible = false
    loot.add({"kind":"weapon", "id":"garuda", "rarity":3}, best.global_position + Vector3(1.5, 0.25, 0))
    loot.add({"kind":"armor", "level":3}, best.global_position + Vector3(-1.5, 0.25, 0))
    loot.add({"kind":"heal", "id":"medkit"}, best.global_position + Vector3(0, 0.25, 1.5))
    loot.add({"kind":"ammo", "type":"7.62", "n":90}, best.global_position + Vector3(0, 0.25, -1.5))
    _notify("Airdrop opened — legendary sniper, Lv3 armor, medkit and ammo released")

func _form_player_squad() -> void:
    if player.get("squad") != null:
        _notify("You already lead a squad")
        return
    var candidates: Array = []
    for b in manager.bots:
        if is_instance_valid(b) and not b.dead and b.squad == null and not b.airborne:
            var d := player.global_position.distance_to(b.global_position)
            if d < 28.0:
                candidates.append([d, b])
    candidates.sort_custom(func(a, b): return a[0] < b[0])
    var members: Array = [player]
    for i in mini(2, candidates.size()):
        members.append(candidates[i][1])
    if members.size() == 1:
        _notify("No free ally nearby — move closer to a friendly bot")
        return
    player.skill = 1.0
    player.dead = false
    manager.squads.form(members)
    _notify("Squad formed — %d members. Allies follow and coordinate." % members.size())

func _send_ping() -> void:
    var msg: String = _ping_names[_ping_index % _ping_names.size()]
    _ping_index += 1
    var mark := Node3D.new()
    mark.position = player.global_position + (-player.global_transform.basis.z * 18.0)
    add_child(mark)
    var pole := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.12
    mesh.bottom_radius = 0.12
    mesh.height = 3.0
    pole.mesh = mesh
    pole.material_override = _make_mat(Color("#ff9d36"), 0.1)
    pole.position.y = 1.5
    mark.add_child(pole)
    var label := Label3D.new()
    label.text = msg
    label.font_size = 48
    label.pixel_size = 0.006
    label.position.y = 3.2
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    mark.add_child(label)
    get_tree().create_timer(8.0).timeout.connect(_remove_ping.bind(mark))
    var squad = player.get("squad")
    if squad != null:
        squad.share_noise(mark.global_position, Time.get_ticks_msec() / 1000.0)
    _notify("Radio ping: " + msg)

func _start_rescue() -> void:
    if _revive_left > 0.0:
        return
    var squad = player.get("squad")
    if squad == null:
        _notify("Join a squad first")
        return
    var best
    var bd := 4.0
    for mate in squad.members:
        if mate == player or not is_instance_valid(mate):
            continue
        if bool(mate.get("downed")):
            var d := player.global_position.distance_to(mate.global_position)
            if d < bd:
                best = mate
                bd = d
    if best == null:
        _notify("No downed squad mate nearby")
        return
    _revive_target = best
    _revive_left = 4.0
    _notify("Reviving squad mate — stay close")

func _finish_rescue() -> void:
    if not is_instance_valid(_revive_target):
        return
    if player.global_position.distance_to(_revive_target.global_position) > 5.0:
        _notify("Revive cancelled — too far away")
    elif _revive_target.has_method("revive_from_squad"):
        _revive_target.call("revive_from_squad")
        _notify("Squad mate revived!")
    else:
        _notify("Squad mate cannot be revived")
    _revive_target = null

func _remove_ping(mark: Node3D) -> void:
    if is_instance_valid(mark):
        mark.queue_free()
