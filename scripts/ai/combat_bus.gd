extends Node
## Gunshot "noise" events. Bots hear them within a radius that depends on their skill.

var events: Array = []

func _ready() -> void:
    add_to_group("bus")

func noise(pos: Vector3, radius: float, src) -> void:
    if radius <= 0.0:
        return
    events.append({"pos": pos, "radius": radius, "src": src, "t": Time.get_ticks_msec() / 1000.0})

func _process(_delta: float) -> void:
    var now := Time.get_ticks_msec() / 1000.0
    while events.size() > 0 and now - float(events[0]["t"]) > 2.5:
        events.pop_front()
