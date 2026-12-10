extends RefCounted
## Shared build context: batches for every prop type + physics collider + loot/cover lists.

const MMBatch := preload("res://scripts/world/mm_batch.gd")
const MapData := preload("res://scripts/world/map_data.gd")
const AssetLib := preload("res://scripts/assets/asset_lib.gd")

var rng := RandomNumberGenerator.new()
var collider
var boxes
var cyls
var trunks
var cones
var rounds
var rocks
var cacti
var loot: Array = []    # {pos, tier (1-3), zone}
var cover: Array = []
var _asset_batches := {}
var _range := 650.0   # Vector3 positions of rocks, crates, vehicles, walls (for AI cover later)

func _init(collider_node) -> void:
    rng.seed = 1947
    collider = collider_node
    boxes = MMBatch.new(BoxMesh.new(), 400.0)
    cyls = MMBatch.new(_cyl(0.5, 0.5, 1.0, 10), 400.0)
    trunks = MMBatch.new(_cyl(0.18, 0.28, 3.0, 5), 200.0)
    cones = MMBatch.new(_cyl(0.0, 1.9, 5.5, 7), 200.0)
    var sm := SphereMesh.new()
    sm.radius = 1.7
    sm.height = 3.4
    sm.radial_segments = 8
    sm.rings = 4
    rounds = MMBatch.new(sm, 200.0)
    var rk := SphereMesh.new()
    rk.radius = 0.5
    rk.height = 1.0
    rk.radial_segments = 6
    rk.rings = 3
    rocks = MMBatch.new(rk, 200.0)
    cacti = MMBatch.new(_cyl(0.22, 0.22, 2.6, 6), 200.0)
    var q: int = Game.graphics_quality
    var dist: float = [260.0, 420.0, 650.0][q]
    _range = dist
    for bt in [trunks, cones, rounds, rocks, cacti]:
        bt.range_end = dist
        bt.shadows = q >= 2
    boxes.shadows = q >= 1
    cyls.shadows = q >= 1

func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
    var m := CylinderMesh.new()
    m.top_radius = top
    m.bottom_radius = bottom
    m.height = h
    m.radial_segments = seg
    m.rings = 1
    return m

func box(t: Transform3D, size: Vector3, color: Color, solid: bool = true) -> void:
    boxes.add(Transform3D(t.basis * Basis(Vector3(size.x, 0, 0), Vector3(0, size.y, 0), Vector3(0, 0, size.z)), t.origin), color)
    if solid:
        collider.add_box(t, size)

## Box placed relative to origin o, rotation basis b, local offset.
func part(o: Vector3, b: Basis, local: Vector3, size: Vector3, color: Color, solid: bool = true) -> void:
    box(Transform3D(b, o + b * local), size, color, solid)

## Upright cylinder standing on pos. Solid uses an inscribed box.
func cylinder(pos: Vector3, diameter: float, height: float, color: Color, solid: bool = true) -> void:
    cyls.add(Transform3D(Basis(Vector3(diameter, 0, 0), Vector3(0, height, 0), Vector3(0, 0, diameter)), pos + Vector3(0, height * 0.5, 0)), color)
    if solid:
        var s := diameter * 0.8
        collider.add_box(Transform3D(Basis.IDENTITY, pos + Vector3(0, height * 0.5, 0)), Vector3(s, height, s))

func cyl_t(t: Transform3D, size: Vector3, color: Color) -> void:
    cyls.add(Transform3D(t.basis * Basis(Vector3(size.x, 0, 0), Vector3(0, size.y, 0), Vector3(0, 0, size.z)), t.origin), color)

func add_loot(pos: Vector3, tier: int, door: Array = []) -> void:
    loot.append({"pos": pos, "tier": tier, "zone": MapData.zone_at(pos.x, pos.z), "door": door})

func add_cover(pos: Vector3) -> void:
    cover.append(pos)

func build_all(parent: Node) -> void:
    for bt in [boxes, cyls, trunks, cones, rounds, rocks, cacti]:
        bt.build(parent)
    for k in _asset_batches:
        _asset_batches[k].build(parent)

# ---------- optional imported models ----------
func asset_count(cat: String) -> int:
    return AssetLib.count(cat)

func _asset_batch(cat: String, idx: int, e: Dictionary):
    var key := "%s:%d" % [cat, idx]
    if not _asset_batches.has(key):
        var mb := MMBatch.new(e["mesh"], 200.0)
        mb.use_override = false
        mb.use_colors = false
        mb.range_end = 0.0 if cat == "towers" else _range
        mb.shadows = Game.graphics_quality >= 2
        _asset_batches[key] = mb
    return _asset_batches[key]

## Places a random model of the category (normalized to `target` metres, times `mul`). False if none available.
func asset_prop(cat: String, pos: Vector3, yaw: float, mul: float, target: float, mode: String = "height") -> bool:
    var n := AssetLib.count(cat)
    if n == 0:
        return false
    var idx := rng.randi() % n
    var e := AssetLib.entry(cat, idx, mode, target)
    if e.is_empty():
        return false
    _asset_batch(cat, idx, e).add(AssetLib.place(e, pos, yaw, mul), Color.WHITE)
    return true

## Places a random model stretched to `size` (used for city towers).
func asset_fit(cat: String, pos: Vector3, yaw: float, size: Vector3) -> bool:
    var n := AssetLib.count(cat)
    if n == 0:
        return false
    var idx := rng.randi() % n
    var e := AssetLib.entry(cat, idx, "fit", 0.0)
    if e.is_empty():
        return false
    _asset_batch(cat, idx, e).add(AssetLib.place_fit(e, pos, yaw, size), Color.WHITE)
    return true
