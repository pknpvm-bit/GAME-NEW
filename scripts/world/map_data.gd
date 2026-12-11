extends RefCounted
## Static description of the 1600 x 1600 m map. Shared by terrain, builders, map overlay and
## (later) AI, loot and safe-zone systems. x = east, z = south (top of the map is -z).

const SIZE := 1600.0
const HALF := 800.0
const CELL := 8.0
const CELLS := 200
const HALF_CELLS := 100
const WATER_LEVEL := -1.2
const RIVER_BED := -4.0
const STATION_H := 8.0
const RAIL_X0 := 100.0
const RAIL_X1 := 660.0
const RAIL_Z1 := 322.0
const RAIL_Z2 := 338.0
const RAIL_A := Vector2(100.0, 330.0)
const RAIL_B := Vector2(660.0, 330.0)

const ZONES := {
    "city": {"c": Vector2(200, -250), "r": 200.0, "h": 8.0, "col": Color(0.5, 0.5, 0.52), "name": "CITY"},
    "residential": {"c": Vector2(150, 120), "r": 140.0, "h": 7.0, "col": Color(0.45, 0.58, 0.32), "name": "RESIDENTIAL"},
    "station": {"c": Vector2(400, 330), "r": 90.0, "h": 8.0, "col": Color(0.5, 0.48, 0.45), "name": "RAILWAY STATION"},
    "industrial": {"c": Vector2(520, -460), "r": 160.0, "h": 6.0, "col": Color(0.42, 0.4, 0.38), "name": "INDUSTRIAL"},
    "military": {"c": Vector2(-520, -430), "r": 150.0, "h": 14.0, "col": Color(0.38, 0.42, 0.28), "name": "MILITARY BASE"},
    "village": {"c": Vector2(-520, 230), "r": 140.0, "h": 6.0, "col": Color(0.58, 0.48, 0.32), "name": "VILLAGE"},
    "desert": {"c": Vector2(-450, 620), "r": 260.0, "name": "DESERT"},
    "forest_a": {"c": Vector2(-150, -560), "r": 240.0, "name": "FOREST"},
    "forest_b": {"c": Vector2(560, 650), "r": 200.0, "name": "FOREST"},
}
const FLAT_KEYS := ["city", "residential", "station", "industrial", "military", "village"]
const ZONE_ORDER := ["military", "station", "industrial", "city", "residential", "village", "desert", "forest_a", "forest_b"]

static var layout_index := 0
static var _noise_a: FastNoiseLite
static var _noise_b: FastNoiseLite
static var _roads: Array = []
static var _road_cells := {}

static func set_layout(index: int) -> void:
    layout_index = posmod(index, 3)
    _noise_a = null
    _noise_b = null
    _roads.clear()
    _road_cells.clear()

static func _layout_basis() -> Basis:
    if layout_index == 1:
        return Basis(Vector3.UP, PI)
    if layout_index == 2:
        return Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, 1))
    return Basis.IDENTITY

static func to_world_point(p: Vector2) -> Vector2:
    var v := _layout_basis() * Vector3(p.x, 0.0, p.y)
    return Vector2(v.x, v.z)

static func to_canonical_point(x: float, z: float) -> Vector2:
    var v := _layout_basis().inverse() * Vector3(x, 0.0, z)
    return Vector2(v.x, v.z)

static func zone_data(key: String) -> Dictionary:
    var d: Dictionary = ZONES[key].duplicate(true)
    if d.has("c"):
        d["c"] = to_world_point(d["c"])
    return d

static func _noise() -> FastNoiseLite:
    if _noise_a == null:
        _noise_a = FastNoiseLite.new()
        _noise_a.seed = 1947 + layout_index * 173
        _noise_a.frequency = 0.004
        _noise_a.fractal_octaves = 3
    return _noise_a

static func _dunes() -> FastNoiseLite:
    if _noise_b == null:
        _noise_b = FastNoiseLite.new()
        _noise_b.seed = 77 + layout_index * 311
        _noise_b.frequency = 0.02
    return _noise_b

static func _river_x_canonical(z: float) -> float:
    return -150.0 + 120.0 * sin(z / 260.0)

static func river_x(z: float) -> float:
    if layout_index == 1:
        return -_river_x_canonical(-z)
    if layout_index == 2:
        return -_river_x_canonical(z)
    return _river_x_canonical(z)

static func _flat_weight(zn: Dictionary, x: float, z: float) -> float:
    var r: float = zn["r"]
    var d := Vector2(x, z).distance_to(zn["c"])
    return smoothstep(r + 70.0, r, d)

static func desert_weight(x: float, z: float) -> float:
    var zn: Dictionary = ZONES["desert"]
    var r: float = zn["r"]
    return smoothstep(r + 40.0, r - 40.0, Vector2(x, z).distance_to(zn["c"]))

static func forest_weight(x: float, z: float) -> float:
    var a: Dictionary = ZONES["forest_a"]
    var b: Dictionary = ZONES["forest_b"]
    var ra: float = a["r"]
    var rb: float = b["r"]
    var wa := smoothstep(ra + 30.0, ra - 50.0, Vector2(x, z).distance_to(a["c"]))
    var wb := smoothstep(rb + 30.0, rb - 50.0, Vector2(x, z).distance_to(b["c"]))
    return maxf(wa, wb)

static func height_at(x: float, z: float) -> float:
    var cp := to_canonical_point(x, z)
    x = cp.x
    z = cp.y
    var h := 5.0 + 12.0 * _noise().get_noise_2d(x, z)
    h += desert_weight(x, z) * 6.0 * _dunes().get_noise_2d(x, z)
    h = maxf(h, 1.5)
    for k in FLAT_KEYS:
        var zn: Dictionary = ZONES[k]
        var w := _flat_weight(zn, x, z)
        if w > 0.0:
            h = lerpf(h, float(zn["h"]), w)
    var p := Vector2(x, z)
    var cp := Geometry2D.get_closest_point_to_segment(p, RAIL_A, RAIL_B)
    h = lerpf(h, STATION_H, smoothstep(54.0, 14.0, p.distance_to(cp)))
    var dr := absf(x - _river_x_canonical(z))
    if dr < 80.0:
        h = lerpf(h, RIVER_BED, smoothstep(80.0, 15.0, dr))
    var e := maxf(absf(x), absf(z))
    h += smoothstep(690.0, 790.0, e) * 120.0
    return h

static func zone_at(x: float, z: float) -> String:
    var cp := to_canonical_point(x, z)
    x = cp.x
    z = cp.y
    if absf(x - _river_x_canonical(z)) < 45.0:
        return "river"
    var p := Vector2(x, z)
    for k in ZONE_ORDER:
        var zn: Dictionary = ZONES[k]
        if p.distance_to(zn["c"]) <= float(zn["r"]):
            return k
    return "open"

static func is_urban(x: float, z: float) -> bool:
    var cp := to_canonical_point(x, z)
    x = cp.x
    z = cp.y
    var p := Vector2(x, z)
    for k in FLAT_KEYS:
        var zn: Dictionary = ZONES[k]
        if p.distance_to(zn["c"]) < float(zn["r"]) + 15.0:
            return true
    var rail_point := Geometry2D.get_closest_point_to_segment(p, RAIL_A, RAIL_B)
    return p.distance_to(rail_point) < 30.0

static func biome_color(x: float, z: float, h: float, slope: float) -> Color:
    var cp := to_canonical_point(x, z)
    x = cp.x
    z = cp.y
    var n := _noise().get_noise_2d(x * 3.0, z * 3.0) * 0.07
    var c := Color(0.38 + n, 0.56 + n, 0.26 + n)
    c = c.lerp(Color(0.84, 0.72, 0.46), desert_weight(x, z))
    c = c.lerp(Color(0.18, 0.38, 0.18), forest_weight(x, z) * 0.85)
    for k in FLAT_KEYS:
        var zn: Dictionary = ZONES[k]
        var w := _flat_weight(zn, x, z)
        if w > 0.0:
            c = c.lerp(zn["col"], w)
    if h < 1.0:
        c = c.lerp(Color(0.42, 0.36, 0.24), smoothstep(1.0, -1.5, h))
    if slope > 0.35:
        c = c.lerp(Color(0.45, 0.43, 0.4), smoothstep(0.35, 0.7, slope))
    if h > 30.0:
        c = c.lerp(Color(0.5, 0.5, 0.52), smoothstep(30.0, 60.0, h))
    return c

# ---------------- roads ----------------
static func _add_road(out: Array, pts: Array, w: float, col: Color, smooth: bool = true) -> void:
    var c := Curve2D.new()
    c.bake_interval = 6.0
    for i in pts.size():
        var p: Vector2 = pts[i]
        var t := Vector2.ZERO
        if smooth:
            var prev: Vector2 = pts[maxi(i - 1, 0)]
            var nxt: Vector2 = pts[mini(i + 1, pts.size() - 1)]
            t = (nxt - prev) * 0.2
        c.add_point(p, -t, t)
    out.append({"baked": c.get_baked_points(), "w": w, "col": col})

static func roads() -> Array:
    if _roads.is_empty():
        _roads = _make_roads()
        for road in _roads:
            var pts: PackedVector2Array = road["baked"]
            for i in pts.size():
                pts[i] = to_world_point(pts[i])
            road["baked"] = pts
    return _roads

static func _make_roads() -> Array:
    var out: Array = []
    var asphalt := Color(0.17, 0.17, 0.19)
    var gravel := Color(0.38, 0.33, 0.27)
    var dirt := Color(0.5, 0.4, 0.28)
    # long connecting roads (A and E cross the river on bridges)
    _add_road(out, [Vector2(-520, 230), Vector2(-330, 210), Vector2(-100, 160), Vector2(150, 120)], 7.0, gravel)
    _add_road(out, [Vector2(150, 120), Vector2(190, 20), Vector2(200, -70)], 8.0, asphalt)
    _add_road(out, [Vector2(-520, -330), Vector2(-420, -380), Vector2(-300, -400), Vector2(-150, -340), Vector2(20, -250)], 8.0, asphalt)
    _add_road(out, [Vector2(380, -250), Vector2(450, -340), Vector2(520, -460)], 8.0, asphalt)
    _add_road(out, [Vector2(150, 120), Vector2(280, 230), Vector2(400, 312)], 8.0, asphalt)
    _add_road(out, [Vector2(430, 312), Vector2(480, 100), Vector2(500, -200), Vector2(520, -380)], 8.0, asphalt)
    _add_road(out, [Vector2(-520, 230), Vector2(-500, 420), Vector2(-470, 560)], 6.0, dirt)
    # city grid (blocks span -144..144 around the centre)
    var cc: Vector2 = ZONES["city"]["c"]
    for off in [-144.0, -72.0, 0.0, 72.0, 144.0]:
        _add_road(out, [Vector2(cc.x + off, cc.y - 160.0), Vector2(cc.x + off, cc.y + 160.0)], 7.0, asphalt, false)
        _add_road(out, [Vector2(cc.x - 160.0, cc.y + off), Vector2(cc.x + 160.0, cc.y + off)], 7.0, asphalt, false)
    # residential streets
    for zo in [-50.0, 0.0, 50.0]:
        _add_road(out, [Vector2(20, 120.0 + zo), Vector2(280, 120.0 + zo)], 6.0, asphalt, false)
    # military, industrial, station, village inner roads
    _add_road(out, [Vector2(-520, -330), Vector2(-520, -430)], 6.0, gravel, false)
    _add_road(out, [Vector2(-620, -430), Vector2(-420, -430)], 6.0, gravel, false)
    _add_road(out, [Vector2(440, -460), Vector2(600, -460)], 7.0, asphalt, false)
    _add_road(out, [Vector2(520, -540), Vector2(520, -380)], 7.0, asphalt, false)
    _add_road(out, [Vector2(330, 312), Vector2(470, 312)], 6.0, asphalt, false)
    _add_road(out, [Vector2(-600, 230), Vector2(-440, 230)], 5.0, dirt, false)
    return out

static func near_road(x: float, z: float, r: float = 6.0) -> bool:
    if _road_cells.is_empty():
        for rd in roads():
            for p in rd["baked"]:
                _road_cells[Vector2i(floori(p.x / 10.0), floori(p.y / 10.0))] = true
    var x0 := floori((x - r) / 10.0)
    var x1 := floori((x + r) / 10.0)
    var z0 := floori((z - r) / 10.0)
    var z1 := floori((z + r) / 10.0)
    for i in range(x0, x1 + 1):
        for j in range(z0, z1 + 1):
            if _road_cells.has(Vector2i(i, j)):
                return true
    return false
