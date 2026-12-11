extends Node3D
## Pooled bullet tracers and impact sparks (object pooling, no per-shot allocation).

const POOL := 24
var _tracers: Array = []
var _tracer_t: Array = []
var _impacts: Array = []
var _impact_t: Array = []
var _ti := 0
var _ii := 0

func _ready() -> void:
    var tm := StandardMaterial3D.new()
    tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tm.albedo_color = Color(1.0, 0.9, 0.4)
    var tb := BoxMesh.new()
    tb.size = Vector3(0.03, 0.03, 1.0)
    var sm := SphereMesh.new()
    sm.radius = 0.1
    sm.height = 0.2
    sm.radial_segments = 6
    sm.rings = 3
    for i in POOL:
        var mi := MeshInstance3D.new()
        mi.mesh = tb
        mi.material_override = tm
        mi.visible = false
        mi.top_level = true
        add_child(mi)
        _tracers.append(mi)
        _tracer_t.append(0.0)
        var ip := MeshInstance3D.new()
        ip.mesh = sm
        var im := StandardMaterial3D.new()
        im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        ip.material_override = im
        ip.visible = false
        ip.top_level = true
        add_child(ip)
        _impacts.append(ip)
        _impact_t.append(0.0)

func tracer(from: Vector3, to: Vector3) -> void:
    var d := to - from
    var l := d.length()
    if l < 0.2:
        return
    var dn := d / l
    var up := Vector3.UP if absf(dn.y) < 0.95 else Vector3.RIGHT
    var b := Basis.looking_at(dn, up)
    var mi: MeshInstance3D = _tracers[_ti]
    mi.global_transform = Transform3D(b * Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, l)), (from + to) * 0.5)
    mi.visible = true
    _tracer_t[_ti] = 0.06
    _ti = (_ti + 1) % POOL

func impact(pos: Vector3, color: Color) -> void:
    var mi: MeshInstance3D = _impacts[_ii]
    (mi.material_override as StandardMaterial3D).albedo_color = color
    mi.global_position = pos
    mi.visible = true
    _impact_t[_ii] = 0.12
    _ii = (_ii + 1) % POOL

var _flashes: Array = []
var _flash_t: Array = []
var _fi := 0

func _init_flash() -> void:
    var sm := SphereMesh.new()
    sm.radius = 0.12
    sm.height = 0.24
    sm.radial_segments = 6
    sm.rings = 3
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(1.0, 0.85, 0.4)
    for i in 8:
        var mi := MeshInstance3D.new()
        mi.mesh = sm
        mi.material_override = m
        mi.visible = false
        mi.top_level = true
        add_child(mi)
        _flashes.append(mi)
        _flash_t.append(0.0)

func flash(pos: Vector3) -> void:
    if _flashes.is_empty():
        _init_flash()
    var mi: MeshInstance3D = _flashes[_fi]
    mi.global_position = pos
    mi.visible = true
    _flash_t[_fi] = 0.05
    _fi = (_fi + 1) % _flashes.size()

func _process(delta: float) -> void:
    for i in _flashes.size():
        if _flash_t[i] > 0.0:
            _flash_t[i] -= delta
            if _flash_t[i] <= 0.0:
                (_flashes[i] as MeshInstance3D).visible = false
    for i in POOL:
        if _tracer_t[i] > 0.0:
            _tracer_t[i] -= delta
            if _tracer_t[i] <= 0.0:
                (_tracers[i] as MeshInstance3D).visible = false
        if _impact_t[i] > 0.0:
            _impact_t[i] -= delta
            if _impact_t[i] <= 0.0:
                (_impacts[i] as MeshInstance3D).visible = false
