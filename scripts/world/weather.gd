extends Node3D
## Per-match weather: clear / overcast / rain (rain particles follow the player, rain sound).

const EnvSetup := preload("res://scripts/world/env_setup.gd")

var kind := "clear"
var _follow: Node3D
var _rain: GPUParticles3D

func setup(player: Node3D) -> void:
    _follow = player
    var r := randf()
    kind = "clear" if r < 0.5 else ("overcast" if r < 0.75 else "rain")
    var env: Environment = EnvSetup.last_env
    if env != null and kind != "clear":
        env.fog_density = 0.0035 if kind == "overcast" else 0.0055
        env.fog_light_color = Color(0.58, 0.62, 0.68)
        var sm := (env.sky as Sky).sky_material as ProceduralSkyMaterial
        sm.sky_top_color = Color(0.35, 0.4, 0.5)
        sm.sky_horizon_color = Color(0.6, 0.64, 0.7)
        sm.ground_horizon_color = Color(0.6, 0.64, 0.7)
    if EnvSetup.last_sun != null and kind != "clear":
        EnvSetup.last_sun.light_energy = 0.55
    if kind == "rain":
        _make_rain()
        Sfx.loop2d("rain", 0.5)

func _make_rain() -> void:
    _rain = GPUParticles3D.new()
    _rain.amount = [300, 600, 900][Game.graphics_quality]
    _rain.lifetime = 0.9
    _rain.preprocess = 1.0
    _rain.local_coords = false
    _rain.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))
    var pm := ParticleProcessMaterial.new()
    pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    pm.emission_box_extents = Vector3(22.0, 1.0, 22.0)
    pm.direction = Vector3(0.08, -1.0, 0.0)
    pm.spread = 2.0
    pm.initial_velocity_min = 18.0
    pm.initial_velocity_max = 22.0
    pm.gravity = Vector3(0.0, -4.0, 0.0)
    _rain.process_material = pm
    var bm := BoxMesh.new()
    bm.size = Vector3(0.012, 0.6, 0.012)
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(0.75, 0.8, 0.9, 0.5)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    bm.material = mat
    _rain.draw_pass_1 = bm
    add_child(_rain)

func _process(_delta: float) -> void:
    if _rain != null and _follow != null:
        _rain.global_position = _follow.global_position + Vector3(0.0, 14.0, 0.0)
