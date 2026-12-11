extends Node3D
## Shooting-range dummy with body + head hit zones. Same damage contract AI will use in Phase 5:
## group "damageable", take_damage(amount, src) -> bool (true if this hit killed it).

const HitboxScript := preload("res://scripts/combat/hitbox.gd")

var health := 100.0
var moving := false
var _origin := Vector3.ZERO
var _t := 0.0
var _dead_t := 0.0
var _label: Label3D
var _label_t := 0.0
var _mat: StandardMaterial3D
var _boxes: Array = []

func _ready() -> void:
    add_to_group("damageable")
    _origin = position
    _mat = StandardMaterial3D.new()
    _mat.albedo_color = Color(0.8, 0.15, 0.1)
    _part(Vector3(0.6, 0.9, 0.3), Vector3(0.0, 1.0, 0.0), _mat)
    var legs := StandardMaterial3D.new()
    legs.albedo_color = Color(0.2, 0.2, 0.25)
    _part(Vector3(0.5, 0.6, 0.25), Vector3(0.0, 0.3, 0.0), legs)
    var head := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.17
    sm.height = 0.34
    head.mesh = sm
    var hm := StandardMaterial3D.new()
    hm.albedo_color = Color(0.85, 0.65, 0.45)
    head.material_override = hm
    head.position = Vector3(0.0, 1.65, 0.0)
    add_child(head)
    _hitbox(Vector3(0.6, 1.5, 0.35), Vector3(0.0, 0.75, 0.0), 1.0, false)
    _hitbox(Vector3(0.34, 0.34, 0.34), Vector3(0.0, 1.65, 0.0), 2.0, true)
    _label = Label3D.new()
    _label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    _label.pixel_size = 0.008
    _label.font_size = 48
    _label.no_depth_test = true
    _label.position = Vector3(0.0, 2.3, 0.0)
    _label.visible = false
    add_child(_label)

func _part(size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = mat
    mi.position = pos
    add_child(mi)

func _hitbox(size: Vector3, pos: Vector3, mult: float, head: bool) -> void:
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
    add_child(hb)
    _boxes.append(hb)

func take_damage(amount: float, _src = null) -> bool:
    if _dead_t > 0.0:
        return false
    health -= amount
    _label.text = "%d" % int(round(amount))
    _label.visible = true
    _label_t = 0.8
    _mat.albedo_color = Color(1.0, 1.0, 1.0)
    if health <= 0.0:
        _dead_t = 3.0
        rotation_degrees.x = -90.0
        for hb in _boxes:
            hb.collision_layer = 0
        return true
    return false

func _process(delta: float) -> void:
    _t += delta
    if _label_t > 0.0:
        _label_t -= delta
        if _label_t <= 0.0:
            _label.visible = false
    _mat.albedo_color = _mat.albedo_color.lerp(Color(0.8, 0.15, 0.1), delta * 8.0)
    if _dead_t > 0.0:
        _dead_t -= delta
        if _dead_t <= 0.0:
            health = 100.0
            rotation_degrees.x = 0.0
            for hb in _boxes:
                hb.collision_layer = 2
        return
    if moving:
        position.x = _origin.x + sin(_t * 0.8) * 6.0
