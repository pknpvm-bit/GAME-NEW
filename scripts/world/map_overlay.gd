extends Control
## Full-screen map (MAP button). Phase 3 preview: tap the map to TELEPORT (debug aid to inspect areas).

const MapData := preload("res://scripts/world/map_data.gd")

signal picked(pos: Vector2)

var mode := "view"
var _lbl: Label
var _tex: ImageTexture
var _player: Node3D
var _loot: Array = []
var _teleport: Callable
var _close: Callable
var _roads_unit: Array = []

func setup(player: Node3D, loot: Array, teleport: Callable, close_cb: Callable) -> void:
    _player = player
    _loot = loot
    _teleport = teleport
    _close = close_cb
    var n := 200
    var img := Image.create(n, n, false, Image.FORMAT_RGB8)
    for j in n:
        for i in n:
            var x := (float(i) + 0.5) / float(n) * MapData.SIZE - MapData.HALF
            var z := (float(j) + 0.5) / float(n) * MapData.SIZE - MapData.HALF
            var h := MapData.height_at(x, z)
            var c := MapData.biome_color(x, z, h, 0.0)
            if h < MapData.WATER_LEVEL:
                c = Color(0.15, 0.4, 0.65)
            else:
                c = c.darkened(clampf(0.15 - h * 0.006, 0.0, 0.3))
            img.set_pixel(i, j, c)
    _tex = ImageTexture.create_from_image(img)
    for rd in MapData.roads():
        var arr := PackedVector2Array()
        for p in rd["baked"]:
            arr.append(Vector2((p.x + MapData.HALF) / MapData.SIZE, (p.y + MapData.HALF) / MapData.SIZE))
        _roads_unit.append(arr)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    visible = false
    var btn := Button.new()
    btn.text = "CLOSE"
    btn.anchor_left = 1.0
    btn.anchor_right = 1.0
    btn.offset_left = -190.0
    btn.offset_right = -30.0
    btn.offset_top = 30.0
    btn.offset_bottom = 94.0
    btn.pressed.connect(_on_close_pressed)
    add_child(btn)
    _lbl = Label.new()
    _lbl.text = "MAP"
    _lbl.position = Vector2(30.0, 30.0)
    add_child(_lbl)

func _map_rect() -> Rect2:
    var s := minf(size.x, size.y) * 0.88
    return Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))

func _process(_delta: float) -> void:
    if visible:
        queue_redraw()

func set_mode(m: String, title: String) -> void:
    mode = m
    if _lbl != null:
        _lbl.text = title

func _on_close_pressed() -> void:
    if mode == "select":
        picked.emit(Vector2(randf_range(-500.0, 500.0), randf_range(-500.0, 500.0)))
    _close.call()

func _gui_input(event: InputEvent) -> void:
    var mb := event as InputEventMouseButton
    if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
        return
    var r := _map_rect()
    var u := (mb.position - r.position) / r.size.x
    if u.x < 0.0 or u.x > 1.0 or u.y < 0.0 or u.y > 1.0:
        return
    var wx := (u.x - 0.5) * MapData.SIZE
    var wz := (u.y - 0.5) * MapData.SIZE
    if mode == "select":
        picked.emit(Vector2(wx, wz))
        _close.call()
    elif mode == "debug":
        _teleport.call(wx, wz)
        _close.call()
    else:
        var dp = get_tree().get_first_node_in_group("drop")
        if dp != null and bool(dp.active):
            dp.call("set_marker", wx, wz)

func _draw() -> void:
    if _tex == null:
        return
    var r := _map_rect()
    draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.88))
    draw_texture_rect(_tex, r, false)
    for arr in _roads_unit:
        var poly := PackedVector2Array()
        for u in arr:
            poly.append(r.position + u * r.size.x)
        draw_polyline(poly, Color(1, 1, 1, 0.55), 1.5)
    for lp in _loot:
        var pos: Vector3 = lp["pos"]
        var u2 := Vector2((pos.x + MapData.HALF) / MapData.SIZE, (pos.z + MapData.HALF) / MapData.SIZE)
        draw_circle(r.position + u2 * r.size.x, 2.5, Color(1.0, 0.85, 0.1))
    var font := ThemeDB.fallback_font
    for k in MapData.ZONE_ORDER:
        var zn: Dictionary = MapData.zone_data(k)
        var c: Vector2 = zn["c"]
        var up := Vector2((c.x + MapData.HALF) / MapData.SIZE, (c.y + MapData.HALF) / MapData.SIZE)
        var tp := r.position + up * r.size.x
        draw_string(font, tp + Vector2(-70.0, 6.0), String(zn["name"]), HORIZONTAL_ALIGNMENT_CENTER, 140.0, 16, Color(1, 1, 1, 0.95))
    var mm = get_tree().get_first_node_in_group("match")
    if mm != null and bool(mm.zone_enabled):
        var cz: Vector2 = mm.zone_center
        var gz: Vector2 = mm.goal_center
        var sz := r.size.x
        var c1 := r.position + Vector2((cz.x + MapData.HALF) / MapData.SIZE, (cz.y + MapData.HALF) / MapData.SIZE) * sz
        var c2 := r.position + Vector2((gz.x + MapData.HALF) / MapData.SIZE, (gz.y + MapData.HALF) / MapData.SIZE) * sz
        draw_arc(c1, float(mm.zone_radius) / MapData.SIZE * sz, 0.0, TAU, 96, Color(0.3, 0.55, 1.0), 3.0)
        draw_arc(c2, float(mm.goal_radius) / MapData.SIZE * sz, 0.0, TAU, 96, Color(1, 1, 1), 2.0)
    var dp = get_tree().get_first_node_in_group("drop")
    if dp != null:
        var a2: Vector2 = dp.path_a2
        var b2: Vector2 = dp.path_b2
        var pa := r.position + Vector2((a2.x + MapData.HALF) / MapData.SIZE, (a2.y + MapData.HALF) / MapData.SIZE) * r.size.x
        var pb := r.position + Vector2((b2.x + MapData.HALF) / MapData.SIZE, (b2.y + MapData.HALF) / MapData.SIZE) * r.size.x
        draw_line(pa, pb, Color(1, 1, 1, 0.6), 2.0)
        var mk: Vector2 = dp.marker
        var mp := r.position + Vector2((mk.x + MapData.HALF) / MapData.SIZE, (mk.y + MapData.HALF) / MapData.SIZE) * r.size.x
        draw_circle(mp, 8.0, Color(1.0, 0.2, 0.2))
        draw_string(font, mp + Vector2(12.0, -8.0), "LANDING", HORIZONTAL_ALIGNMENT_LEFT, 120.0, 16, Color(1.0, 0.6, 0.6))
        if bool(dp.active):
            var plp: Vector3 = dp.plane_pos
            draw_circle(r.position + Vector2((plp.x + MapData.HALF) / MapData.SIZE, (plp.z + MapData.HALF) / MapData.SIZE) * r.size.x, 6.0, Color(1, 1, 1))
    if _player != null:
        var pp := _player.global_position
        var pu := Vector2((pp.x + MapData.HALF) / MapData.SIZE, (pp.z + MapData.HALF) / MapData.SIZE)
        var center := r.position + pu * r.size.x
        var yaw := float(_player.get("yaw"))
        var f := Vector2(-sin(yaw), -cos(yaw))
        var sd := Vector2(-f.y, f.x)
        draw_colored_polygon(PackedVector2Array([center + f * 12.0, center - f * 8.0 + sd * 7.0, center - f * 8.0 - sd * 7.0]), Color(1, 0.1, 0.1))
