extends Control
## Touch HUD: floating joystick, camera-look area, 12 action buttons.
## One central handler routes every finger (multi-touch) so buttons never fight each other.

const DEFS := [
    {"id": "fire", "label": "FIRE", "anchor": "br", "x": 190.0, "y": 190.0, "r": 85.0},
    {"id": "aim", "label": "AIM", "anchor": "br", "x": 380.0, "y": 110.0, "r": 50.0},
    {"id": "jump", "label": "JUMP", "anchor": "br", "x": 90.0, "y": 400.0, "r": 52.0},
    {"id": "crouch", "label": "CROUCH", "anchor": "br", "x": 300.0, "y": 330.0, "r": 46.0},
    {"id": "prone", "label": "PRONE", "anchor": "br", "x": 440.0, "y": 230.0, "r": 42.0},
    {"id": "reload", "label": "RELOAD", "anchor": "br", "x": 500.0, "y": 120.0, "r": 42.0},
    {"id": "interact", "label": "USE", "anchor": "br", "x": 80.0, "y": 560.0, "r": 45.0},
    {"id": "grenade", "label": "NADE", "anchor": "br", "x": 200.0, "y": 380.0, "r": 40.0},
    {"id": "map", "label": "MAP", "anchor": "tr", "x": 80.0, "y": 70.0, "r": 38.0},
    {"id": "inventory", "label": "BAG", "anchor": "tr", "x": 190.0, "y": 70.0, "r": 38.0},
    {"id": "heal", "label": "HEAL", "anchor": "tr", "x": 300.0, "y": 70.0, "r": 38.0},
    {"id": "switch", "label": "SWAP", "anchor": "tr", "x": 410.0, "y": 70.0, "r": 38.0},
    {"id": "drive", "label": "DRIVE", "anchor": "tl", "x": 70.0, "y": 155.0, "r": 36.0},
    {"id": "squad", "label": "SQUAD", "anchor": "tl", "x": 155.0, "y": 155.0, "r": 36.0},
    {"id": "ping", "label": "PING", "anchor": "tl", "x": 240.0, "y": 155.0, "r": 36.0},
    {"id": "rescue", "label": "REVIVE", "anchor": "tl", "x": 325.0, "y": 155.0, "r": 36.0},
    {"id": "airdrop", "label": "DROP", "anchor": "tl", "x": 410.0, "y": 155.0, "r": 36.0},
    {"id": "menu", "label": "MENU", "anchor": "tl", "x": 70.0, "y": 70.0, "r": 38.0},
]
const STICK_RADIUS := 95.0

var _u := 1.0
var _btns: Array = []
var _owner := {}   # touch index -> "stick" | "look" | button id
var _down := {}    # button id -> bool
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(_layout)
    _layout()

func _exit_tree() -> void:
    TouchInput.reset()

func _process(_delta: float) -> void:
    queue_redraw()

func _layout() -> void:
    _u = size.y / 720.0 * float(SaveData.get_value("ctrl_scale"))
    _btns.clear()
    for d in DEFS:
        var p := Vector2.ZERO
        match d["anchor"]:
            "br":
                p = Vector2(size.x - d["x"] * _u, size.y - d["y"] * _u)
            "tr":
                p = Vector2(size.x - d["x"] * _u, d["y"] * _u)
            "tl":
                p = Vector2(d["x"] * _u, d["y"] * _u)
        _btns.append({"id": d["id"], "label": d["label"], "pos": p, "r": float(d["r"]) * _u})

func _input(event: InputEvent) -> void:
    if TouchInput.ui_blocked:
        var rel := event as InputEventScreenTouch
        if rel != null and not rel.pressed:
            _touch_up(rel.index)
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            _touch_down(t.index, t.position)
        else:
            _touch_up(t.index)
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        _touch_drag(d.index, d.position, d.relative)

func _touch_down(index: int, pos: Vector2) -> void:
    for b in _btns:
        if pos.distance_to(b["pos"]) <= float(b["r"]) * 1.15:
            _owner[index] = b["id"]
            _set_button(b["id"], true)
            return
    if pos.x < size.x * 0.42 and pos.y > size.y * 0.2 and _stick_id == -1:
        _stick_id = index
        _owner[index] = "stick"
        _stick_origin = pos
        _stick_pos = pos
        TouchInput.move = Vector2.ZERO
    else:
        _owner[index] = "look"

func _touch_up(index: int) -> void:
    var o: String = _owner.get(index, "")
    _owner.erase(index)
    if o == "stick":
        _stick_id = -1
        TouchInput.move = Vector2.ZERO
    elif o != "look" and o != "":
        _set_button(o, false)

func _touch_drag(index: int, pos: Vector2, rel: Vector2) -> void:
    var o: String = _owner.get(index, "")
    if o == "stick":
        var r := STICK_RADIUS * _u
        var offset := pos - _stick_origin
        if offset.length() > r:
            offset = offset.normalized() * r
        _stick_pos = _stick_origin + offset
        TouchInput.move = offset / r
    elif o == "look":
        TouchInput.look_delta += rel

func _set_button(id: String, pressed: bool) -> void:
    _down[id] = pressed
    if id == "fire":
        TouchInput.fire_held = pressed
    elif id == "aim":
        TouchInput.aim_held = pressed
    if pressed:
        TouchInput.press(id)

func _draw() -> void:
    var op := float(SaveData.get_value("ctrl_opacity"))
    var font := ThemeDB.fallback_font
    for b in _btns:
        var down: bool = _down.get(b["id"], false)
        var a := op + (0.25 if down else 0.0)
        draw_circle(b["pos"], b["r"], Color(0.05, 0.1, 0.25, a * 0.7))
        draw_arc(b["pos"], b["r"], 0.0, TAU, 40, Color(1.0, 0.6, 0.2, minf(a + 0.2, 1.0)), 3.0)
        var fs := int(maxf(14.0, b["r"] * 0.4))
        draw_string(font, b["pos"] + Vector2(-b["r"], fs * 0.35), b["label"],
            HORIZONTAL_ALIGNMENT_CENTER, b["r"] * 2.0, fs, Color(1, 1, 1, minf(a + 0.3, 1.0)))
    if _stick_id != -1:
        draw_circle(_stick_origin, STICK_RADIUS * _u, Color(0.05, 0.1, 0.25, op * 0.6))
        draw_arc(_stick_origin, STICK_RADIUS * _u, 0.0, TAU, 40, Color(1, 1, 1, op), 3.0)
        draw_circle(_stick_pos, 40.0 * _u, Color(1.0, 0.6, 0.2, minf(op + 0.2, 1.0)))
    else:
        var hint := Vector2(190.0 * _u, size.y - 190.0 * _u)
        draw_arc(hint, STICK_RADIUS * _u, 0.0, TAU, 40, Color(1, 1, 1, op * 0.5), 2.0)
    draw_string(font, Vector2(size.x * 0.5 - 60.0, 30.0), "%d FPS" % Engine.get_frames_per_second(),
        HORIZONTAL_ALIGNMENT_CENTER, 120.0, 22, Color(1, 1, 1, 0.8))
    if bool(SaveData.data["show_stats"]):
        var gv = get_tree().get_first_node_in_group("governor")
        if gv != null:
            draw_string(font, Vector2(size.x * 0.5 - 240.0, size.y - 10.0), String(gv.stats_text), HORIZONTAL_ALIGNMENT_CENTER, 480.0, 16, Color(0.8, 1.0, 0.8))
