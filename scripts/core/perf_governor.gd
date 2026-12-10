extends Node
## Watches the frame rate and trades detail for speed on weak phones (shadows, draw distance,
## bot update distance, tree range). Also builds the stats line shown when "Show performance
## stats" is on, and prints PERF lines to the log (used by the CI smoke test).

const EnvSetup := preload("res://scripts/world/env_setup.gd")
const FACTORS := [1.0, 0.75, 0.55, 0.4]

var stats_text := ""
var tier := 0
var manager

var _acc := 0.0
var _frames := 0
var _good := 0
var _stat_t := 0.0
var _warm := 10.0
var _base_shadow := true

func setup(mgr) -> void:
    add_to_group("governor")
    manager = mgr
    var sun := EnvSetup.last_sun
    if sun != null:
        _base_shadow = sun.shadow_enabled

func _process(delta: float) -> void:
    _stat_t += delta
    if _stat_t >= 1.0:
        _stat_t = 0.0
        stats_text = "%d FPS  draw %d  nodes %d  tier %d" % [
            int(Engine.get_frames_per_second()),
            int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
            int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
            tier]
    if _warm > 0.0:
        _warm -= delta
        return
    _acc += delta
    _frames += 1
    if _acc < 3.0:
        return
    var fps := float(_frames) / _acc
    _acc = 0.0
    _frames = 0
    print("PERF fps=%.1f tier=%d nodes=%d objects=%d static_mem_mb=%d" % [
        fps, tier, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
        int(Performance.get_monitor(Performance.OBJECT_COUNT)),
        int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
    if not bool(SaveData.data["auto_quality"]):
        return
    if fps < 28.0 and tier < 3:
        tier += 1
        _good = 0
        _apply()
    elif fps > 54.0 and tier > 0:
        _good += 1
        if _good >= 4:
            tier -= 1
            _good = 0
            _apply()
    else:
        _good = 0

func _apply() -> void:
    var f: float = FACTORS[tier]
    var sun := EnvSetup.last_sun
    if sun != null:
        sun.shadow_enabled = _base_shadow and tier < 2
        sun.directional_shadow_max_distance = 80.0 * f
    var cam := get_viewport().get_camera_3d()
    if cam != null:
        cam.far = maxf(300.0, 1000.0 * f)
    for n in get_tree().get_nodes_in_group("lod_range"):
        var base := float(n.get_meta("base_range", 0.0))
        if base > 0.0:
            n.visibility_range_end = base * f
    if manager != null:
        manager.lod_scale = f
        manager.feed.emit("Performance mode %d" % tier)
    print("PERF tier changed to ", tier)
