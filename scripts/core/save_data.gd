extends Node
## Local offline save (autoload "SaveData"). Settings only for now; stats/progression come later.

const PATH := "user://save.json"

var data := {
    "graphics": 1,
    "ctrl_scale": 1.0,
    "ctrl_opacity": 0.6,
    "look_sens": 0.25,
    "volume": 0.8,
    "auto_quality": true,
    "show_stats": false,
    "stats": {"matches": 0, "wins": 0, "kills": 0, "best_rank": 50},
    "history": [],
}

func _ready() -> void:
    load_data()
    Game.graphics_quality = int(data["graphics"])

func load_data() -> void:
    if not FileAccess.file_exists(PATH):
        return
    var f := FileAccess.open(PATH, FileAccess.READ)
    if f == null:
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    if parsed is Dictionary:
        for k in parsed:
            if data.has(k):
                data[k] = parsed[k]

func save_data() -> void:
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(data))

func get_value(key: String) -> Variant:
    return data[key]

func record_match(rec: Dictionary) -> void:
    var st: Dictionary = data["stats"]
    st["matches"] = int(st["matches"]) + 1
    if bool(rec["won"]):
        st["wins"] = int(st["wins"]) + 1
    st["kills"] = int(st["kills"]) + int(rec["kills"])
    st["best_rank"] = mini(int(st["best_rank"]), int(rec["rank"]))
    var h: Array = data["history"]
    h.append(rec)
    while h.size() > 50:
        h.pop_front()
    save_data()
