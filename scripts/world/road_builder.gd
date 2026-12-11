extends RefCounted
## Road ribbons following the terrain, with concrete bridges (slab + piers + collision)
## wherever a road crosses the river valley.

const MapData := preload("res://scripts/world/map_data.gd")

static func build(ctx, parent: Node3D) -> void:
    var verts: Array = []
    var norms: Array = []
    var cols: Array = []
    var idx: Array = []
    for rd in MapData.roads():
        _road(ctx, rd, verts, norms, cols, idx)
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(verts)
    arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(norms)
    arrays[Mesh.ARRAY_COLOR] = PackedColorArray(cols)
    arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(idx)
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = 1.0
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)

static func _tri(verts: Array, idx: Array, a: int, b: int, c: int) -> void:
    var nrm: Vector3 = (verts[b] - verts[a]).cross(verts[c] - verts[a])
    if nrm.y > 0.0:
        idx.append_array([a, c, b])
    else:
        idx.append_array([a, b, c])

static func _road(ctx, rd: Dictionary, verts: Array, norms: Array, cols: Array, idx: Array) -> void:
    var pts: PackedVector2Array = rd["baked"]
    var n := pts.size()
    if n < 2:
        return
    var width: float = rd["w"]
    var hw := width * 0.5
    var col: Color = rd["col"]
    var hc: Array = []
    var valley: Array = []
    for i in n:
        hc.append(MapData.height_at(pts[i].x, pts[i].y) + 0.18)
        valley.append(absf(pts[i].x - MapData.river_x(pts[i].y)) < 62.0)
    var deck: Array = hc.duplicate()
    var runs: Array = []
    var i := 0
    while i < n:
        if valley[i]:
            var s := i
            while i < n and valley[i]:
                i += 1
            var e := i - 1
            var ha: float = hc[maxi(s - 1, 0)]
            var hb: float = hc[mini(e + 1, n - 1)]
            for k in range(s, e + 1):
                deck[k] = lerpf(ha, hb, float(k - s + 1) / float(e - s + 2))
            runs.append(Vector2i(s, e))
        else:
            i += 1
    # ribbon
    var base := verts.size()
    for j in n:
        var dir := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized()
        var perp := Vector2(-dir.y, dir.x) * hw
        for si in 2:
            var sgn := 1.0 - 2.0 * float(si)
            var q := pts[j] + perp * sgn
            var h: float = hc[j]
            if valley[j]:
                h = deck[j]
            else:
                h = MapData.height_at(q.x, q.y) + 0.18
            verts.append(Vector3(q.x, h, q.y))
            norms.append(Vector3.UP)
            cols.append(col)
    for j in n - 1:
        var l0 := base + j * 2
        _tri(verts, idx, l0, l0 + 1, l0 + 2)
        _tri(verts, idx, l0 + 1, l0 + 3, l0 + 2)
    # bridges
    var concrete := Color(0.55, 0.55, 0.56)
    for rn in runs:
        var s0: int = rn.x
        var e0: int = rn.y
        for k in range(maxi(s0 - 1, 0), mini(e0 + 1, n - 1)):
            var pa := Vector3(pts[k].x, deck[k], pts[k].y)
            var pb := Vector3(pts[k + 1].x, deck[k + 1], pts[k + 1].y)
            var seg := pb - pa
            var seg_len := seg.length()
            if seg_len < 0.1:
                continue
            var bs := Basis.looking_at(seg.normalized(), Vector3.UP)
            var mid := (pa + pb) * 0.5
            ctx.box(Transform3D(bs, mid - Vector3(0, 0.4, 0)), Vector3(width + 1.0, 0.8, seg_len + 0.3), concrete)
            if (k - s0) % 3 == 1:
                var ground := MapData.height_at(mid.x, mid.z)
                if ground < mid.y - 2.5:
                    var top: float = mid.y - 0.8
                    var bottom: float = MapData.RIVER_BED - 0.5
                    ctx.box(Transform3D(bs, Vector3(mid.x, (top + bottom) * 0.5, mid.z)), Vector3(2.4, top - bottom, width * 0.6), Color(0.5, 0.5, 0.5))
