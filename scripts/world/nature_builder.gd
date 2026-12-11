extends RefCounted
## Trees, rocks, cacti and parked vehicles.

const MapData := preload("res://scripts/world/map_data.gd")

static func build_all(ctx) -> void:
    _forest(ctx, "forest_a", 900)
    _forest(ctx, "forest_b", 550)
    _open_trees(ctx)
    _rocks(ctx)
    _river_rocks(ctx)
    _desert(ctx)
    _vehicles(ctx)

static func _tree_ok(x: float, z: float) -> bool:
    if MapData.is_urban(x, z):
        return false
    if MapData.near_road(x, z, 5.0):
        return false
    return absf(x - MapData.river_x(z)) > 55.0

static func tree(ctx, x: float, z: float, s: float, conifer: bool) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var pos := Vector3(x, MapData.height_at(x, z), z)
    var used: bool = ctx.asset_prop("trees", pos, rng.randf() * TAU, s, 9.0)
    if not used:
        var sb := Basis(Vector3(s, 0, 0), Vector3(0, s, 0), Vector3(0, 0, s))
        ctx.trunks.add(Transform3D(sb, pos + Vector3(0, 1.5 * s, 0)), Color(0.36 + rng.randf() * 0.1, 0.24, 0.14))
        var green := Color(0.14 + rng.randf() * 0.1, 0.34 + rng.randf() * 0.16, 0.14)
        if conifer:
            ctx.cones.add(Transform3D(sb, pos + Vector3(0, 4.75 * s, 0)), green)
        else:
            ctx.rounds.add(Transform3D(sb, pos + Vector3(0, 3.9 * s, 0)), green.lightened(0.1))
    ctx.collider.add_box(Transform3D(Basis.IDENTITY, pos + Vector3(0, 2.0, 0)), Vector3(0.6, 4.0, 0.6))

static func _forest(ctx, key: String, count: int) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var zn: Dictionary = MapData.zone_data(key)
    var c: Vector2 = zn["c"]
    var r: float = zn["r"]
    for i in count:
        var a := rng.randf() * TAU
        var d := r * sqrt(rng.randf())
        var p := c + Vector2(cos(a), sin(a)) * d
        if _tree_ok(p.x, p.y):
            tree(ctx, p.x, p.y, rng.randf_range(0.8, 1.5), rng.randf() < 0.8)

static func _open_trees(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var placed := 0
    var tries := 0
    while placed < 350 and tries < 2500:
        tries += 1
        var x := rng.randf_range(-720.0, 720.0)
        var z := rng.randf_range(-720.0, 720.0)
        var zn := MapData.zone_at(x, z)
        if (zn == "open" or zn == "village") and _tree_ok(x, z) and rng.randf() < 0.55:
            tree(ctx, x, z, rng.randf_range(0.9, 1.4), false)
            placed += 1

static func rock(ctx, x: float, z: float) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var sx := rng.randf_range(1.5, 4.5)
    var sy := rng.randf_range(1.0, 3.0)
    var sz := rng.randf_range(1.5, 4.5)
    var pos := Vector3(x, MapData.height_at(x, z) + sy * 0.15, z)
    var yaw := rng.randf() * TAU
    var b := Basis(Vector3.UP, yaw)
    var g := 0.4 + rng.randf() * 0.15
    if not ctx.asset_prop("rocks", pos, yaw, maxf(sx, sz) * 0.5, 2.0):
        ctx.rocks.add(Transform3D(b * Basis(Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)), pos), Color(g, g * 0.97, g * 0.92))
    ctx.collider.add_box(Transform3D(b, pos), Vector3(sx * 0.8, sy * 0.8, sz * 0.8))
    ctx.add_cover(pos)

static func _rocks(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var placed := 0
    var tries := 0
    while placed < 240 and tries < 3000:
        tries += 1
        var x := rng.randf_range(-720.0, 720.0)
        var z := rng.randf_range(-720.0, 720.0)
        if MapData.is_urban(x, z) or MapData.near_road(x, z, 5.0):
            continue
        var h := MapData.height_at(x, z)
        if h < -0.3 or h > 30.0:
            continue
        rock(ctx, x, z)
        placed += 1

static func _river_rocks(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    for i in 70:
        var z := rng.randf_range(-700.0, 700.0)
        var side := 1.0 if rng.randf() < 0.5 else -1.0
        var x := MapData.river_x(z) + side * rng.randf_range(38.0, 56.0)
        if not MapData.near_road(x, z, 8.0):
            rock(ctx, x, z)

static func _desert(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var zn: Dictionary = MapData.zone_data("desert")
    var c: Vector2 = zn["c"]
    var r: float = zn["r"]
    for i in 90:
        var a := rng.randf() * TAU
        var d := r * sqrt(rng.randf())
        var p := c + Vector2(cos(a), sin(a)) * d
        if not MapData.near_road(p.x, p.y, 5.0):
            rock(ctx, p.x, p.y)
    for i in 150:
        var a2 := rng.randf() * TAU
        var d2 := r * sqrt(rng.randf())
        var q := c + Vector2(cos(a2), sin(a2)) * d2
        if MapData.near_road(q.x, q.y, 5.0) or absf(q.x - MapData.river_x(q.y)) < 60.0:
            continue
        var s := rng.randf_range(0.8, 1.6)
        var pos := Vector3(q.x, MapData.height_at(q.x, q.y), q.y)
        ctx.cacti.add(Transform3D(Basis(Vector3(s, 0, 0), Vector3(0, s, 0), Vector3(0, 0, s)), pos + Vector3(0, 1.3 * s, 0)), Color(0.2, 0.5 + rng.randf() * 0.1, 0.25))

static func _wheels(ctx, pos: Vector3, b: Basis, xoff: float, zs: Array) -> void:
    var wb := b * Basis(Vector3(0, 0, 1), PI * 0.5)
    for zz in zs:
        var zf: float = zz
        for sg in 2:
            var x := xoff * (1.0 - 2.0 * float(sg))
            ctx.cyl_t(Transform3D(wb, pos + b * Vector3(x, 0.4, zf)), Vector3(0.8, 0.3, 0.8), Color(0.07, 0.07, 0.08))

## Static (non-drivable) vehicle. Forward is local -Z.
static func _vehicle_procedural(ctx, pos: Vector3, yaw: float, kind: String, color: Color) -> void:
    var b := Basis(Vector3.UP, yaw)
    var size := Vector3(1.9, 1.8, 4.2)
    match kind:
        "car":
            ctx.part(pos, b, Vector3(0, 0.75, 0), Vector3(1.9, 0.8, 4.2), color, false)
            ctx.part(pos, b, Vector3(0, 1.4, 0.2), Vector3(1.7, 0.7, 2.2), color.darkened(0.25), false)
            _wheels(ctx, pos, b, 0.95, [-1.3, 1.3])
        "truck":
            size = Vector3(2.4, 3.0, 7.5)
            ctx.part(pos, b, Vector3(0, 1.2, -2.9), Vector3(2.3, 2.1, 1.8), color, false)
            ctx.part(pos, b, Vector3(0, 1.6, 0.9), Vector3(2.4, 2.6, 5.6), color.lightened(0.15), false)
            _wheels(ctx, pos, b, 1.1, [-2.6, 0.0, 2.4])
        "bus":
            size = Vector3(2.6, 3.2, 11.0)
            ctx.part(pos, b, Vector3(0, 1.8, 0), Vector3(2.6, 2.8, 11.0), color, false)
            ctx.part(pos, b, Vector3(0, 2.2, 0), Vector3(2.66, 0.8, 9.6), Color(0.1, 0.15, 0.2), false)
            _wheels(ctx, pos, b, 1.15, [-3.8, 3.8])
    ctx.collider.add_box(Transform3D(b, pos + b * Vector3(0, size.y * 0.5, 0)), size)
    ctx.add_cover(pos)

static func _vehicles(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var roads := MapData.roads()
    var placed := 0
    var tries := 0
    while placed < 40 and tries < 300:
        tries += 1
        var rd: Dictionary = roads[rng.randi() % roads.size()]
        var pts: PackedVector2Array = rd["baked"]
        if pts.size() < 8:
            continue
        var k := rng.randi_range(3, pts.size() - 4)
        var p := pts[k]
        if absf(p.x - MapData.river_x(p.y)) < 70.0:
            continue
        var dir := (pts[k + 1] - pts[k - 1]).normalized()
        var perp := Vector2(-dir.y, dir.x)
        var q := p + perp * rng.randf_range(-2.0, 2.0)
        var yaw := atan2(-dir.x, -dir.y)
        var kinds := ["car", "car", "car", "truck", "bus"]
        var kind: String = kinds[rng.randi() % kinds.size()]
        var col := Color.from_hsv(rng.randf(), 0.6, 0.75)
        vehicle(ctx, Vector3(q.x, MapData.height_at(q.x, q.y), q.y), yaw, kind, col)
        placed += 1

## Parked vehicle: uses an imported model when available, otherwise built-in boxes.
static func vehicle(ctx, pos: Vector3, yaw: float, kind: String, color: Color) -> void:
    var mul := 1.0
    var size := Vector3(1.9, 1.8, 4.2)
    if kind == "truck":
        mul = 1.6
        size = Vector3(2.4, 3.0, 7.5)
    elif kind == "bus":
        mul = 2.5
        size = Vector3(2.6, 3.2, 11.0)
    if ctx.asset_count("vehicles") > 0 and ctx.asset_prop("vehicles", pos, yaw, mul, 4.4, "length"):
        var b := Basis(Vector3.UP, yaw)
        ctx.collider.add_box(Transform3D(b, pos + b * Vector3(0, size.y * 0.5, 0)), size)
        ctx.add_cover(pos)
        return
    _vehicle_procedural(ctx, pos, yaw, kind, color)
