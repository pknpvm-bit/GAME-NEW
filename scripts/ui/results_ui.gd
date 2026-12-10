extends Control
## End-of-match screen: VICTORY or DEFEAT with match statistics.

const UiTheme := preload("res://scripts/core/ui_theme.gd")

func show_result(rec: Dictionary) -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    theme = UiTheme.make(28)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    var bg := ColorRect.new()
    bg.color = Color(0.02, 0.04, 0.1, 0.92)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    center.add_child(col)
    var won: bool = rec["won"]
    var title := Label.new()
    title.text = "VICTORY - BHARAT CHAMPION!" if won else "DEFEAT"
    title.add_theme_font_size_override("font_size", 56)
    title.add_theme_color_override("font_color", Color("ffcc33") if won else Color("e04b3a"))
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(title)
    var secs := int(float(rec["time"]))
    var lines := [
        "Rank  #%d / %d" % [int(rec["rank"]), Game.TOTAL_COMBATANTS],
        "Survived  %d:%02d" % [secs / 60, secs % 60],
        "Eliminations  %d" % int(rec["kills"]),
        "Damage dealt  %d" % int(rec["damage"]),
        "Accuracy  %d%%" % int(float(rec["accuracy"]) * 100.0),
        "Revive  " + ("used" if bool(rec["revive_used"]) else "not used"),
    ]
    for l in lines:
        var lb := Label.new()
        lb.text = l
        lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        col.add_child(lb)
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 20)
    col.add_child(row)
    var again := Button.new()
    again.text = "PLAY AGAIN"
    again.custom_minimum_size = Vector2(240.0, 64.0)
    again.pressed.connect(_again)
    row.add_child(again)
    var menu := Button.new()
    menu.text = "MAIN MENU"
    menu.custom_minimum_size = Vector2(240.0, 64.0)
    menu.pressed.connect(_menu)
    row.add_child(menu)

func _leave(path: String) -> void:
    get_tree().paused = false
    TouchInput.reset()
    get_tree().change_scene_to_file(path)

func _again() -> void:
    _leave("res://scenes/world.tscn")

func _menu() -> void:
    _leave("res://scenes/main_menu.tscn")
