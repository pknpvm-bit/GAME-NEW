extends Control
## Main menu. PLAY and several entries are honest "coming in Phase N" stubs.

const ARENA := "res://scenes/test_arena.tscn"
const AssetLib := preload("res://scripts/assets/asset_lib.gd")
const UiTheme := preload("res://scripts/core/ui_theme.gd")

var _msg: Label
var _settings: CenterContainer
var _msg_timer: SceneTreeTimer

func _ready() -> void:
    TouchInput.reset()
    theme = UiTheme.make(28)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_background()
    _build_menu()
    _build_settings()

func _build_background() -> void:
    var bg := ColorRect.new()
    bg.color = Color("0b1a3a")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var colors := [Color("ff9933"), Color.WHITE, Color("138808")]
    for i in 3:
        var s := ColorRect.new()
        s.color = colors[i]
        s.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        s.offset_top = i * 10.0
        s.offset_bottom = i * 10.0 + 10.0
        add_child(s)

func _build_menu() -> void:
    var title := Label.new()
    title.text = "BHARAT BATTLE ROYALE"
    title.add_theme_font_size_override("font_size", 56)
    title.add_theme_color_override("font_color", Color("ff9933"))
    title.position = Vector2(60.0, 45.0)
    add_child(title)

    var sub := Label.new()
    sub.text = "Offline  |  50 combatants  |  Build %s" % Game.VERSION
    sub.add_theme_font_size_override("font_size", 22)
    sub.position = Vector2(64.0, 120.0)
    add_child(sub)

    var al := Label.new()
    al.text = "3D models found: " + AssetLib.report()
    al.add_theme_font_size_override("font_size", 18)
    al.position = Vector2(64.0, 146.0)
    add_child(al)
    var st: Dictionary = SaveData.data["stats"]
    var sl := Label.new()
    sl.text = "Matches %d   Wins %d   Kills %d   Best rank #%d" % [int(st["matches"]), int(st["wins"]), int(st["kills"]), int(st["best_rank"])]
    sl.add_theme_font_size_override("font_size", 20)
    sl.add_theme_color_override("font_color", Color("ffd27f"))
    sl.position = Vector2(520.0, 120.0)
    add_child(sl)

    var box := VBoxContainer.new()
    box.position = Vector2(60.0, 170.0)
    box.add_theme_constant_override("separation", 8)
    add_child(box)

    var items := [
        ["PLAY", _on_play],
        ["CHARACTER", func() -> void: _soon("Character selection", "Phase 8")],
        ["INVENTORY", func() -> void: _soon("Inventory", "Phase 4")],
        ["MISSIONS", func() -> void: _soon("Missions", "the local progression phase")],
        ["ACHIEVEMENTS", func() -> void: _soon("Achievements", "the local progression phase")],
        ["SETTINGS", _on_settings],
        ["PRACTICE MODE", _on_practice],
    ]
    for it in items:
        var b := Button.new()
        b.text = it[0]
        b.custom_minimum_size = Vector2(360.0, 56.0)
        b.pressed.connect(it[1])
        box.add_child(b)

    _msg = Label.new()
    _msg.autowrap_mode = TextServer.AUTOWRAP_WORD
    _msg.custom_minimum_size = Vector2(620.0, 0.0)
    _msg.position = Vector2(520.0, 200.0)
    _msg.add_theme_color_override("font_color", Color("ffd27f"))
    add_child(_msg)

func _show_msg(text: String) -> void:
    _msg.text = text
    _msg_timer = get_tree().create_timer(4.0)
    _msg_timer.timeout.connect(func() -> void: _msg.text = "")

func _soon(what: String, phase: String) -> void:
    _show_msg("%s is not built yet. Planned for %s." % [what, phase])

func _on_play() -> void:
    get_tree().change_scene_to_file("res://scenes/world.tscn")

func _on_practice() -> void:
    get_tree().change_scene_to_file(ARENA)

func _on_settings() -> void:
    _settings.visible = true

func _build_settings() -> void:
    _settings = CenterContainer.new()
    _settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _settings.visible = false
    add_child(_settings)
    var panel := PanelContainer.new()
    _settings.add_child(panel)
    var margin := MarginContainer.new()
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 24)
    panel.add_child(margin)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    margin.add_child(col)

    var head := Label.new()
    head.text = "SETTINGS"
    head.add_theme_color_override("font_color", Color("ff9933"))
    col.add_child(head)

    var gl := Label.new()
    gl.text = "Graphics quality"
    col.add_child(gl)
    var row := HBoxContainer.new()
    col.add_child(row)
    var group := ButtonGroup.new()
    var names := ["LOW", "MEDIUM", "HIGH"]
    for i in 3:
        var b := Button.new()
        b.text = names[i]
        b.toggle_mode = true
        b.button_group = group
        b.custom_minimum_size = Vector2(160.0, 52.0)
        b.button_pressed = (Game.graphics_quality == i)
        b.pressed.connect(_set_graphics.bind(i))
        row.add_child(b)

    _add_slider(col, "Control size", "ctrl_scale", 0.7, 1.3, 0.05)
    _add_slider(col, "Control opacity", "ctrl_opacity", 0.2, 1.0, 0.05)
    _add_slider(col, "Camera sensitivity", "look_sens", 0.1, 0.6, 0.01)
    _add_slider(col, "Sound volume", "volume", 0.0, 1.0, 0.05)
    var ck1 := CheckButton.new()
    ck1.text = "Auto performance mode"
    ck1.button_pressed = bool(SaveData.data["auto_quality"])
    ck1.toggled.connect(func(on: bool) -> void: SaveData.data["auto_quality"] = on)
    col.add_child(ck1)
    var ck2 := CheckButton.new()
    ck2.text = "Show performance stats"
    ck2.button_pressed = bool(SaveData.data["show_stats"])
    ck2.toggled.connect(func(on: bool) -> void: SaveData.data["show_stats"] = on)
    col.add_child(ck2)

    var close := Button.new()
    close.text = "CLOSE"
    close.custom_minimum_size = Vector2(0.0, 56.0)
    close.pressed.connect(_close_settings)
    col.add_child(close)

func _add_slider(parent: Control, title: String, key: String, mn: float, mx: float, step: float) -> void:
    var l := Label.new()
    l.text = title
    parent.add_child(l)
    var s := HSlider.new()
    s.min_value = mn
    s.max_value = mx
    s.step = step
    s.value = float(SaveData.get_value(key))
    s.custom_minimum_size = Vector2(520.0, 44.0)
    s.value_changed.connect(func(v: float) -> void: SaveData.data[key] = v)
    s.drag_ended.connect(func(_changed: bool) -> void: SaveData.save_data())
    parent.add_child(s)

func _set_graphics(level: int) -> void:
    Game.graphics_quality = level
    SaveData.data["graphics"] = level
    SaveData.save_data()

func _close_settings() -> void:
    SaveData.save_data()
    _settings.visible = false
