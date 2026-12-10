extends CharacterBody3D
## Third-person player: walk / run / sprint, jump, crouch, prone, aim zoom.
## Shooting, reload, health etc. arrive in Phase 4.

enum Stance { STAND, CROUCH, PRONE }

const WALK_SPEED := 2.6
const RUN_SPEED := 5.0
const SPRINT_SPEED := 7.5
const CROUCH_SPEED := 2.2
const PRONE_SPEED := 1.1
const JUMP_VELOCITY := 5.0
const STAND_H := 1.8
const CROUCH_H := 1.2
const PRONE_H := 0.6
const RADIUS := 0.3
const CAM_HEIGHTS := [1.6, 1.1, 0.5]
const AssetLib := preload("res://scripts/assets/asset_lib.gd")
const AnimDriver := preload("res://scripts/assets/anim_driver.gd")

var stance: int = Stance.STAND
var yaw := 0.0
var pitch := -0.25
var aim_fov := 50.0
var frozen := false
var dead_anim := false
var dropping := false
var cam_dist := 0.0
var _step_t := 0.0
var _limbs: Array = []
var _walk_phase := 0.0
var _model: Node3D
var _anim

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _col := CollisionShape3D.new()
var _shape := CapsuleShape3D.new()
var _visual := Node3D.new()
var _pivot := Node3D.new()
var _arm := SpringArm3D.new()
var _cam := Camera3D.new()
var _cam_height := 1.6

func _ready() -> void:
    collision_layer = 16
    _shape.radius = RADIUS
    _col.shape = _shape
    add_child(_col)
    _build_visual()
    add_child(_visual)
    _pivot.top_level = true
    add_child(_pivot)
    _arm.spring_length = 4.0
    _arm.margin = 0.2
    _arm.add_excluded_object(get_rid())
    _pivot.add_child(_arm)
    _arm.add_child(_cam)
    _cam.current = true
    _apply_stance()
    TouchInput.action_pressed.connect(_on_action)

func kick(pitch_deg: float, yaw_deg: float) -> void:
    pitch = clampf(pitch + deg_to_rad(pitch_deg), deg_to_rad(-60.0), deg_to_rad(40.0))
    yaw += deg_to_rad(yaw_deg)

func _on_action(action: String) -> void:
    if frozen or dropping:
        return
    match action:
        "jump":
            if stance != Stance.STAND:
                stance = Stance.STAND
                _apply_stance()
            elif is_on_floor():
                velocity.y = JUMP_VELOCITY
        "crouch":
            stance = Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH
            _apply_stance()
        "prone":
            stance = Stance.STAND if stance == Stance.PRONE else Stance.PRONE
            _apply_stance()

func _apply_stance() -> void:
    var h := STAND_H
    match stance:
        Stance.CROUCH:
            h = CROUCH_H
        Stance.PRONE:
            h = PRONE_H
    _shape.height = h
    _col.position.y = h * 0.5
    _visual.scale.y = h / STAND_H

func _speed_for(mag: float, aiming: bool) -> float:
    if stance == Stance.CROUCH:
        return CROUCH_SPEED
    if stance == Stance.PRONE:
        return PRONE_SPEED
    if aiming or mag < 0.5:
        return WALK_SPEED
    if mag < 0.95:
        return RUN_SPEED
    return SPRINT_SPEED

func _physics_process(delta: float) -> void:
    var aiming := TouchInput.aim_held
    var look := TouchInput.consume_look()
    var sens := float(SaveData.get_value("look_sens")) * (0.7 if aiming else 1.0)
    yaw -= deg_to_rad(look.x * sens)
    pitch = clampf(pitch - deg_to_rad(look.y * sens), deg_to_rad(-60.0), deg_to_rad(40.0))

    if dropping:
        _drop_camera(delta)
        return

    if Input.is_action_just_pressed("ui_accept"):
        _on_action("jump")

    var inp := TouchInput.move
    if inp == Vector2.ZERO:
        inp = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
    if frozen:
        inp = Vector2.ZERO
    var dir := Basis(Vector3.UP, yaw) * Vector3(inp.x, 0.0, inp.y)
    var speed := _speed_for(inp.length(), aiming)

    if not is_on_floor():
        velocity.y -= _gravity * delta
    var moving := dir.length() > 0.01
    if moving:
        dir = dir.normalized()
        velocity.x = dir.x * speed
        velocity.z = dir.z * speed
    else:
        velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
    move_and_slide()
    _update_anim()

    if aiming:
        _visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, 14.0 * delta)
    elif moving:
        _visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-dir.x, -dir.z), 12.0 * delta)

    var target_h: float = CAM_HEIGHTS[stance]
    _cam_height = lerpf(_cam_height, target_h, 8.0 * delta)
    _pivot.global_position = global_position + Vector3(0.0, _cam_height, 0.0)
    _pivot.rotation = Vector3(pitch, yaw, 0.0)
    _arm.spring_length = lerpf(_arm.spring_length, cam_dist if cam_dist > 0.0 else (2.2 if aiming else 4.0), 10.0 * delta)
    _cam.fov = lerpf(_cam.fov, aim_fov if aiming else 70.0, 10.0 * delta)

func _build_visual() -> void:
    if _try_asset_model():
        return
    _add_part(Vector3(0.5, 0.7, 0.3), Vector3(0.0, 1.15, 0.0), Color("ff9933"))
    _add_part(Vector3(0.28, 0.28, 0.28), Vector3(0.0, 1.64, 0.0), Color("c68642"))
    _add_part(Vector3(0.12, 0.1, 0.1), Vector3(0.0, 1.64, -0.17), Color("ffffff"))
    _add_limb(Vector3(0.2, 0.8, 0.22), Vector3(-0.14, 0.8, 0.0), Color("1a2a6c"))
    _add_limb(Vector3(0.2, 0.8, 0.22), Vector3(0.14, 0.8, 0.0), Color("1a2a6c"))
    _add_limb(Vector3(0.14, 0.6, 0.16), Vector3(-0.36, 1.45, 0.0), Color("138808"))
    _add_limb(Vector3(0.14, 0.6, 0.16), Vector3(0.36, 1.45, 0.0), Color("138808"))

func _add_part(size: Vector3, pos: Vector3, color: Color) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mi.material_override = mat
    mi.position = pos
    _visual.add_child(mi)

func _try_asset_model() -> bool:
    var holder := AssetLib.make_character()
    if holder == null:
        return false
    _visual.add_child(holder)
    _model = holder
    var ap = holder.get_meta("anim", null)
    if ap != null:
        _anim = AnimDriver.new()
        _anim.setup(ap)
    return true

func _update_anim() -> void:
    var hs0 := Vector2(velocity.x, velocity.z).length()
    _footsteps(hs0)
    if _anim == null:
        _animate_limbs(hs0)
        return
    var hs := Vector2(velocity.x, velocity.z).length()
    var kind := "idle"
    if dead_anim:
        kind = "death"
    elif not is_on_floor():
        kind = "jump"
    elif hs > 3.2:
        kind = "run"
    elif hs > 0.5:
        kind = "walk"
    _anim.play(kind)

func _drop_camera(delta: float) -> void:
    _pivot.global_position = global_position + Vector3(0.0, 1.0, 0.0)
    _pivot.rotation = Vector3(pitch, yaw, 0.0)
    _arm.spring_length = lerpf(_arm.spring_length, cam_dist if cam_dist > 0.0 else 4.0, 4.0 * delta)
    _cam.fov = lerpf(_cam.fov, 75.0, 4.0 * delta)

func _add_limb(size: Vector3, hip: Vector3, color: Color) -> void:
    var pivot := Node3D.new()
    pivot.position = hip
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mi.material_override = mat
    mi.position = Vector3(0.0, -size.y * 0.5, 0.0)
    pivot.add_child(mi)
    _visual.add_child(pivot)
    _limbs.append(pivot)

func _animate_limbs(hs: float) -> void:
    if _limbs.size() < 4:
        return
    var dt := get_physics_process_delta_time()
    var amp := clampf(hs / 6.0, 0.0, 1.0)
    _walk_phase += dt * (3.0 + hs * 1.6)
    var sw := sin(_walk_phase) * 0.9 * amp
    if not is_on_floor():
        _limbs[0].rotation.x = -0.7
        _limbs[1].rotation.x = 0.4
        _limbs[2].rotation.x = -0.9
        _limbs[3].rotation.x = -0.4
    else:
        _limbs[0].rotation.x = sw
        _limbs[1].rotation.x = -sw
        _limbs[2].rotation.x = -sw * 0.8
        _limbs[3].rotation.x = sw * 0.3

func _footsteps(speed: float) -> void:
    if not is_on_floor() or speed < 1.0 or stance == Stance.PRONE:
        return
    _step_t -= get_physics_process_delta_time() * speed
    if _step_t <= 0.0:
        _step_t = 2.2
        Sfx.play3d("step", global_position, 0.5, randf_range(0.9, 1.1))
