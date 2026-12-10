extends Node3D
## Phase 2 test arena: flat ground, crates, stairs, wall. Used by PRACTICE MODE for now.
## The real map comes in Phase 3.

const PlayerScript := preload("res://scripts/player/player.gd")
const HudScript := preload("res://scripts/controls/mobile_hud.gd")
const GameplaySetup := preload("res://scripts/combat/gameplay_setup.gd")
const MENU := "res://scenes/main_menu.tscn"

const NOT_YET := {
    "map": "Map: use PLAY (full map)",
}

var _toast: Label
var _toast_left := 0.0

func _ready() -> void:
    _build_environment()
    _build_ground()
    _build_props()

    var player := CharacterBody3D.new()
    player.set_script(PlayerScript)
    player.position = Vector3(0.0, 0.1, 0.0)
    add_child(player)

    var layer := CanvasLayer.new()
    add_child(layer)
    var hud := Control.new()
    hud.set_script(HudScript)
    layer.add_child(hud)

    _toast = Label.new()
    _toast.add_theme_font_size_override("font_size", 30)
    _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast.custom_minimum_size = Vector2(700.0, 0.0)
    _toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    _toast.offset_top = 110.0
    _toast.offset_bottom = 150.0
    _toast.modulate.a = 0.0
    layer.add_child(_toast)
    var gp := GameplaySetup.attach(self, player, layer, [], [], true)
    gp.connect("toast", _show_toast)
    var mgr := GameplaySetup.attach_ai(self, gp, [], [], true)
    mgr.connect("feed", _show_toast)
    mgr.call("spawn_practice_bots", 4)

    TouchInput.action_pressed.connect(_on_action)

func _exit_tree() -> void:
    TouchInput.reset()

func _process(delta: float) -> void:
    if _toast_left > 0.0:
        _toast_left -= delta
        _toast.modulate.a = clampf(_toast_left, 0.0, 1.0)

func _on_action(action: String) -> void:
    if action == "menu":
        get_tree().change_scene_to_file(MENU)
    elif NOT_YET.has(action):
        _toast.text = NOT_YET[action]
        _toast_left = 2.0
        _toast.modulate.a = 1.0

func _build_environment() -> void:
    var env := Environment.new()
    var sky := Sky.new()
    sky.sky_material = ProceduralSkyMaterial.new()
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
    sun.shadow_enabled = Game.graphics_quality >= Game.Graphics.MEDIUM
    sun.directional_shadow_max_distance = 60.0
    add_child(sun)

    if Game.graphics_quality == Game.Graphics.HIGH:
        get_viewport().msaa_3d = Viewport.MSAA_2X
    else:
        get_viewport().msaa_3d = Viewport.MSAA_DISABLED

func _build_ground() -> void:
    _add_block(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0), Color("5a8f3c"))

func _build_props() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 42
    for i in 30:
        var ang := rng.randf() * TAU
        var dist := rng.randf_range(8.0, 45.0)
        var s := rng.randf_range(1.0, 3.0)
        var h := rng.randf_range(1.0, 2.5)
        _add_block(Vector3(cos(ang) * dist, h * 0.5, sin(ang) * dist), Vector3(s, h, s),
            Color(0.55 + rng.randf() * 0.2, 0.4, 0.25))
    for i in 5:
        var step_h := 0.4 * float(i + 1)
        _add_block(Vector3(8.0, step_h * 0.5, -6.0 - float(i) * 1.5), Vector3(4.0, step_h, 1.5), Color("9a9a9a"))
    _add_block(Vector3(-10.0, 1.5, -8.0), Vector3(12.0, 3.0, 0.5), Color("b5651d"))

func _add_block(pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.position = pos
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mi.material_override = mat
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    body.add_child(mi)
    body.add_child(cs)
    add_child(body)

func _show_toast(text: String) -> void:
    _toast.text = text
    _toast_left = 2.0
    _toast.modulate.a = 1.0
