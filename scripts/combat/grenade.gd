extends Node3D
## Thrown "Agni" grenade: simple ballistic flight with bounces, 3 s fuse, radial damage.

var vel := Vector3.ZERO
var thrower
var fuse := 3.0
var radius := 8.0
var damage := 120.0
var _done := false

func _ready() -> void:
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.1
    sm.height = 0.2
    mi.mesh = sm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.2, 0.35, 0.18)
    mi.material_override = m
    add_child(mi)

func _physics_process(delta: float) -> void:
    if _done:
        return
    fuse -= delta
    if fuse <= 0.0:
        _explode()
        return
    vel.y -= 9.8 * delta
    var from := global_position
    var to := from + vel * delta
    var q := PhysicsRayQueryParameters3D.create(from, to, 1)
    var r := get_world_3d().direct_space_state.intersect_ray(q)
    if r.is_empty():
        global_position = to
    else:
        var n: Vector3 = r["normal"]
        var p: Vector3 = r["position"]
        global_position = p + n * 0.1
        vel = vel.bounce(n) * 0.45
        if vel.length() < 1.2:
            vel = Vector3.ZERO

func _explode() -> void:
    _done = true
    Sfx.play3d("explosion", global_position, 1.5)
    for node in get_tree().get_nodes_in_group("damageable"):
        var n3 := node as Node3D
        if n3 == null:
            continue
        var d := n3.global_position.distance_to(global_position)
        if d < radius:
            node.take_damage(damage * (1.0 - d / radius), thrower)
    for c in get_children():
        c.queue_free()
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 1.0
    sm.height = 2.0
    sm.radial_segments = 12
    sm.rings = 6
    mi.mesh = sm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(1.0, 0.55, 0.1, 0.8)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mi.material_override = m
    add_child(mi)
    var tw := create_tween()
    tw.tween_property(mi, "scale", Vector3.ONE * radius * 0.7, 0.25)
    tw.tween_callback(queue_free)
