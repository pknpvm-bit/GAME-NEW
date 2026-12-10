extends Node3D
## Match start: a plane crosses the map. The player jumps (or is pushed out at the end),
## free-falls, opens the parachute (JUMP again, or automatically low down) and lands.
## Bots appear from the same plane (plan_for) and glide to their landing spots.

const MapData := preload("res://scripts/world/map_data.gd")
const PLANE_ALT := 420.0
const PLANE_TIME := 34.0
const FALL_SPEED := 45.0
const CHUTE_SPEED := 7.0
const AUTO_OPEN_ALT := 140.0
const FALL_HSPEED := 24.0
const CHUTE_HSPEED := 12.0

var active := true
var info_text := ""
var path_a2 := Vector2.ZERO
var path_b2 := Vector2.ZERO
var plane_pos := Vector3.ZERO
var state := "plane"

var _t := 0.0
var _vy := 0.0
var _player
var _combat
var _plane: Node3D
var _chute: Node3D
var _wind
var _rng := RandomNumberGenerator.new()

static func make_chute(col: Color) -> Node3D:
    var n := Node3D.new()
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 2.4
    sm.height = 2.4
    sm.is_hemisphere = true
    sm.radial_segments = 12
    sm.rings = 4
    mi.mesh = sm
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = m
    n.add_child(mi)
    return n

func setup(player: CharacterBody3D, combat) -> void:
    add_to_group("drop")
    _player = player
    _combat = combat
    _rng.randomize()
    var ang := _rng.randf() * TAU
    var dir := Vector2(cos(ang), sin(ang))
    var off := Vector2(-dir.y, dir.x) * _rng.randf_range(-250.0, 250.0)
    path_a2 = off - dir * 900.0
    path_b2 = off + dir * 900.0
    _build_plane()
    player.set("dropping", true)
    player.set("cam_dist", 16.0)
    _hide_player(true)
    TouchInput.action_pressed.connect(_on_action)
    Sfx.loop3d("engine", _plane, 1.2)
    _update_plane(0.0)
    combat.toast.emit("You are in the plane - tap JUMP to leave")

func plan_for(xz: Vector2) -> Dictionary:
    var cp := Geometry2D.get_closest_point_to_segment(xz, path_a2, path_b2)
    var u := clampf(path_a2.distance_to(cp) / path_a2.distance_to(path_b2), 0.0, 1.0)
    return {"from": Vector3(cp.x, PLANE_ALT, cp.y), "delay": u * PLANE_TIME + _rng.randf_range(0.0, 1.5)}

func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    mi.material_override = m
    mi.position = pos
    parent.add_child(mi)

func _build_plane() -> void:
    _plane = Node3D.new()
    add_child(_plane)
    _box(_plane, Vector3(4.0, 3.5, 22.0), Vector3.ZERO, Color(0.95, 0.95, 0.95))
    _box(_plane, Vector3(30.0, 0.5, 5.0), Vector3(0.0, -0.3, 1.0), Color("ff9933"))
    _box(_plane, Vector3(0.5, 4.5, 3.5), Vector3(0.0, 3.5, 9.0), Color("138808"))
    _box(_plane, Vector3(9.0, 0.4, 2.5), Vector3(0.0, 1.0, 9.5), Color("ff9933"))
    _box(_plane, Vector3(2.6, 2.4, 3.0), Vector3(0.0, 0.2, -12.0), Color(0.3, 0.35, 0.5))
    var d := (path_b2 - path_a2).normalized()
    _plane.rotation.y = atan2(-d.x, -d.y)

func _update_plane(t: float) -> void:
    if _plane == null:
        return
    var p2 := path_a2 + (path_b2 - path_a2) * (t / PLANE_TIME)
    plane_pos = Vector3(p2.x, PLANE_ALT, p2.y)
    _plane.global_position = plane_pos

func _vis() -> Node3D:
    return _player.get("_visual")

func _hide_player(on: bool) -> void:
    _vis().visible = not on

func _ground_y(p: Vector3) -> float:
    return MapData.height_at(p.x, p.z)

func _on_action(a: String) -> void:
    if a != "jump":
        return
    if state == "plane":
        _jump()
    elif state == "fall":
        _open_chute()

func _physics_process(delta: float) -> void:
    _t += delta
    _update_plane(_t)
    if _plane != null and _t > PLANE_TIME + 25.0:
        _plane.queue_free()
        _plane = null
    if Input.is_action_just_pressed("ui_accept"):
        _on_action("jump")
    match state:
        "plane":
            _do_plane()
        "fall":
            _do_fall(delta)
        "chute":
            _do_chute(delta)

func _do_plane() -> void:
    _player.global_position = plane_pos + Vector3(0.0, -2.0, 0.0)
    var left := int(ceil(PLANE_TIME - _t))
    info_text = "IN THE PLANE  -  tap JUMP to leave  (auto-jump in %d s)" % left
    if _t >= PLANE_TIME:
        _jump()

func _jump() -> void:
    state = "fall"
    _vy = -20.0
    _hide_player(false)
    _player.set("cam_dist", 7.0)
    if _player.get("_anim") == null:
        _vis().rotation_degrees.x = -75.0
    _wind = Sfx.loop2d("wind", 0.5)
    _combat.toast.emit("Jumped! Steer with the joystick, tap JUMP to open the parachute")

func _move(delta: float, hspeed: float) -> void:
    var inp := TouchInput.move
    var yaw: float = _player.yaw
    var h := Basis(Vector3.UP, yaw) * Vector3(inp.x, 0.0, inp.y) * hspeed
    _player.global_position += (h + Vector3(0.0, _vy, 0.0)) * delta
    _vis().rotation.y = yaw

func _do_fall(delta: float) -> void:
    _vy = move_toward(_vy, -FALL_SPEED, 40.0 * delta)
    _move(delta, FALL_HSPEED)
    var p: Vector3 = _player.global_position
    var alt := p.y - _ground_y(p)
    info_text = "FREE FALL   ALT %d m   -   tap JUMP to open the parachute (auto at %d m)" % [int(alt), int(AUTO_OPEN_ALT)]
    if alt <= AUTO_OPEN_ALT:
        _open_chute()
    else:
        _check_landing(delta)

func _open_chute() -> void:
    if state != "fall":
        return
    state = "chute"
    _chute = make_chute(Color("ff9933") if _rng.randf() < 0.5 else Color("138808"))
    _player.add_child(_chute)
    _chute.position = Vector3(0.0, 2.8, 0.0)
    _vis().rotation_degrees.x = 0.0
    _player.set("cam_dist", 6.0)
    if _wind != null:
        _wind.queue_free()
        _wind = null
    Sfx.play2d("chute")
    _combat.toast.emit("Parachute open")

func _do_chute(delta: float) -> void:
    _vy = move_toward(_vy, -CHUTE_SPEED, 30.0 * delta)
    _move(delta, CHUTE_HSPEED)
    var p: Vector3 = _player.global_position
    info_text = "PARACHUTE   ALT %d m   -   steer with the joystick" % int(p.y - _ground_y(p))
    _check_landing(delta)

func _check_landing(delta: float) -> void:
    var p: Vector3 = _player.global_position
    var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.5, 0.0), p + Vector3(0.0, _vy * delta - 0.6, 0.0), 1)
    var hit := get_world_3d().direct_space_state.intersect_ray(q)
    if not hit.is_empty():
        var hp: Vector3 = hit["position"]
        _land(hp.y)
    elif p.y <= _ground_y(p) + 0.1:
        _land(_ground_y(p))

func _land(y: float) -> void:
    var p: Vector3 = _player.global_position
    _player.global_position = Vector3(p.x, y + 0.05, p.z)
    _player.set("dropping", false)
    _player.set("cam_dist", 0.0)
    _player.velocity = Vector3.ZERO
    _vis().rotation_degrees.x = 0.0
    if _chute != null:
        _chute.queue_free()
        _chute = null
    if _wind != null:
        _wind.queue_free()
        _wind = null
    state = "done"
    active = false
    info_text = ""
    TouchInput.action_pressed.disconnect(_on_action)
    _combat.toast.emit("Landed! Find a weapon - 49 opponents are somewhere out there")
