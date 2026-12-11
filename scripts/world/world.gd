extends Node3D
## Phase 3 map preview: full terrain, roads, bridges, zones, props. No enemies or loot items yet.

const MapData := preload("res://scripts/world/map_data.gd")
const BuildCtx := preload("res://scripts/world/build_ctx.gd")
const ColliderScript := preload("res://scripts/world/collider_batch.gd")
const TerrainBuilder := preload("res://scripts/world/terrain_builder.gd")
const RoadBuilder := preload("res://scripts/world/road_builder.gd")
const ZoneBuilder := preload("res://scripts/world/zone_builder.gd")
const NatureBuilder := preload("res://scripts/world/nature_builder.gd")
const EnvSetup := preload("res://scripts/world/env_setup.gd")
const OverlayScript := preload("res://scripts/world/map_overlay.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const HudScript := preload("res://scripts/controls/mobile_hud.gd")
const GameplaySetup := preload("res://scripts/combat/gameplay_setup.gd")
const ResultsScript := preload("res://scripts/ui/results_ui.gd")
const DropScript := preload("res://scripts/world/drop_sequence.gd")
const WeatherScript := preload("res://scripts/world/weather.gd")
const GovernorScript := preload("res://scripts/core/perf_governor.gd")
const FeaturesScript := preload("res://scripts/world/match_features.gd")
const MENU := "res://scenes/main_menu.tscn"
const SPAWN_XZ := Vector2(150.0, 70.0)

const NOT_YET := {}

var _player: CharacterBody3D
var _overlay: Control
var _toast: Label
var _toast_left := 0.0
var _features

func _ready() -> void:
    Game.map_layout = randi_range(0, 2)
    MapData.set_layout(Game.map_layout)
    var layer := CanvasLayer.new()
    add_child(layer)
    var loading := Label.new()
    loading.text = "Building map..."
    loading.add_theme_font_size_override("font_size", 40)
    loading.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    layer.add_child(loading)
    await get_tree().process_frame
    await get_tree().process_frame

    EnvSetup.apply(self, true)
    var colliders := Node3D.new()
    colliders.set_script(ColliderScript)
    add_child(colliders)
    var ctx = BuildCtx.new(colliders)
    loading.text = "Building terrain..."
    await get_tree().process_frame
    TerrainBuilder.build(self)
    loading.text = "Building roads and bridges..."
    await get_tree().process_frame
    RoadBuilder.build(ctx, self)
    loading.text = "Building towns and bases..."
    await get_tree().process_frame
    ZoneBuilder.build_all(ctx)
    loading.text = "Planting forests..."
    await get_tree().process_frame
    NatureBuilder.build_all(ctx)
    loading.text = "Finishing..."
    await get_tree().process_frame
    ctx.build_all(self)

    _player = CharacterBody3D.new()
    _player.set_script(PlayerScript)
    _player.position = Vector3(SPAWN_XZ.x, MapData.height_at(SPAWN_XZ.x, SPAWN_XZ.y) + 1.0, SPAWN_XZ.y)
    add_child(_player)
    var cam := get_viewport().get_camera_3d()
    if cam != null:
        cam.far = 1000.0

    var hud_layer := CanvasLayer.new()
    add_child(hud_layer)
    var hud := Control.new()
    hud.set_script(HudScript)
    hud_layer.add_child(hud)

    _toast = Label.new()
    _toast.add_theme_font_size_override("font_size", 30)
    _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast.custom_minimum_size = Vector2(700.0, 0.0)
    _toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    _toast.offset_top = 110.0
    _toast.offset_bottom = 150.0
    hud_layer.add_child(_toast)
    var gp := GameplaySetup.attach(self, _player, hud_layer, ctx.loot, ctx.cover, false)
    gp.connect("toast", _show_toast)
    var mgr := GameplaySetup.attach_ai(self, gp, ctx.loot, ctx.cover, false)
    mgr.connect("feed", _show_toast)
    mgr.connect("match_ended", _on_match_ended)
    _features = Node3D.new()
    _features.set_script(FeaturesScript)
    add_child(_features)
    _features.call("setup", _player, gp, mgr, ctx.loot, Callable(self, "_show_toast"))

    var map_layer := CanvasLayer.new()
    map_layer.layer = 5
    add_child(map_layer)
    _overlay = Control.new()
    _overlay.set_script(OverlayScript)
    map_layer.add_child(_overlay)
    _overlay.call("setup", _player, ctx.loot, Callable(self, "_teleport"), Callable(self, "_close_map"))
    loading.queue_free()
    print("Map built: %d loot points, %d cover points" % [ctx.loot.size(), ctx.cover.size()])

    # the player chooses where to land
    _show_toast("Choose where you want to land")
    _overlay.call("set_mode", "select", "CHOOSE YOUR LANDING SPOT  -  tap the map   (CLOSE = random spot)")
    _overlay.visible = true
    TouchInput.ui_blocked = true
    var pick: Vector2 = await Signal(_overlay, "picked")
    TouchInput.ui_blocked = false

    var drop := Node3D.new()
    drop.set_script(DropScript)
    add_child(drop)
    drop.call("setup", _player, gp, pick)
    mgr.set("drop", drop)
    var weather := Node3D.new()
    weather.set_script(WeatherScript)
    add_child(weather)
    weather.call("setup", _player)
    _show_toast("Jump from the plane!   Weather: " + String(weather.get("kind")))
    var gov := Node.new()
    gov.set_script(GovernorScript)
    add_child(gov)
    gov.call("setup", mgr)
    await get_tree().physics_frame
    await get_tree().physics_frame
    var bot_count := 19 if Game.match_mode == 1 else (9 if Game.match_mode == 2 else 49)
    mgr.call("spawn_bots", bot_count, pick)
    mgr.call("start_match")
    _show_toast("Mode: " + String(Game.MATCH_MODES[Game.match_mode]))
    TouchInput.action_pressed.connect(_on_action)

func _exit_tree() -> void:
    TouchInput.reset()
    if get_tree() != null:
        get_tree().paused = false

func _process(delta: float) -> void:
    if _toast != null and _toast_left > 0.0:
        _toast_left -= delta
        _toast.modulate.a = clampf(_toast_left, 0.0, 1.0)
    if _player != null and _player.global_position.y < -30.0:
        _teleport(SPAWN_XZ.x, SPAWN_XZ.y)

func _show_toast(text: String) -> void:
    _toast.text = text
    _toast_left = 3.0
    _toast.modulate.a = 1.0

func _teleport(x: float, z: float) -> void:
    _player.global_position = Vector3(x, MapData.height_at(x, z) + 2.0, z)
    _player.velocity = Vector3.ZERO

func _close_map() -> void:
    _overlay.visible = false
    TouchInput.ui_blocked = false

func _on_action(action: String) -> void:
    if _features != null and _features.call("handle_action", action):
        return
    if action == "menu":
        get_tree().change_scene_to_file(MENU)
    elif action == "map":
        _overlay.call("set_mode", "debug" if Game.DEBUG_TELEPORT else "view", "MAP   -   while you are in the air, tap to move your landing marker")
        _overlay.visible = not _overlay.visible
        TouchInput.ui_blocked = _overlay.visible
        if _overlay.visible:
            TouchInput.move = Vector2.ZERO
    elif NOT_YET.has(action):
        _show_toast(NOT_YET[action])

func _on_match_ended(rec: Dictionary) -> void:
    SaveData.record_match(rec)
    await get_tree().create_timer(2.5 if not bool(rec["won"]) else 1.5).timeout
    var layer := CanvasLayer.new()
    layer.layer = 20
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(layer)
    var ui := Control.new()
    ui.set_script(ResultsScript)
    layer.add_child(ui)
    ui.call("show_result", rec)
    TouchInput.ui_blocked = true
    TouchInput.move = Vector2.ZERO
    get_tree().paused = true
