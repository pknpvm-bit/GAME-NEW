extends Node
## Autoload "Sfx": all sounds are synthesized in code at start-up (no audio files needed),
## played through small pools of players. Volume comes from the Settings slider.

const RATE := 22050

var _snd := {}
var _p2d: Array = []
var _p3d: Array = []
var _i2 := 0
var _i3 := 0
var _rng := RandomNumberGenerator.new()
var _tmp := {}
var _thread: Thread

func _ready() -> void:
    _rng.seed = 99
    _thread = Thread.new()
    _thread.start(_build_async)
    for i in 6:
        var p := AudioStreamPlayer.new()
        add_child(p)
        _p2d.append(p)
    for i in 16:
        var p3 := AudioStreamPlayer3D.new()
        p3.unit_size = 8.0
        p3.max_distance = 220.0
        add_child(p3)
        _p3d.append(p3)

func _build_async() -> void:
    _build()
    call_deferred("_publish")

func _publish() -> void:
    _snd = _tmp
    _thread.wait_to_finish()

func _exit_tree() -> void:
    if _thread != null and _thread.is_started():
        _thread.wait_to_finish()

func _vol() -> float:
    return float(SaveData.data["volume"])

func play2d(sound: String, gain: float = 1.0, pitch: float = 1.0) -> void:
    if not _snd.has(sound):
        return
    var p: AudioStreamPlayer = _p2d[_i2]
    _i2 = (_i2 + 1) % _p2d.size()
    p.stream = _snd[sound]
    p.volume_db = linear_to_db(maxf(0.001, _vol() * gain))
    p.pitch_scale = pitch
    p.play()

func play3d(sound: String, pos: Vector3, gain: float = 1.0, pitch: float = 1.0) -> void:
    if not _snd.has(sound):
        return
    var p: AudioStreamPlayer3D = _p3d[_i3]
    _i3 = (_i3 + 1) % _p3d.size()
    p.stream = _snd[sound]
    p.global_position = pos
    p.volume_db = linear_to_db(maxf(0.001, _vol() * gain))
    p.pitch_scale = pitch
    p.play()

func loop2d(sound: String, gain: float = 1.0) -> AudioStreamPlayer:
    if not _snd.has(sound):
        return null
    var p := AudioStreamPlayer.new()
    p.stream = _snd[sound]
    p.volume_db = linear_to_db(maxf(0.001, _vol() * gain))
    add_child(p)
    p.play()
    return p

func loop3d(sound: String, parent: Node3D, gain: float = 1.0) -> AudioStreamPlayer3D:
    if not _snd.has(sound):
        return null
    var p := AudioStreamPlayer3D.new()
    p.stream = _snd[sound]
    p.unit_size = 30.0
    p.max_distance = 700.0
    p.volume_db = linear_to_db(maxf(0.001, _vol() * gain))
    parent.add_child(p)
    p.play()
    return p

# ---------------- synthesis ----------------
func _wav(samples: PackedFloat32Array, looped: bool = false) -> AudioStreamWAV:
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = RATE
    w.stereo = false
    var bytes := PackedByteArray()
    bytes.resize(samples.size() * 2)
    for i in samples.size():
        bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
    w.data = bytes
    if looped:
        w.loop_mode = AudioStreamWAV.LOOP_FORWARD
        w.loop_begin = 0
        w.loop_end = samples.size()
    return w

func _burst(dur: float, decay: float, low: float, thump_hz: float, thump_amp: float) -> PackedFloat32Array:
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    var lp := 0.0
    for i in n:
        var t := float(i) / float(RATE)
        lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), low)
        var th := sin(TAU * thump_hz * t) * exp(-t * decay * 0.7) * thump_amp
        out[i] = (lp * exp(-t * decay) + th) * 0.9
    return out

func _crack(buf: PackedFloat32Array) -> void:
    for i in mini(buf.size(), 1100):
        buf[i] += _rng.randf_range(-1.0, 1.0) * exp(-float(i) / 200.0) * 0.6

func _swoosh(dur: float, low: float) -> PackedFloat32Array:
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    var lp := 0.0
    for i in n:
        lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), low)
        out[i] = lp * sin(PI * float(i) / float(n)) * 0.8
    return out

func _tone(f0: float, f1: float, dur: float, amp: float, decay: float) -> PackedFloat32Array:
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    var ph := 0.0
    for i in n:
        var t := float(i) / float(n)
        ph += TAU * lerpf(f0, f1, t) / float(RATE)
        out[i] = sin(ph) * amp * exp(-t * dur * decay)
    return out

func _silence(dur: float) -> PackedFloat32Array:
    var out := PackedFloat32Array()
    out.resize(int(dur * RATE))
    return out

func _concat(parts: Array) -> PackedFloat32Array:
    var out := PackedFloat32Array()
    for p in parts:
        out.append_array(p)
    return out

func _reload() -> PackedFloat32Array:
    var out := PackedFloat32Array()
    out.resize(int(0.55 * RATE))
    for start in [0, int(0.33 * RATE)]:
        for j in 440:
            if start + j < out.size():
                out[start + j] += _rng.randf_range(-1.0, 1.0) * exp(-float(j) / 60.0) * 0.5
    return out

func _engine() -> PackedFloat32Array:
    var n := RATE
    var out := PackedFloat32Array()
    out.resize(n)
    for i in n:
        var t := float(i) / float(RATE)
        out[i] = sin(TAU * 60.0 * t) * 0.35 + sin(TAU * 120.0 * t) * 0.22 + sin(TAU * 180.0 * t) * 0.12 + _rng.randf_range(-1.0, 1.0) * 0.05
    return out

func _noise_loop(dur: float, low: float, amp: float) -> PackedFloat32Array:
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    var lp := 0.0
    for i in n:
        lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), low)
        out[i] = lp * amp
    var xf := int(0.1 * RATE)
    for i in xf:
        out[n - xf + i] = lerpf(out[n - xf + i], out[i], float(i) / float(xf))
    return out

func _build() -> void:
    _tmp["gun_ar"] = _wav(_burst(0.25, 22.0, 0.6, 110.0, 0.5))
    _tmp["gun_smg"] = _wav(_burst(0.18, 30.0, 0.7, 150.0, 0.35))
    _tmp["gun_shotgun"] = _wav(_burst(0.5, 11.0, 0.35, 70.0, 0.8))
    var snp := _burst(0.8, 7.0, 0.45, 55.0, 0.9)
    _crack(snp)
    _tmp["gun_sniper"] = _wav(snp)
    _tmp["gun_pistol"] = _wav(_burst(0.16, 34.0, 0.75, 160.0, 0.3))
    _tmp["gun_melee"] = _wav(_swoosh(0.25, 0.2))
    _tmp["explosion"] = _wav(_burst(1.4, 3.2, 0.1, 42.0, 1.0))
    _tmp["step"] = _wav(_burst(0.1, 40.0, 0.12, 70.0, 0.6))
    _tmp["hurt"] = _wav(_burst(0.18, 24.0, 0.2, 90.0, 0.8))
    _tmp["hit"] = _wav(_tone(1300.0, 1300.0, 0.05, 0.5, 40.0))
    _tmp["kill"] = _wav(_concat([_tone(900.0, 900.0, 0.06, 0.5, 30.0), _tone(1400.0, 1400.0, 0.09, 0.5, 25.0)]))
    _tmp["pickup"] = _wav(_tone(600.0, 950.0, 0.13, 0.45, 12.0))
    _tmp["heal"] = _wav(_tone(420.0, 700.0, 0.35, 0.4, 5.0))
    _tmp["reload"] = _wav(_reload())
    _tmp["zone"] = _wav(_concat([_tone(880.0, 880.0, 0.12, 0.4, 15.0), _silence(0.08), _tone(880.0, 880.0, 0.12, 0.4, 15.0), _silence(0.08), _tone(1180.0, 1180.0, 0.2, 0.4, 10.0)]))
    _tmp["chute"] = _wav(_swoosh(0.9, 0.12))
    _tmp["engine"] = _wav(_engine(), true)
    _tmp["wind"] = _wav(_noise_loop(1.0, 0.08, 0.6), true)
    _tmp["rain"] = _wav(_noise_loop(1.0, 0.45, 0.3), true)
