extends StaticBody3D
## Hit zone that forwards damage (with a multiplier) to its owner. Layer 2 so only bullets see it.

var target
var mult := 1.0
var is_head := false

func take_damage(amount: float, src = null) -> bool:
    return bool(target.take_damage(amount * mult, src))
