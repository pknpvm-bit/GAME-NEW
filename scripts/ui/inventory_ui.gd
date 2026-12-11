extends Control
## Inventory screen (BAG button): equip / drop weapons, use healing, attach attachments.

const WeaponDB := preload("res://scripts/combat/weapon_db.gd")
const UiTheme := preload("res://scripts/core/ui_theme.gd")

var combat
var _content: VBoxContainer

func setup(c) -> void:
    combat = c
    theme = UiTheme.make(24)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    visible = false
    var bg := ColorRect.new()
    bg.color = Color(0.03, 0.06, 0.14, 0.94)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var title := Label.new()
    title.text = "INVENTORY"
    title.position = Vector2(40.0, 30.0)
    title.add_theme_color_override("font_color", Color("ff9933"))
    add_child(title)
    var scroll := ScrollContainer.new()
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll.offset_left = 40.0
    scroll.offset_top = 100.0
    scroll.offset_right = -40.0
    scroll.offset_bottom = -30.0
    add_child(scroll)
    _content = VBoxContainer.new()
    _content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _content.add_theme_constant_override("separation", 8)
    scroll.add_child(_content)
    var close := Button.new()
    close.text = "CLOSE"
    close.anchor_left = 1.0
    close.anchor_right = 1.0
    close.offset_left = -190.0
    close.offset_right = -30.0
    close.offset_top = 30.0
    close.offset_bottom = 94.0
    close.pressed.connect(close_ui)
    add_child(close)

func toggle() -> void:
    if visible:
        close_ui()
    else:
        refresh()
        visible = true
        TouchInput.ui_blocked = true
        TouchInput.move = Vector2.ZERO

func close_ui() -> void:
    visible = false
    TouchInput.ui_blocked = false

func _header(text: String) -> void:
    var l := Label.new()
    l.text = text
    l.add_theme_color_override("font_color", Color("ff9933"))
    _content.add_child(l)

func _row(text: String, btns: Array) -> void:
    var h := HBoxContainer.new()
    var l := Label.new()
    l.text = text
    l.custom_minimum_size = Vector2(640.0, 0.0)
    h.add_child(l)
    for b in btns:
        var bt := Button.new()
        bt.text = b[0]
        bt.custom_minimum_size = Vector2(130.0, 52.0)
        bt.pressed.connect(b[1])
        h.add_child(bt)
    _content.add_child(h)

func refresh() -> void:
    for ch in _content.get_children():
        ch.queue_free()
    var inv = combat.inv
    _header("WEAPONS")
    for i in 4:
        var w = inv.slots[i]
        if w == null:
            _row("%d: (empty)" % (i + 1), [])
            continue
        var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
        var txt := "%d: %s [%s]" % [i + 1, wd["name"], WeaponDB.RARITY_NAMES[w["rarity"]]]
        if wd["type"] != "melee":
            txt += "  %d/%d" % [int(w["ammo"]), inv.mag_size(w)]
            var att: Dictionary = w["att"]
            for k in att:
                txt += "  +" + String(WeaponDB.ATTACH[att[k]]["name"])
        var btns: Array = [["EQUIP", Callable(self, "_do_equip").bind(i)]]
        if i < 3:
            btns.append(["DROP", Callable(self, "_do_drop").bind(i)])
        _row(txt, btns)
    _header("AMMO  (cap %d)" % inv.ammo_cap())
    _row("5.56: %d    7.62: %d    9mm: %d    12g: %d" % [inv.ammo["5.56"], inv.ammo["7.62"], inv.ammo["9mm"], inv.ammo["12g"]], [])
    _header("SUPPLIES")
    _row("Bandage x%d  (+15 HP up to 75, 3 s)" % inv.heal["bandage"], [["USE", Callable(self, "_do_heal").bind("bandage")]])
    _row("Medkit x%d  (full HP, 6 s)" % inv.heal["medkit"], [["USE", Callable(self, "_do_heal").bind("medkit")]])
    _row("Agni Grenades x%d  (NADE button)" % inv.grenades, [])
    if inv.armor_level > 0:
        _row("Armor Lv%d   %d / %d" % [inv.armor_level, int(inv.armor_dur), int(inv.armor_max)], [])
    else:
        _row("Armor: none", [])
    _row("Backpack Lv%d" % inv.backpack, [])
    _header("ATTACHMENTS IN BAG  (attach to equipped weapon)")
    if inv.bag_att.is_empty():
        _row("(none)", [])
    for idx in inv.bag_att.size():
        _row(String(WeaponDB.ATTACH[inv.bag_att[idx]]["name"]), [["ATTACH", Callable(self, "_do_attach").bind(idx)]])

func _do_equip(i: int) -> void:
    combat.equip(i)
    refresh()

func _do_drop(i: int) -> void:
    combat.drop_slot(i)
    refresh()

func _do_heal(id: String) -> void:
    combat.use_heal(id)
    close_ui()

func _do_attach(idx: int) -> void:
    combat.attach_bag(idx)
    refresh()
