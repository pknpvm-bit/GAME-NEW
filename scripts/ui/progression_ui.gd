extends Control
## Offline mission and achievement panels.

const UiTheme := preload("res://scripts/core/ui_theme.gd")
var _mode := "missions"
var _body: VBoxContainer
var _coins: Label
var _section := "daily"

func open(mode: String) -> void:
    _mode = mode
    theme = UiTheme.make(24)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var bg := ColorRect.new()
    bg.color = Color(0.025, 0.055, 0.12, 0.98)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 48)
    margin.add_theme_constant_override("margin_right", 48)
    margin.add_theme_constant_override("margin_top", 28)
    margin.add_theme_constant_override("margin_bottom", 28)
    add_child(margin)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 12)
    margin.add_child(col)
    var top := HBoxContainer.new()
    col.add_child(top)
    var title := Label.new()
    title.text = "MISSIONS" if mode == "missions" else "ACHIEVEMENTS"
    title.add_theme_font_size_override("font_size", 38)
    title.add_theme_color_override("font_color", Color("ffb34d"))
    top.add_child(title)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(spacer)
    _coins = Label.new()
    _coins.text = "COINS  %d" % int(SaveData.data["coins"])
    top.add_child(_coins)
    if _mode == "missions":
        var tabs := HBoxContainer.new()
        col.add_child(tabs)
        for pair in [["DAILY", "daily"], ["WEEKLY", "weekly"], ["CAREER", "career"]]:
            var tab := Button.new()
            tab.text = pair[0]
            tab.pressed.connect(_set_section.bind(String(pair[1])))
            tabs.add_child(tab)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(scroll)
    _body = VBoxContainer.new()
    _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _body.add_theme_constant_override("separation", 10)
    scroll.add_child(_body)
    _populate()
    var close := Button.new()
    close.text = "BACK TO MENU"
    close.custom_minimum_size.y = 54
    close.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
    col.add_child(close)

func _populate() -> void:
    if _mode == "missions":
        var defs: Array = SaveData.DAILY_DEFS if _section == "daily" else (SaveData.WEEKLY_DEFS if _section == "weekly" else SaveData.MISSION_DEFS)
        for m in defs:
            var row := PanelContainer.new()
            _body.add_child(row)
            var line := HBoxContainer.new()
            line.add_theme_constant_override("separation", 14)
            row.add_child(line)
            var text_col := VBoxContainer.new()
            text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            line.add_child(text_col)
            var title := Label.new()
            title.text = "%s   (+%d COINS)" % [m.title, int(m.reward)]
            title.add_theme_font_size_override("font_size", 22)
            text_col.add_child(title)
            var desc := Label.new()
            var status := SaveData.mission_status(m) if _section == "career" else SaveData.challenge_status(m, _section == "weekly")
            desc.text = "%s     %s" % [m.desc, status]
            desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            text_col.add_child(desc)
            if status == "COMPLETE - CLAIM REWARD":
                var claim := Button.new()
                claim.text = "CLAIM"
                if _section == "career":
                    claim.pressed.connect(_claim.bind(String(m.id)))
                else:
                    claim.pressed.connect(_claim_challenge.bind(String(m.id), _section == "weekly"))
                line.add_child(claim)
    else:
        for a in SaveData.ACHIEVEMENT_DEFS:
            var row := PanelContainer.new()
            _body.add_child(row)
            var label := Label.new()
            var unlocked: bool = SaveData.data["achievement_unlocked"].has(a.id)
            label.text = ("★  " if unlocked else "🔒  ") + String(a.title) + " — " + String(a.desc) + ("  [UNLOCKED]" if unlocked else "  [LOCKED]")
            label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            label.add_theme_font_size_override("font_size", 20)
            row.add_child(label)

func _claim(id: String) -> void:
    if SaveData.claim_mission(id):
        for c in _body.get_children(): c.queue_free()
        _populate()
        _coins.text = "COINS  %d" % int(SaveData.data["coins"])

func _set_section(section: String) -> void:
    _section = section
    for c in _body.get_children(): c.queue_free()
    _populate()

func _claim_challenge(id: String, weekly: bool) -> void:
    if SaveData.claim_challenge(id, weekly):
        for c in _body.get_children(): c.queue_free()
        _populate()
        _coins.text = "COINS  %d" % int(SaveData.data["coins"])
