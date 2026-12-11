extends Node3D
## One static physics body holding thousands of box shapes, created directly on the
## PhysicsServer (no per-shape nodes). Used for buildings, trees, rocks, vehicles, bridges.

var _body: RID
var _shapes := {}

func _enter_tree() -> void:
    _body = PhysicsServer3D.body_create()
    PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_STATIC)
    PhysicsServer3D.body_set_space(_body, get_world_3d().space)
    PhysicsServer3D.body_set_collision_layer(_body, 1)
    PhysicsServer3D.body_set_collision_mask(_body, 1)

func _exit_tree() -> void:
    for k in _shapes:
        PhysicsServer3D.free_rid(_shapes[k])
    _shapes.clear()
    if _body.is_valid():
        PhysicsServer3D.free_rid(_body)

func add_box(t: Transform3D, size: Vector3) -> void:
    var shape: RID
    if _shapes.has(size):
        shape = _shapes[size]
    else:
        shape = PhysicsServer3D.box_shape_create()
        PhysicsServer3D.shape_set_data(shape, size * 0.5)
        _shapes[size] = shape
    PhysicsServer3D.body_add_shape(_body, shape, t)
