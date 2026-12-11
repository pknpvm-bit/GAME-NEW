extends RefCounted
## Sky, sun, fog and quality-dependent shadows / antialiasing.

static var last_env: Environment
static var last_sun: DirectionalLight3D

static func apply(root: Node3D, fog: bool) -> void:
    var env := Environment.new()
    var sky := Sky.new()
    var sm := ProceduralSkyMaterial.new()
    sm.sky_top_color = Color(0.25, 0.5, 0.85)
    sm.sky_horizon_color = Color(0.72, 0.84, 0.95)
    sm.ground_horizon_color = Color(0.72, 0.84, 0.95)
    sm.ground_bottom_color = Color(0.35, 0.45, 0.35)
    sky.sky_material = sm
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.adjustment_enabled = true
    env.adjustment_brightness = 1.03
    env.adjustment_contrast = 1.08
    env.adjustment_saturation = 1.12
    if Game.graphics_quality >= Game.Graphics.MEDIUM:
        env.glow_enabled = true
        env.glow_intensity = 0.35
        env.glow_strength = 0.55
        env.glow_bloom = 0.08
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    if fog:
        env.fog_enabled = true
        env.fog_light_color = Color(0.72, 0.8, 0.88)
        env.fog_density = 0.0014
    var we := WorldEnvironment.new()
    we.environment = env
    root.add_child(we)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
    sun.light_color = Color(1.0, 0.95, 0.85)
    sun.shadow_enabled = Game.graphics_quality >= Game.Graphics.MEDIUM
    sun.directional_shadow_max_distance = 120.0
    sun.shadow_bias = 0.04
    sun.shadow_normal_bias = 1.2
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    root.add_child(sun)
    last_env = env
    last_sun = sun

    if Game.graphics_quality == Game.Graphics.HIGH:
        root.get_viewport().msaa_3d = Viewport.MSAA_2X
    else:
        root.get_viewport().msaa_3d = Viewport.MSAA_DISABLED
