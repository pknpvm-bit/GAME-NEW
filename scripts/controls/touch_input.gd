extends Node
## Shared touch-control state (autoload "TouchInput"). The HUD writes, gameplay reads.

signal action_pressed(action: String)

var move := Vector2.ZERO        # y < 0 means forward
var look_delta := Vector2.ZERO  # accumulated drag in pixels
var fire_held := false
var aim_held := false
var ui_blocked := false         # true while a full-screen overlay (map) is open

func consume_look() -> Vector2:
    var d := look_delta
    look_delta = Vector2.ZERO
    return d

func press(action: String) -> void:
    action_pressed.emit(action)

func reset() -> void:
    move = Vector2.ZERO
    look_delta = Vector2.ZERO
    fire_held = false
    aim_held = false
    ui_blocked = false
