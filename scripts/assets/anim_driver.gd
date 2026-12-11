extends RefCounted
## Picks animations from an imported character by name keywords (idle / walk / run / jump / death).

const KEYWORDS := {
    "idle": ["idle", "stand"],
    "walk": ["walk"],
    "run": ["run", "sprint", "jog"],
    "jump": ["jump"],
    "death": ["death", "die", "dead"],
}
const CHAINS := {
    "idle": ["idle"],
    "walk": ["walk", "run", "idle"],
    "run": ["run", "walk", "idle"],
    "jump": ["jump", "idle"],
    "death": ["death", "idle"],
}
const LOOPING := ["idle", "walk", "run"]

var _ap: AnimationPlayer
var _names := {}
var _current := ""

func setup(ap: AnimationPlayer) -> void:
    _ap = ap
    for kind in KEYWORDS:
        var n := _find(KEYWORDS[kind])
        _names[kind] = n
        if n != "" and LOOPING.has(kind):
            var a := ap.get_animation(n)
            if a != null:
                a.loop_mode = Animation.LOOP_LINEAR
    print("Character animations found: ", _names)

func _find(words: Array) -> String:
    for a in _ap.get_animation_list():
        var low := String(a).to_lower()
        for w in words:
            if low.contains(String(w)):
                return String(a)
    return ""

func play(kind: String) -> void:
    if _ap == null or kind == _current:
        return
    for k in CHAINS[kind]:
        var n: String = _names.get(k, "")
        if n != "":
            _current = kind
            _ap.play(n, 0.15)
            return
