extends RefCounted
## Shared look for menus: navy panels, saffron borders, rounded buttons.

static func make(font_size: int) -> Theme:
    var t := Theme.new()
    t.default_font_size = font_size
    t.set_color("font_color", "Label", Color(0.95, 0.95, 1.0))
    var fills := {
        "normal": Color(0.05, 0.1, 0.25, 0.92),
        "hover": Color(0.1, 0.18, 0.4, 0.95),
        "pressed": Color(0.9, 0.5, 0.1, 0.95),
        "disabled": Color(0.1, 0.1, 0.15, 0.6),
    }
    for state in fills:
        var sb := StyleBoxFlat.new()
        sb.bg_color = fills[state]
        sb.border_color = Color("ff9933")
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(10)
        sb.set_content_margin_all(10.0)
        t.set_stylebox(state, "Button", sb)
    t.set_color("font_color", "Button", Color.WHITE)
    t.set_color("font_hover_color", "Button", Color.WHITE)
    t.set_color("font_pressed_color", "Button", Color.WHITE)
    var panel := StyleBoxFlat.new()
    panel.bg_color = Color(0.03, 0.06, 0.16, 0.96)
    panel.border_color = Color("138808")
    panel.set_border_width_all(3)
    panel.set_corner_radius_all(14)
    t.set_stylebox("panel", "PanelContainer", panel)
    return t
