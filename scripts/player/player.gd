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
var dead := false
var skill := 1.0
var squad = null
var team := -1
var squad_role := "leader"
var sep_t := 0.0
var cam_dist := 0.0
var _step_t := 0.0
var _limbs: Array = []
var _walk_phase := 0.0
var _idle_phase := 0.0
var _weapon_mount: Node3D
var _weapon_skeleton: Skeleton3D
var _weapon_bone := ""
var _last_weapon_key := ""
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
    floor_snap_length = 0.55
    floor_max_angle = deg_to_rad(52.0)
    safe_margin = 0.04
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
    var before_step := global_transform
    var horizontal_step := Vector3(velocity.x * delta, 0.0, velocity.z * delta)
    move_and_slide()
    if is_on_floor() and horizontal_step.length() > 0.02:
        var blocked_by_wall := false
        for ci in get_slide_collision_count():
            if get_slide_collision(ci).get_normal().y < 0.45:
                blocked_by_wall = true
                break
        if blocked_by_wall:
            var step_up := Vector3.UP * 0.42
            var space := get_world_3d().direct_space_state
            var up_q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.1, 0.0), global_position + Vector3(0.0, 0.55, 0.0), 1)
            var overhead := space.intersect_ray(up_q)
            if overhead.is_empty():
                var raised := before_step
                raised.origin += step_up
                if not test_move(raised, horizontal_step):
                    var raised_forward := raised
                    raised_forward.origin += horizontal_step
                    var down_q := PhysicsRayQueryParameters3D.create(raised_forward.origin + Vector3(0.0, 0.1, 0.0), raised_forward.origin + Vector3(0.0, -0.65, 0.0), 1)
                    var floor_hit := space.intersect_ray(down_q)
                    if not floor_hit.is_empty():
                        global_position = floor_hit.position + Vector3(0.0, 0.03, 0.0)
                        velocity.y = 0.0
    _update_anim()
    _update_procedural_pose(delta, inp.length(), aiming)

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
    var operator_colors := [
        [Color("ff9933"), Color("138808"), Color("1a2a6c")],
        [Color("b89a65"), Color("d5c39a"), Color("55432d")],
        [Color("202936"), Color("46515f"), Color("111820")],
        [Color("344b32"), Color("68744a"), Color("263527")],
        [Color("263c55"), Color("71879b"), Color("172b40")],
        [Color("7a2630"), Color("c18a62"), Color("321d25")]
    ]
    var palette: Array = operator_colors[int(SaveData.data.get("operator", 0)) % operator_colors.size()]
    _add_part(Vector3(0.5, 0.7, 0.3), Vector3(0.0, 1.15, 0.0), palette[0])
    _add_part(Vector3(0.28, 0.28, 0.28), Vector3(0.0, 1.64, 0.0), Color("c68642"))
    _add_part(Vector3(0.34, 0.16, 0.34), Vector3(0.0, 1.78, 0.0), Color("202a2a"))
    _add_part(Vector3(0.4, 0.48, 0.2), Vector3(0.0, 1.18, -0.2), Color("26302b"))
    _add_part(Vector3(0.4, 0.48, 0.12), Vector3(0.0, 1.18, 0.22), Color("8a7852"))
    _add_part(Vector3(0.18, 0.18, 0.2), Vector3(-0.39, 1.42, 0.0), Color("6d654c"))
    _add_part(Vector3(0.18, 0.18, 0.2), Vector3(0.39, 1.42, 0.0), Color("6d654c"))
    _add_part(Vector3(0.22, 0.18, 0.24), Vector3(-0.14, 0.58, 0.12), Color("353a32"))
    _add_part(Vector3(0.22, 0.18, 0.24), Vector3(0.14, 0.58, 0.12), Color("353a32"))
    _add_part(Vector3(0.12, 0.1, 0.1), Vector3(0.0, 1.64, -0.17), Color("ffffff"))
    _add_limb(Vector3(0.2, 0.8, 0.22), Vector3(-0.14, 0.8, 0.0), palette[2])
    _add_limb(Vector3(0.2, 0.8, 0.22), Vector3(0.14, 0.8, 0.0), palette[2])
    _add_limb(Vector3(0.14, 0.6, 0.16), Vector3(-0.36, 1.45, 0.0), palette[1])
    _add_limb(Vector3(0.14, 0.6, 0.16), Vector3(0.36, 1.45, 0.0), palette[1])
    # Extra silhouette details: radio, chest pouches, belt, gloves and knee straps.
    _add_part(Vector3(0.12, 0.22, 0.1), Vector3(-0.31, 1.3, -0.17), Color("20272b"))
    _add_part(Vector3(0.12, 0.12, 0.1), Vector3(-0.12, 1.08, 0.34), Color("b7a16a"))
    _add_part(Vector3(0.12, 0.12, 0.1), Vector3(0.12, 1.08, 0.34), Color("b7a16a"))
    _add_part(Vector3(0.44, 0.1, 0.28), Vector3(0.0, 0.78, 0.0), Color("171c20"))
    _add_part(Vector3(0.36, 0.045, 0.31), Vector3(0.0, 1.88, 0.0), Color("343d3c"))
    _weapon_mount = Node3D.new()
    _weapon_mount.position = Vector3(0.38, 1.24, 0.28)
    _weapon_mount.rotation = Vector3(deg_to_rad(-4), deg_to_rad(8), deg_to_rad(-8))
    _visual.add_child(_weapon_mount)
    _build_placeholder_weapon()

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
    _weapon_mount = _make_rig_weapon_mount(holder)
    _build_placeholder_weapon()
    var ap = holder.get_meta("anim", null)
    if ap != null:
        _anim = AnimDriver.new()
        _anim.setup(ap)
    return true


func _make_rig_weapon_mount(holder: Node3D) -> Node3D:
    # Prefer the imported rig's right-hand bone; fallback is a shoulder-level mount.
    for node in holder.find_children("*", "Skeleton3D", true, false):
        var sk := node as Skeleton3D
        for i in sk.get_bone_count():
            var bone := sk.get_bone_name(i).to_lower()
            if bone in ["hand_r", "right hand", "mixamorig:righthand", "righthand", "hand.r"] or (bone.contains("hand") and (bone.contains("right") or bone.ends_with("_r"))):
                var attachment := BoneAttachment3D.new()
                attachment.bone_name = sk.get_bone_name(i)
                attachment.name = "WeaponRightHandAttachment"
                sk.add_child(attachment)
                _weapon_skeleton = sk
                _weapon_bone = attachment.bone_name
                attachment.position = Vector3(0.02, -0.025, -0.06)
                attachment.rotation = Vector3(deg_to_rad(90), 0.0, deg_to_rad(90))
                return attachment
    var fallback := Node3D.new()
    fallback.position = Vector3(0.34, 1.22, 0.28)
    fallback.rotation = Vector3(deg_to_rad(-4), deg_to_rad(8), deg_to_rad(-8))
    _visual.add_child(fallback)
    return fallback

func set_weapon_visual(weapon_type: String) -> void:
    if _weapon_mount == null:
        return
    for child in _weapon_mount.get_children():
        child.queue_free()
    var model := AssetLib.make_weapon(weapon_type)
    if model != null:
        _weapon_mount.add_child(model)
    else:
        _build_placeholder_weapon()

func _build_placeholder_weapon() -> void:
    if _weapon_mount == null: return
    for c in _weapon_mount.get_children(): c.queue_free()
    var body := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(0.10, 0.12, 0.62)
    body.mesh = box
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("20252a")
    mat.metallic = 0.55
    body.material_override = mat
    _weapon_mount.add_child(body)
    var grip := MeshInstance3D.new()
    var gm := BoxMesh.new()
    gm.size = Vector3(0.09, 0.22, 0.12)
    grip.mesh = gm
    grip.position = Vector3(0, -0.14, 0.12)
    grip.rotation.x = deg_to_rad(-18)
    grip.material_override = mat
    _weapon_mount.add_child(grip)
    var sight := MeshInstance3D.new()
    var sm := BoxMesh.new()
    sm.size = Vector3(0.06, 0.07, 0.14)
    sight.mesh = sm
    sight.position.y = 0.09
    sight.material_override = mat
    _weapon_mount.add_child(sight)

func _update_procedural_pose(delta: float, move_amount: float, aiming: bool) -> void:
    _idle_phase += delta
    if _model != null:
        return
    var speed := Vector2(velocity.x, velocity.z).length()
    var moving := speed > 0.35 and is_on_floor()
    var phase := _walk_phase
    var blend := clampf(speed / SPRINT_SPEED, 0.0, 1.0)
    _visual.position.y = lerpf(_visual.position.y, (0.025 * sin(_idle_phase * 2.0) if not moving else absf(sin(phase * 2.0)) * 0.045 * blend), 9.0 * delta)
    if _limbs.size() >= 4:
        var arm_pose := -0.55 if aiming else 0.0
        _limbs[2].rotation.z = lerpf(_limbs[2].rotation.z, -0.08 + arm_pose, 8.0 * delta)
        _limbs[3].rotation.z = lerpf(_limbs[3].rotation.z, 0.08 + arm_pose, 8.0 * delta)
        if moving:
            _limbs[2].rotation.x = lerpf(_limbs[2].rotation.x, -sin(phase) * 0.38, 10.0 * delta)
            _limbs[3].rotation.x = lerpf(_limbs[3].rotation.x, sin(phase) * 0.38, 10.0 * delta)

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
