extends RefCounted
## Builds every named area of the map: city, residential, village, military base,
## railway station, industrial zone, desert ruins, forest cabins, barns and ruins in open land.

const MapData := preload("res://scripts/world/map_data.gd")
const BB := preload("res://scripts/world/building_builder.gd")
const NatureBuilder := preload("res://scripts/world/nature_builder.gd")

const BARRACKS := [Vector2(-55, -65), Vector2(-55, -38), Vector2(-55, -13), Vector2(55, -65), Vector2(55, -38), Vector2(55, -13)]
const VILLAGE_WALLS := [Color("b08d57"), Color("c9a66b"), Color("a9744f"), Color("d9c7a0")]
const VILLAGE_ROOFS := [Color("6b4a2b"), Color("8a5a2b"), Color("7a3b2e")]
const HOUSE_WALLS := [Color("efe6d2"), Color("d9e4ea"), Color("f0d9b5"), Color("e6c9c9"), Color("cfe0c3")]
const HOUSE_ROOFS := [Color("a14a3a"), Color("5b5f66"), Color("7a4a2a")]
const TOWER_COLORS := [Color("8a98a8"), Color("b9b4a8"), Color("6f8396"), Color("a58f7d"), Color("c8ccd0")]

static func build_all(ctx) -> void:
    city(ctx)
    residential(ctx)
    village(ctx)
    military(ctx)
    station(ctx)
    industrial(ctx)
    desert_huts(ctx)
    forest_cabins(ctx)
    open_land(ctx)

static func find_site(ctx, center: Vector2, radius: float, w: float, d: float, tries: int = 60) -> Vector2:
    var rng: RandomNumberGenerator = ctx.rng
    for i in tries:
        var a := rng.randf() * TAU
        var r := radius * sqrt(rng.randf())
        var p := center + Vector2(cos(a), sin(a)) * r
        if MapData.near_road(p.x, p.y, maxf(w, d) * 0.5 + 4.0):
            continue
        var lh := BB.range_of(p.x, p.y, 0.0, w, d)
        if lh.y - lh.x <= 1.0 and absf(p.x - MapData.river_x(p.y)) > 70.0:
            return p
    return Vector2(INF, INF)

static func city(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var c: Vector2 = MapData.zone_data("city")["c"]
    for bi in 4:
        for bj in 4:
            var bx := c.x - 144.0 + 72.0 * float(bi) + 36.0
            var bz := c.y - 144.0 + 72.0 * float(bj) + 36.0
            for si in 2:
                for sj in 2:
                    var lx := bx + (float(si) - 0.5) * 30.0
                    var lz := bz + (float(sj) - 0.5) * 30.0
                    var w := rng.randf_range(18.0, 26.0)
                    var d := rng.randf_range(18.0, 26.0)
                    if rng.randf() < 0.5:
                        var tc: Color = TOWER_COLORS[rng.randi() % TOWER_COLORS.size()]
                        BB.tower(ctx, lx, lz, 0.0, w, d, rng.randf_range(18.0, 48.0), tc)
                    else:
                        var wc: Color = HOUSE_WALLS[rng.randi() % HOUSE_WALLS.size()]
                        var yaw := 0.0 if rng.randf() < 0.5 else PI
                        BB.shell(ctx, lx, lz, yaw, w, d, 4.5, wc, Color(0.35, 0.35, 0.38), 4.0, 2)
    for i in 5:
        var p := Vector2(c.x + rng.randf_range(-130.0, 130.0), c.y + (72.0 * float(i) - 144.0) + 5.0)
        NatureBuilder.vehicle(ctx, Vector3(p.x, MapData.height_at(p.x, p.y), p.y), PI * 0.5, "bus" if i % 2 == 0 else "car", Color(0.9, 0.7, 0.1))

static func residential(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var c: Vector2 = MapData.zone_data("residential")["c"]
    for ri in 4:
        var row := -75.0 + 50.0 * float(ri)
        for ix in 9:
            var x := c.x - 120.0 + 30.0 * float(ix)
            var z := c.y + row + rng.randf_range(-2.0, 2.0)
            if Vector2(x, z).distance_to(c) > 138.0:
                continue
            var wc: Color = HOUSE_WALLS[rng.randi() % HOUSE_WALLS.size()]
            var rc: Color = HOUSE_ROOFS[rng.randi() % HOUSE_ROOFS.size()]
            var yaw := 0.0 if rng.randf() < 0.5 else PI
            BB.shell(ctx, x, z, yaw, rng.randf_range(8.0, 10.5), rng.randf_range(7.0, 9.0), 3.2, wc, rc, 1.8, 1)

static func village(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var c: Vector2 = MapData.zone_data("village")["c"]
    var placed: Array = []
    var tries := 0
    while placed.size() < 30 and tries < 600:
        tries += 1
        var a := rng.randf() * TAU
        var r := 125.0 * sqrt(rng.randf())
        var p := c + Vector2(cos(a), sin(a)) * r
        var ok := not MapData.near_road(p.x, p.y, 9.0)
        for q in placed:
            if p.distance_to(q) < 16.0:
                ok = false
        if not ok:
            continue
        var wc: Color = VILLAGE_WALLS[rng.randi() % VILLAGE_WALLS.size()]
        var rc: Color = VILLAGE_ROOFS[rng.randi() % VILLAGE_ROOFS.size()]
        if BB.shell(ctx, p.x, p.y, rng.randf() * TAU, rng.randf_range(5.0, 7.5), rng.randf_range(4.5, 6.0), 2.9, wc, rc, 1.6, 1):
            placed.append(p)
    # temple
    var tp := c + Vector2(20.0, -25.0)
    if BB.shell(ctx, tp.x, tp.y, 0.0, 10.0, 10.0, 6.0, Color("f2e6d0"), Color("e07b24"), 2.4, 2):
        var gy := MapData.height_at(tp.x, tp.y)
        ctx.part(Vector3(tp.x, gy, tp.y), Basis.IDENTITY, Vector3(0, 9.3, 0), Vector3(4.0, 6.0, 4.0), Color("e07b24"))

static func military(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var m: Vector2 = MapData.zone_data("military")["c"]
    var gy: float = MapData.zone_data("military")["h"]
    var o := Vector3(0, gy, 0)
    var bi := Basis.IDENTITY
    var concrete := Color(0.55, 0.55, 0.5)
    ctx.part(o, bi, Vector3(m.x, 1.75, m.y - 100.0), Vector3(200.0, 3.5, 1.2), concrete)
    ctx.part(o, bi, Vector3(m.x - 53.5, 1.75, m.y + 100.0), Vector3(93.0, 3.5, 1.2), concrete)
    ctx.part(o, bi, Vector3(m.x + 53.5, 1.75, m.y + 100.0), Vector3(93.0, 3.5, 1.2), concrete)
    ctx.part(o, bi, Vector3(m.x - 100.0, 1.75, m.y), Vector3(1.2, 3.5, 200.0), concrete)
    ctx.part(o, bi, Vector3(m.x + 100.0, 1.75, m.y), Vector3(1.2, 3.5, 200.0), concrete)
    for off in BARRACKS:
        BB.shell(ctx, m.x + off.x, m.y + off.y, 0.0, 24.0, 9.0, 3.6, Color(0.42, 0.47, 0.34), Color(0.3, 0.33, 0.25), 2.2, 3)
    BB.shell(ctx, m.x, m.y - 70.0, 0.0, 32.0, 22.0, 10.0, Color(0.5, 0.52, 0.5), Color(0.35, 0.37, 0.35), 12.0, 3)
    BB.shell(ctx, m.x, m.y - 25.0, 0.0, 20.0, 12.0, 5.5, Color(0.6, 0.58, 0.5), Color(0.35, 0.33, 0.3), 2.4, 3)
    for sx in 2:
        for sz in 2:
            var tx := m.x + (-92.0 if sx == 0 else 92.0)
            var tz := m.y + (-92.0 if sz == 0 else 92.0)
            ctx.part(o, bi, Vector3(tx, 5.0, tz), Vector3(4.0, 10.0, 4.0), concrete)
            ctx.part(o, bi, Vector3(tx, 11.5, tz), Vector3(6.5, 3.0, 6.5), Color(0.35, 0.4, 0.3))
    ctx.part(o, bi, Vector3(m.x + 55.0, 0.1, m.y + 55.0), Vector3(22.0, 0.2, 22.0), Color(0.3, 0.3, 0.32), false)
    var truck_pos := [Vector2(-60, 55), Vector2(-60, 75), Vector2(-35, 82), Vector2(30, 80), Vector2(-30, 40)]
    for tp in truck_pos:
        NatureBuilder.vehicle(ctx, Vector3(m.x + tp.x, gy, m.y + tp.y), rng.randf() * TAU, "truck", Color(0.3, 0.38, 0.25))
    var crates := 0
    var tries := 0
    while crates < 18 and tries < 200:
        tries += 1
        var cx := rng.randf_range(-85.0, 85.0)
        var cz := rng.randf_range(-85.0, 85.0)
        if absf(cx) < 10.0 or absf(cz) < 8.0 or (cx > 40.0 and cz > 40.0):
            continue
        var cp := Vector3(m.x + cx, gy, m.y + cz)
        ctx.part(cp, Basis(Vector3.UP, rng.randf() * TAU), Vector3(0, 0.8, 0), Vector3(2.0, 1.6, 1.6), Color(0.4, 0.35, 0.2))
        ctx.add_cover(cp)
        ctx.add_loot(cp + Vector3(2.3, 0.65, 0.0), 3)
        crates += 1

static func station(ctx) -> void:
    var gy: float = MapData.STATION_H
    var o := Vector3(0, gy, 0)
    var bi := Basis.IDENTITY
    var x0 := MapData.RAIL_X0
    var x1 := MapData.RAIL_X1
    var length := x1 - x0
    var mx := (x0 + x1) * 0.5
    for tz in [MapData.RAIL_Z1, MapData.RAIL_Z2]:
        var zt: float = tz
        ctx.part(o, bi, Vector3(mx, 0.1, zt), Vector3(length, 0.2, 3.4), Color(0.45, 0.42, 0.4), false)
        ctx.part(o, bi, Vector3(mx, 0.3, zt - 0.72), Vector3(length, 0.18, 0.14), Color(0.3, 0.3, 0.32), false)
        ctx.part(o, bi, Vector3(mx, 0.3, zt + 0.72), Vector3(length, 0.18, 0.14), Color(0.3, 0.3, 0.32), false)
        var sx := x0
        while sx < x1:
            ctx.part(o, bi, Vector3(sx, 0.22, zt), Vector3(0.3, 0.12, 2.4), Color(0.35, 0.25, 0.15), false)
            sx += 1.2
        ctx.part(o, bi, Vector3(x1, 0.7, zt), Vector3(1.0, 1.2, 3.4), Color(0.5, 0.1, 0.1))
    # platform + canopy
    ctx.part(o, bi, Vector3(400.0, 0.25, 330.0), Vector3(90.0, 0.5, 8.0), Color(0.65, 0.65, 0.62))
    ctx.part(o, bi, Vector3(400.0, 0.52, 326.2), Vector3(90.0, 0.03, 0.4), Color(0.9, 0.8, 0.1), false)
    ctx.part(o, bi, Vector3(400.0, 0.52, 333.8), Vector3(90.0, 0.03, 0.4), Color(0.9, 0.8, 0.1), false)
    ctx.part(o, bi, Vector3(400.0, 4.8, 330.0), Vector3(92.0, 0.3, 10.0), Color(0.3, 0.4, 0.5), false)
    for k in 7:
        var px := 355.0 + 15.0 * float(k)
        ctx.part(o, bi, Vector3(px, 2.5, 328.0), Vector3(0.4, 4.4, 0.4), Color(0.35, 0.35, 0.4))
        ctx.part(o, bi, Vector3(px, 2.5, 332.0), Vector3(0.4, 4.4, 0.4), Color(0.35, 0.35, 0.4))
    # train on the south track
    for k in 3:
        var tx := 372.0 + 22.0 * float(k)
        ctx.part(o, bi, Vector3(tx, 2.3, MapData.RAIL_Z2), Vector3(20.0, 3.4, 3.0), Color(0.15, 0.3, 0.6))
        ctx.part(o, bi, Vector3(tx, 2.6, MapData.RAIL_Z2), Vector3(20.04, 0.5, 3.04), Color(0.9, 0.9, 0.9), false)
    ctx.part(o, bi, Vector3(447.0, 2.4, MapData.RAIL_Z2), Vector3(14.0, 3.8, 3.0), Color(0.5, 0.1, 0.1))
    # signals
    for sxp in [130.0, 300.0, 520.0, 640.0]:
        var spx: float = sxp
        ctx.part(o, bi, Vector3(spx, 3.0, 316.0), Vector3(0.3, 6.0, 0.3), Color(0.25, 0.25, 0.28))
        ctx.part(o, bi, Vector3(spx, 5.6, 316.0), Vector3(0.6, 0.6, 0.4), Color(0.1, 0.8, 0.2), false)
    # water tower
    for lx in [-3.0, 3.0]:
        for lz in [-3.0, 3.0]:
            ctx.part(o, bi, Vector3(320.0 + lx, 5.0, 352.0 + lz), Vector3(0.5, 10.0, 0.5), Color(0.4, 0.3, 0.25))
    ctx.cyl_t(Transform3D(bi, Vector3(320.0, gy + 12.0, 352.0)), Vector3(9.0, 5.0, 9.0), Color(0.55, 0.4, 0.3))
    # station building (door faces the tracks)
    BB.shell(ctx, 400.0, 300.0, 0.0, 44.0, 14.0, 5.2, Color(0.82, 0.75, 0.62), Color(0.5, 0.25, 0.2), 4.0, 2)

static func industrial(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var c: Vector2 = MapData.zone_data("industrial")["c"]
    var gy: float = MapData.zone_data("industrial")["h"]
    var xs := [-88.0, -46.0, 46.0, 88.0]
    for xo in xs:
        var xv: float = xo
        BB.shell(ctx, c.x + xv, c.y - 95.0, 0.0, 36.0, 22.0, 8.5, Color(0.55, 0.55, 0.52), Color(0.4, 0.4, 0.42), 6.0, 2)
        BB.shell(ctx, c.x + xv, c.y + 50.0, 0.0, 36.0, 22.0, 8.5, Color(0.5, 0.5, 0.55), Color(0.38, 0.38, 0.42), 6.0, 2)
    BB.shell(ctx, c.x - 70.0, c.y - 30.0, 0.0, 56.0, 32.0, 12.0, Color(0.6, 0.45, 0.35), Color(0.35, 0.3, 0.3), 8.0, 2)
    var tank_pos := [Vector2(60, -30), Vector2(90, -30), Vector2(60, 25), Vector2(90, 25)]
    for tp in tank_pos:
        ctx.cylinder(Vector3(c.x + tp.x, gy, c.y + tp.y), 14.0, 12.0, Color(0.7, 0.7, 0.72))
    var chim := [Vector2(-30, -40), Vector2(-15, -40), Vector2(-30, 30)]
    for cp in chim:
        ctx.cylinder(Vector3(c.x + cp.x, gy, c.y + cp.y), 4.4, 38.0, Color(0.55, 0.3, 0.25))
    var palette := [Color(0.7, 0.2, 0.15), Color(0.15, 0.3, 0.6), Color(0.2, 0.5, 0.25), Color(0.85, 0.5, 0.1)]
    for rx in 3:
        for rz in 2:
            var pos := Vector3(c.x + 50.0 + 25.0 * float(rx), gy, c.y - 70.0 + 15.0 * float(rz))
            var stack := 1 + rng.randi() % 3
            for lv in stack:
                var col: Color = palette[rng.randi() % palette.size()]
                ctx.part(pos, Basis.IDENTITY, Vector3(0, 1.3 + 2.6 * float(lv), 0), Vector3(12.0, 2.6, 2.4), col)
            ctx.add_cover(pos)

static func desert_huts(ctx) -> void:
    var c: Vector2 = MapData.zone_data("desert")["c"]
    var placed := 0
    for i in 12:
        if placed >= 4:
            break
        var p := find_site(ctx, c, 200.0, 7.0, 6.0)
        if is_inf(p.x):
            continue
        if BB.shell(ctx, p.x, p.y, ctx.rng.randf() * TAU, 7.0, 6.0, 3.0, Color(0.8, 0.68, 0.45), Color(0.6, 0.5, 0.35), 1.8, 1):
            placed += 1

static func forest_cabins(ctx) -> void:
    for key in ["forest_a", "forest_b"]:
        var zn: Dictionary = MapData.zone_data(key)
        var c: Vector2 = zn["c"]
        var want := 3 if key == "forest_a" else 2
        var placed := 0
        for i in 15:
            if placed >= want:
                break
            var p := find_site(ctx, c, float(zn["r"]) * 0.8, 8.0, 7.0)
            if is_inf(p.x):
                continue
            if BB.shell(ctx, p.x, p.y, ctx.rng.randf() * TAU, 8.0, 7.0, 3.0, Color(0.4, 0.28, 0.18), Color(0.25, 0.2, 0.15), 1.8, 2):
                placed += 1

static func open_land(ctx) -> void:
    var rng: RandomNumberGenerator = ctx.rng
    var barns := 0
    var ruins := 0
    var tries := 0
    while (barns < 5 or ruins < 10) and tries < 800:
        tries += 1
        var x := rng.randf_range(-650.0, 650.0)
        var z := rng.randf_range(-650.0, 650.0)
        if MapData.zone_at(x, z) != "open" or MapData.near_road(x, z, 14.0):
            continue
        var lh := BB.range_of(x, z, 0.0, 14.0, 10.0)
        if lh.y - lh.x > 1.0:
            continue
        if barns < 5 and (ruins >= 10 or rng.randf() < 0.4):
            if BB.shell(ctx, x, z, rng.randf() * TAU, 14.0, 9.0, 5.0, Color(0.6, 0.2, 0.15), Color(0.35, 0.3, 0.28), 4.0, 1):
                barns += 1
        elif ruins < 10:
            var o := Vector3(x, lh.y, z)
            for k in 4:
                var yaw := rng.randf() * PI
                var off := Vector3(rng.randf_range(-6.0, 6.0), 0.0, rng.randf_range(-6.0, 6.0))
                ctx.part(o + off, Basis(Vector3.UP, yaw), Vector3(0, 1.1, 0), Vector3(5.0, 2.2, 0.4), Color(0.6, 0.58, 0.52))
                ctx.add_cover(o + off)
            ruins += 1
