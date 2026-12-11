extends Control
## Minimal combat HUD (Phase 8 will restyle it): crosshair, hit marker, health/armor, weapon + ammo,
## reload/heal progress, pickup prompt, damage flash.

const WeaponDB := preload("res://scripts/combat/weapon_db.gd")

var combat
var _hit_t := 0.0
var _hit_head := false
var _hit_kill := false

func setup(c) -> void:
    combat = c
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    c.hit_marker.connect(_on_hit)

func _on_hit(head: bool, kill: bool) -> void:
    _hit_t = 0.18
    _hit_head = head
    _hit_kill = kill

func _process(delta: float) -> void:
    _hit_t = maxf(0.0, _hit_t - delta)
    queue_redraw()

func _draw() -> void:
    if combat == null:
        return
    var font := ThemeDB.fallback_font
    var inv = combat.inv
    var cx := size.x * 0.5
    var cy := size.y * 0.5
    var since := Time.get_ticks_msec() / 1000.0 - float(combat.last_damage_t)
    if since < 0.4:
        draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.0, 0.0, (0.4 - since) * 0.5))
    # crosshair
    var gap := 6.0 + float(combat.heat) * 3.0
    var cc := Color(1, 1, 1, 0.9)
    draw_line(Vector2(cx - gap - 10.0, cy), Vector2(cx - gap, cy), cc, 2.0)
    draw_line(Vector2(cx + gap, cy), Vector2(cx + gap + 10.0, cy), cc, 2.0)
    draw_line(Vector2(cx, cy - gap - 10.0), Vector2(cx, cy - gap), cc, 2.0)
    draw_line(Vector2(cx, cy + gap), Vector2(cx, cy + gap + 10.0), cc, 2.0)
    if _hit_t > 0.0:
        var hc := Color(1.0, 0.2, 0.2) if _hit_kill else (Color(1.0, 0.85, 0.2) if _hit_head else Color(1, 1, 1))
        for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
            draw_line(Vector2(cx, cy) + s * 10.0, Vector2(cx, cy) + s * 20.0, hc, 3.0)
    # health + armor
    var hp := clampf(float(combat.health) / 100.0, 0.0, 1.0)
    draw_rect(Rect2(cx - 150.0, 48.0, 300.0, 16.0), Color(0, 0, 0, 0.6))
    draw_rect(Rect2(cx - 150.0, 48.0, 300.0 * hp, 16.0), Color(0.25, 0.8, 0.3))
    if float(inv.armor_max) > 0.0:
        var ar := clampf(float(inv.armor_dur) / float(inv.armor_max), 0.0, 1.0)
        draw_rect(Rect2(cx - 150.0, 68.0, 300.0, 8.0), Color(0, 0, 0, 0.6))
        draw_rect(Rect2(cx - 150.0, 68.0, 300.0 * ar, 8.0), Color(0.3, 0.55, 0.95))
    draw_string(font, Vector2(cx - 150.0, 44.0), "HP %d   ARMOR Lv%d" % [int(combat.health), int(inv.armor_level)], HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, Color(1, 1, 1))
    # weapon + ammo
    var w: Dictionary = inv.current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    var line := String(wd["name"])
    if wd["type"] != "melee":
        line += "   %d / %d" % [int(w["ammo"]), int(inv.ammo[wd["ammo"]])]
    draw_string(font, Vector2(20.0, 150.0), line, HORIZONTAL_ALIGNMENT_LEFT, 400.0, 26, WeaponDB.RARITY_COLORS[w["rarity"]])
    for i in 4:
        var r := Rect2(20.0 + 46.0 * float(i), 168.0, 38.0, 24.0)
        var filled: bool = inv.slots[i] != null
        draw_rect(r, Color(1, 1, 1, 0.5) if filled else Color(0, 0, 0, 0.4))
        if i == int(inv.cur):
            draw_rect(r, Color(1.0, 0.6, 0.2), false, 3.0)
    draw_string(font, Vector2(20.0, 218.0), "Bandage %d   Medkit %d   Nade %d" % [int(inv.heal["bandage"]), int(inv.heal["medkit"]), int(inv.grenades)], HORIZONTAL_ALIGNMENT_LEFT, 500.0, 20, Color(1, 1, 1, 0.9))
    # progress bars
    var left := 0.0
    var total := 1.0
    var label := ""
    if float(combat.reload_left) > 0.0:
        left = float(combat.reload_left)
        total = float(combat.reload_total)
        label = "RELOADING"
    elif float(combat.heal_left) > 0.0:
        left = float(combat.heal_left)
        total = float(combat.heal_total)
        label = "HEALING"
    if left > 0.0:
        draw_rect(Rect2(cx - 80.0, cy + 70.0, 160.0, 10.0), Color(0, 0, 0, 0.6))
        draw_rect(Rect2(cx - 80.0, cy + 70.0, 160.0 * (1.0 - left / total), 10.0), Color(1.0, 0.7, 0.2))
        draw_string(font, Vector2(cx - 80.0, cy + 64.0), label, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 16, Color(1, 1, 1))
    if String(combat.prompt) != "":
        draw_string(font, Vector2(cx - 200.0, cy + 120.0), "USE: " + String(combat.prompt), HORIZONTAL_ALIGNMENT_CENTER, 400.0, 22, Color(1.0, 0.9, 0.4))
    var mm = get_tree().get_first_node_in_group("match")
    if mm != null:
        draw_string(font, Vector2(cx - 150.0, 100.0), "ALIVE %d     KILLS %d" % [int(mm.alive), int(combat.kills)], HORIZONTAL_ALIGNMENT_CENTER, 300.0, 20, Color(1.0, 0.95, 0.7))
        var ppos: Vector3 = combat.player.global_position
        draw_string(font, Vector2(cx - 200.0, 122.0), String(mm.zone_text), HORIZONTAL_ALIGNMENT_CENTER, 400.0, 18, Color(0.6, 0.8, 1.0))
        if bool(mm.zone_enabled):
            var cur: Vector2 = mm.zone_center
            var gc: Vector2 = mm.goal_center
            if Vector2(ppos.x, ppos.z).distance_to(cur) > float(mm.zone_radius):
                draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.3, 1.0, 0.12))
                draw_string(font, Vector2(cx - 220.0, 144.0), "OUTSIDE THE SAFE ZONE - MOVE IN!", HORIZONTAL_ALIGNMENT_CENTER, 440.0, 20, Color(1.0, 0.4, 0.3))
            var to := gc - Vector2(ppos.x, ppos.z)
            var yaw: float = combat.player.yaw
            var ang := Vector2(-sin(yaw), -cos(yaw)).angle_to(to)
            var ac := Vector2(cx + 215.0, 62.0)
            var dir := Vector2(sin(ang), -cos(ang))
            var perp := Vector2(cos(ang), sin(ang))
            draw_colored_polygon(PackedVector2Array([ac + dir * 16.0, ac - dir * 10.0 + perp * 9.0, ac - dir * 10.0 - perp * 9.0]), Color(0.4, 0.7, 1.0))
            draw_string(font, Vector2(ac.x - 40.0, ac.y + 36.0), "%d m" % int(to.length()), HORIZONTAL_ALIGNMENT_CENTER, 80.0, 16, Color(0.8, 0.9, 1.0))
    var rv := "REVIVE: 1 available" if int(combat.revives_left) > 0 else "REVIVE: used"
    draw_string(font, Vector2(20.0, 246.0), rv, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 20, Color(1.0, 0.85, 0.4) if int(combat.revives_left) > 0 else Color(0.7, 0.7, 0.7))
    if float(combat.revive_t) > 0.0:
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.0, 0.0, 0.35))
        draw_string(font, Vector2(cx - 300.0, cy - 60.0), "DOWNED - REVIVING IN %d" % int(ceil(float(combat.revive_t))), HORIZONTAL_ALIGNMENT_CENTER, 600.0, 40, Color(1.0, 0.85, 0.85))
    var dp = get_tree().get_first_node_in_group("drop")
    if dp != null and bool(dp.active):
        draw_rect(Rect2(cx - 340.0, 160.0, 680.0, 44.0), Color(0, 0, 0, 0.55))
        draw_string(font, Vector2(cx - 330.0, 190.0), String(dp.info_text), HORIZONTAL_ALIGNMENT_CENTER, 660.0, 22, Color(1.0, 0.95, 0.7))
    if float(combat.health) < 30.0 and not bool(combat.dead):
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.0, 0.0, 0.12 + 0.08 * sin(Time.get_ticks_msec() / 150.0)))
    if bool(SaveData.data["show_stats"]) and mm != null:
        var names := ["LOOT", "TRAVEL", "INVESTIGATE", "ENGAGE", "COVER", "FLANK", "RETREAT", "HEAL", "REGROUP", "WAIT", "DEAD"]
        var pp2: Vector3 = combat.player.global_position
        var shown := 0
        var rows: Array = []
        for b in mm.bots:
            if bool(b.dead):
                continue
            rows.append([b.global_position.distance_to(pp2), b])
        rows.sort_custom(func(a, c): return a[0] < c[0])
        for r in rows:
            if shown >= 3:
                break
            var bb = r[1]
            var w: Dictionary = bb.inv.current()
            var line := "%s %s  sees:%s  d=%d  ammo %d" % [String(bb.bot_name), names[int(bb.state)], "Y" if bool(bb._target_visible) else "n", int(r[0]), int(w["ammo"])]
            draw_string(font, Vector2(20.0, 276.0 + 20.0 * float(shown)), line, HORIZONTAL_ALIGNMENT_LEFT, 600.0, 16, Color(1.0, 0.8, 0.8))
            shown += 1
