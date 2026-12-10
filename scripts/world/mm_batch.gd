extends RefCounted
## Chunked MultiMesh batch: thousands of props in a few draw calls, culled per chunk.

var mesh: Mesh
var chunk := 400.0
var range_end := 0.0
var shadows := true
var use_override := true
var use_colors := true
var _data := {}

func _init(m: Mesh, chunk_size: float = 400.0) -> void:
    mesh = m
    chunk = chunk_size

func add(t: Transform3D, c: Color) -> void:
    var k := Vector2i(floori(t.origin.x / chunk), floori(t.origin.z / chunk))
    if not _data.has(k):
        _data[k] = {"t": [], "c": []}
    var e: Dictionary = _data[k]
    e["t"].append(t)
    e["c"].append(c)

func build(parent: Node) -> void:
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = 0.9
    for k in _data:
        var e: Dictionary = _data[k]
        var ts: Array = e["t"]
        var cs: Array = e["c"]
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = use_colors
        mm.mesh = mesh
        mm.instance_count = ts.size()
        for i in ts.size():
            mm.set_instance_transform(i, ts[i])
            if use_colors:
                mm.set_instance_color(i, cs[i])
        var mi := MultiMeshInstance3D.new()
        mi.multimesh = mm
        if use_override:
            mi.material_override = mat
        mi.visibility_range_end = range_end
        if range_end > 0.0:
            mi.set_meta("base_range", range_end)
            mi.add_to_group("lod_range")
        if shadows:
            mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        else:
            mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(mi)
    _data.clear()
