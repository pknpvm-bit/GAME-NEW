extends RefCounted
## Builds one vertex-coloured low-poly humanoid as a single mesh (1 draw call per bot).

const FACES := [
    [Vector3.BACK, Vector3.RIGHT, Vector3.UP],
    [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
    [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP],
    [Vector3.LEFT, Vector3.BACK, Vector3.UP],
    [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD],
    [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
]

static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
    var h := s * 0.5
    for f in FACES:
        var n: Vector3 = f[0]
        var u: Vector3 = f[1]
        var v: Vector3 = f[2]
        var p0 := c + (n - u - v) * h
        var p1 := c + (n + u - v) * h
        var p2 := c + (n + u + v) * h
        var p3 := c + (n - u + v) * h
        for p in [p0, p2, p1, p0, p3, p2]:
            st.set_normal(n)
            st.set_color(col)
            st.add_vertex(p)

static func build(shirt: Color, pants: Color) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var skin := Color(0.78, 0.58, 0.4)
    _box(st, Vector3(0.0, 1.15, 0.0), Vector3(0.5, 0.7, 0.3), shirt)
    _box(st, Vector3(0.0, 1.64, 0.0), Vector3(0.28, 0.28, 0.28), skin)
    _box(st, Vector3(-0.14, 0.4, 0.0), Vector3(0.2, 0.8, 0.22), pants)
    _box(st, Vector3(0.14, 0.4, 0.0), Vector3(0.2, 0.8, 0.22), pants)
    _box(st, Vector3(-0.36, 1.15, 0.0), Vector3(0.14, 0.6, 0.16), shirt.darkened(0.2))
    _box(st, Vector3(0.36, 1.15, 0.0), Vector3(0.14, 0.6, 0.16), shirt.darkened(0.2))
    # Tactical vest, shoulder pads, helmet, backpack, knee pads and boots.
    _box(st, Vector3(0.0, 1.2, 0.22), Vector3(0.38, 0.5, 0.18), Color(0.25, 0.25, 0.2))
    _box(st, Vector3(0.0, 1.2, 0.325), Vector3(0.24, 0.34, 0.045), Color(0.48, 0.43, 0.29))
    _box(st, Vector3(0.0, 1.2, -0.20), Vector3(0.34, 0.44, 0.18), Color(0.18, 0.2, 0.19))
    _box(st, Vector3(0.0, 1.77, 0.0), Vector3(0.34, 0.18, 0.34), Color(0.16, 0.19, 0.18))
    _box(st, Vector3(-0.39, 1.42, 0.0), Vector3(0.18, 0.18, 0.2), Color(0.38, 0.36, 0.28))
    _box(st, Vector3(0.39, 1.42, 0.0), Vector3(0.18, 0.18, 0.2), Color(0.38, 0.36, 0.28))
    _box(st, Vector3(-0.14, 0.55, 0.12), Vector3(0.21, 0.18, 0.25), Color(0.24, 0.25, 0.22))
    _box(st, Vector3(0.14, 0.55, 0.12), Vector3(0.21, 0.18, 0.25), Color(0.24, 0.25, 0.22))
    _box(st, Vector3(-0.14, 0.08, 0.08), Vector3(0.24, 0.16, 0.38), Color(0.08, 0.09, 0.1))
    _box(st, Vector3(0.14, 0.08, 0.08), Vector3(0.24, 0.16, 0.38), Color(0.08, 0.09, 0.1))
    _box(st, Vector3(0.3, 1.2, -0.35), Vector3(0.07, 0.1, 0.6), Color(0.12, 0.12, 0.14))
    return st.commit()
