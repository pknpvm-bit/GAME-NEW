extends RefCounted
## Enterable building shells (door + walls + roof + windows) and solid towers.

const MapData := preload("res://scripts/world/map_data.gd")

## (lowest, highest) terrain height under the four corners of a footprint.
static func range_of(cx: float, cz: float, yaw: float, w: float, d: float) -> Vector2:
    var b := Basis(Vector3.UP, yaw)
    var lo := 100000.0
    var hi := -100000.0
    for i in 4:
        var sx := 0.5 if i % 2 == 0 else -0.5
        var sz := 0.5 if i < 2 else -0.5
        var o := b * Vector3(sx * w, 0.0, sz * d)
        var hh := MapData.height_at(cx + o.x, cz + o.z)
        lo = minf(lo, hh)
        hi = maxf(hi, hh)
    return Vector2(lo, hi)

## Hollow building. The door is on the local +Z side. Returns false if the site is unsuitable.
static func shell(ctx, cx: float, cz: float, yaw: float, w: float, d: float, h: float,
        wall: Color, roof: Color, door_w: float = 1.8, tier: int = 1) -> bool:
    var lh := range_of(cx, cz, yaw, w, d)
    if lh.y - lh.x > 1.2 or absf(cx - MapData.river_x(cz)) < 60.0:
        return false
    var b := Basis(Vector3.UP, yaw)
    var o := Vector3(cx, lh.y, cz)
    var t := 0.3
    var y0 := 0.02
    var wy := y0 + h * 0.5
    ctx.part(o, b, Vector3(0, -0.58, 0), Vector3(w + 0.4, 1.2, d + 0.4), Color(0.42, 0.42, 0.42))
    ctx.part(o, b, Vector3(0, wy, -d * 0.5 + t * 0.5), Vector3(w, h, t), wall)
    ctx.part(o, b, Vector3(-w * 0.5 + t * 0.5, wy, 0), Vector3(t, h, d), wall)
    ctx.part(o, b, Vector3(w * 0.5 - t * 0.5, wy, 0), Vector3(t, h, d), wall)
    var fw := (w - door_w) * 0.5
    var fz := d * 0.5 - t * 0.5
    ctx.part(o, b, Vector3(-(door_w * 0.5 + fw * 0.5), wy, fz), Vector3(fw, h, t), wall)
    ctx.part(o, b, Vector3(door_w * 0.5 + fw * 0.5, wy, fz), Vector3(fw, h, t), wall)
    var dh := minf(h - 0.5, 2.3 if door_w <= 3.0 else 3.2)
    ctx.part(o, b, Vector3(0, y0 + dh + (h - dh) * 0.5, fz), Vector3(door_w, h - dh, t), wall)
    ctx.part(o, b, Vector3(0, y0 + h + 0.15, 0), Vector3(w + 0.6, 0.3, d + 0.6), roof)
    # Contrasting lintels, corner columns and roof fascia add readable architectural detail.
    var trim := wall.lightened(0.16)
    for sx in [-1.0, 1.0]:
        ctx.part(o, b, Vector3(sx * (w * 0.5 - 0.18), y0 + h * 0.5, d * 0.5 + 0.02), Vector3(0.16, h, 0.16), trim, false)
    ctx.part(o, b, Vector3(0, y0 + h - 0.12, d * 0.5 + 0.03), Vector3(w, 0.16, 0.12), trim, false)
    ctx.part(o, b, Vector3(0, y0 + h + 0.34, 0), Vector3(w + 0.72, 0.12, d + 0.72), roof.darkened(0.18), false)
    if w >= 5.0 and h >= 2.6:
        var glass := Color(0.1, 0.16, 0.22)
        ctx.part(o, b, Vector3(0, y0 + 1.6, -d * 0.5 + t * 0.5), Vector3(1.1, 1.0, t + 0.08), glass, false)
        ctx.part(o, b, Vector3(-w * 0.5 + t * 0.5, y0 + 1.6, 0), Vector3(t + 0.08, 1.0, 1.1), glass, false)
        ctx.part(o, b, Vector3(w * 0.5 - t * 0.5, y0 + 1.6, 0), Vector3(t + 0.08, 1.0, 1.1), glass, false)
        if fw >= 1.6:
            ctx.part(o, b, Vector3(-(door_w * 0.5 + fw * 0.5), y0 + 1.6, fz), Vector3(0.9, 1.0, t + 0.08), glass, false)
            ctx.part(o, b, Vector3(door_w * 0.5 + fw * 0.5, y0 + 1.6, fz), Vector3(0.9, 1.0, t + 0.08), glass, false)
    var door_out := o + b * Vector3(0.0, 0.3, d * 0.5 + 2.0)
    var door_in := o + b * Vector3(0.0, 0.3, d * 0.5 - 1.2)
    ctx.add_loot(Vector3(cx, lh.y + 0.6, cz), tier, [door_out, door_in])
    return true

## Solid high-rise (not enterable).
static func tower(ctx, cx: float, cz: float, yaw: float, w: float, d: float, h: float, color: Color) -> bool:
    var lh := range_of(cx, cz, yaw, w, d)
    if lh.y - lh.x > 1.2:
        return false
    var b := Basis(Vector3.UP, yaw)
    var o := Vector3(cx, lh.y, cz)
    var fitted: bool = ctx.asset_fit("towers", o, yaw, Vector3(w, h, d))
    if fitted:
        ctx.collider.add_box(Transform3D(b, o + b * Vector3(0, (h - 1.0) * 0.5, 0)), Vector3(w, h + 1.0, d))
        return true
    ctx.part(o, b, Vector3(0, (h - 1.0) * 0.5, 0), Vector3(w, h + 1.0, d), color)
    ctx.part(o, b, Vector3(0, h + 0.25, 0), Vector3(w + 0.4, 0.5, d + 0.4), Color(0.3, 0.3, 0.32), false)
    var glass := Color(0.12, 0.2, 0.3)
    var floors := int((h - 3.0) / 3.5)
    for f in floors:
        var y := 2.5 + 3.5 * float(f)
        ctx.part(o, b, Vector3(0, y, d * 0.5 + 0.02), Vector3(w * 0.85, 1.3, 0.08), glass, false)
        ctx.part(o, b, Vector3(0, y, -d * 0.5 - 0.02), Vector3(w * 0.85, 1.3, 0.08), glass, false)
        ctx.part(o, b, Vector3(w * 0.5 + 0.02, y, 0), Vector3(0.08, 1.3, d * 0.85), glass, false)
        ctx.part(o, b, Vector3(-w * 0.5 - 0.02, y, 0), Vector3(0.08, 1.3, d * 0.85), glass, false)
    return true
