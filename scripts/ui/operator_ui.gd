extends Control
## Choose an offline operator outfit. Cosmetic only; no gameplay advantage.

const UiTheme := preload("res://scripts/core/ui_theme.gd")
const NAMES := ["TRICOLOR GUARD", "DESERT RAIDER", "NIGHT OPS", "FOREST SENTINEL", "ARCTIC STRIKE", "CRIMSON VANGUARD"]
const DESCS := ["Classic saffron, white and green field uniform.", "Sand-tone tactical outfit.", "Dark urban tactical outfit.", "Forest camouflage outfit.", "Blue-grey cold weather outfit.", "Crimson assault outfit."]

func open() -> void:
    theme = UiTheme.make(26)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var bg := ColorRect.new()
    bg.color = Color(0.025, 0.055, 0.12, 0.98)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var col := VBoxContainer.new()
    col.custom_minimum_size = Vector2(650, 0)
    col.add_theme_constant_override("separation", 12)
    center.add_child(col)
    var head := Label.new()
    head.text = "CHOOSE YOUR OPERATOR"
    head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    head.add_theme_font_size_override("font_size", 34)
    head.add_theme_color_override("font_color", Color("ffb34d"))
    col.add_child(head)
    var current := Label.new()
    current.text = "Selected: " + NAMES[int(SaveData.data["operator"]) % NAMES.size()]
    current.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(current)
    for i in NAMES.size():
        var b := Button.new()
        b.text = NAMES[i] + "\n" + DESCS[i]
        b.toggle_mode = true
        b.custom_minimum_size = Vector2(0, 72)
        b.button_pressed = int(SaveData.data["operator"]) == i
        b.pressed.connect(_select.bind(i, current))
        col.add_child(b)
    var close := Button.new()
    close.text = "BACK TO MENU"
    close.custom_minimum_size.y = 56
    close.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
    col.add_child(close)

func _select(index: int, label: Label) -> void:
    SaveData.data["operator"] = index
    SaveData.save_data()
    label.text = "Selected: " + NAMES[index] + " — saved"
