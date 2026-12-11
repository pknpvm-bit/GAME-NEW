extends RefCounted
## Chunked terrain mesh (25 chunks, frustum culled), heightmap collision, river water.

const MapData := preload("res://scripts/world/map_data.gd")
const CHUNK := 40

static func _wx(i: int) -> float:
    return float(i - MapData.HALF_CELLS) * MapData.CELL

static func build(parent: Node3D) -> void:
    var n: int = MapData.CELLS + 1
    var hs := PackedFloat32Array()
    hs.resize(n * n)
    for iz in n:
        for ix in n:
            hs[iz * n + ix] = MapData.height_at(_wx(ix), _wx(iz))
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = 0.92
    mat.metallic = 0.0
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    for cz in range(0, MapData.CELLS, CHUNK):
        for cx in range(0, MapData.CELLS, CHUNK):
            var mi := MeshInstance3D.new()
            mi.mesh = _chunk(hs, n, cx, cz)
            mi.material_override = mat
            mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            parent.add_child(mi)
    var body := StaticBody3D.new()
    var cs := CollisionShape3D.new()
    var shape := HeightMapShape3D.new()
    shape.map_width = n
    shape.map_depth = n
    shape.map_data = hs
    cs.shape = shape
    cs.scale = Vector3(MapData.CELL, 1.0, MapData.CELL)
    body.add_child(cs)
    parent.add_child(body)
    _water(parent)

static func _chunk(hs: PackedFloat32Array, n: int, cx0: int, cz0: int) -> ArrayMesh:
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    var cols := PackedColorArray()
    var idx := PackedInt32Array()
    var m := CHUNK + 1
    for z in m:
        for x in m:
            var ix := cx0 + x
            var iz := cz0 + z
            var h := hs[iz * n + ix]
            var hl := hs[iz * n + maxi(ix - 1, 0)]
            var hr := hs[iz * n + mini(ix + 1, n - 1)]
            var hu := hs[maxi(iz - 1, 0) * n + ix]
            var hd := hs[mini(iz + 1, n - 1) * n + ix]
            var nv := Vector3(hl - hr, 2.0 * MapData.CELL, hu - hd).normalized()
            verts.append(Vector3(_wx(ix), h, _wx(iz)))
            norms.append(nv)
            cols.append(MapData.biome_color(_wx(ix), _wx(iz), h, 1.0 - nv.y))
    for z in CHUNK:
        for x in CHUNK:
            var a := z * m + x
            var b := a + 1
            var c := a + m
            var d := c + 1
            idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_NORMAL] = norms
    arrays[Mesh.ARRAY_COLOR] = cols
    arrays[Mesh.ARRAY_INDEX] = idx
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    return mesh

static func _water(parent: Node3D) -> void:
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    var z := -MapData.HALF
    while z <= MapData.HALF + 0.1:
        var rx := MapData.river_x(z)
        verts.append(Vector3(rx - 45.0, MapData.WATER_LEVEL, z))
        verts.append(Vector3(rx + 45.0, MapData.WATER_LEVEL, z))
        norms.append(Vector3.UP)
        norms.append(Vector3.UP)
        z += 20.0
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_NORMAL] = norms
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.12, 0.38, 0.6, 0.72)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.roughness = 0.15
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)
