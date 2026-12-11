extends Node
## Local offline save: settings, match history, missions, achievements and cosmetic selection.

const PATH := "user://save.json"
const MISSION_DEFS := [
    {"id":"first_blood","title":"First Blood","desc":"Eliminate 1 opponent in a match.","kind":"kills_match","goal":1,"reward":100},
    {"id":"sharpshooter","title":"Sharpshooter","desc":"Deal 800 damage across your matches.","kind":"damage_total","goal":800,"reward":250},
    {"id":"survivor","title":"The Survivor","desc":"Survive for 5 minutes in one match.","kind":"survive_match","goal":300,"reward":150},
    {"id":"hunter","title":"Bounty Hunter","desc":"Eliminate 10 opponents across matches.","kind":"kills_total","goal":10,"reward":300},
    {"id":"champion","title":"Bharat Champion","desc":"Win one Battle Royale match.","kind":"wins_total","goal":1,"reward":500},
    {"id":"veteran","title":"Veteran Operative","desc":"Complete 5 matches.","kind":"matches_total","goal":5,"reward":250},
]
const DAILY_DEFS := [
    {"id":"daily_kills","title":"Daily Eliminator","desc":"Eliminate 3 opponents today.","kind":"kills","goal":3,"reward":180},
    {"id":"daily_damage","title":"Daily Damage","desc":"Deal 500 damage today.","kind":"damage","goal":500,"reward":150},
    {"id":"daily_survive","title":"Daily Survivor","desc":"Survive 8 minutes today.","kind":"survive","goal":480,"reward":160},
]
const WEEKLY_DEFS := [
    {"id":"weekly_wins","title":"Weekly Champion","desc":"Win 3 matches this week.","kind":"wins","goal":3,"reward":700},
    {"id":"weekly_kills","title":"Weekly Hunter","desc":"Eliminate 25 opponents this week.","kind":"kills","goal":25,"reward":600},
    {"id":"weekly_matches","title":"Weekly Veteran","desc":"Complete 10 matches this week.","kind":"matches","goal":10,"reward":500},
]
const ACHIEVEMENT_DEFS := [
    {"id":"rookie","title":"Rookie Operative","desc":"Complete your first match.","kind":"matches","goal":1},
    {"id":"eliminator","title":"Eliminator","desc":"Reach 25 total eliminations.","kind":"kills","goal":25},
    {"id":"century","title":"Century Club","desc":"Deal 10,000 total damage.","kind":"damage","goal":10000},
    {"id":"winner","title":"Chicken Dinner","desc":"Win your first match.","kind":"wins","goal":1},
    {"id":"ace","title":"Ace Player","desc":"Win a match with 5 or more eliminations.","kind":"ace","goal":1},
    {"id":"marathon","title":"Last One Standing","desc":"Survive 10 minutes in a match.","kind":"survive","goal":600},
]
var data := {
    "graphics": 1, "ctrl_scale": 1.0, "ctrl_opacity": 0.6, "look_sens": 0.25,
    "volume": 0.8, "auto_quality": true, "show_stats": false,
    "stats": {"matches":0,"wins":0,"kills":0,"best_rank":50,"damage":0},
    "history": [], "mission_progress": {}, "mission_claimed": [],
    "achievement_unlocked": [], "coins": 0, "operator": 0, "skin_unlocked": [0,1,2,3], "daily_key": "", "weekly_key": "", "daily_progress": {}, "weekly_progress": {}, "daily_claimed": [], "weekly_claimed": []
}

func _ready() -> void:
    load_data()
    Game.graphics_quality = int(data["graphics"])
    _ensure_progress()
    _refresh_challenges()

func _ensure_progress() -> void:
    for m in MISSION_DEFS:
        if not data["mission_progress"].has(m.id):
            data["mission_progress"][m.id] = 0
    save_data()

func load_data() -> void:
    if not FileAccess.file_exists(PATH): return
    var f := FileAccess.open(PATH, FileAccess.READ)
    if f == null: return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    if parsed is Dictionary:
        for k in parsed:
            if data.has(k): data[k] = parsed[k]

func save_data() -> void:
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f != null: f.store_string(JSON.stringify(data))

func get_value(key: String) -> Variant:
    return data[key]

func record_match(rec: Dictionary) -> void:
    var st: Dictionary = data["stats"]
    st["matches"] = int(st["matches"]) + 1
    if bool(rec["won"]): st["wins"] = int(st["wins"]) + 1
    st["kills"] = int(st["kills"]) + int(rec["kills"])
    st["damage"] = int(st.get("damage", 0)) + int(rec["damage"])
    st["best_rank"] = mini(int(st["best_rank"]), int(rec["rank"]))
    var h: Array = data["history"]
    h.append(rec)
    while h.size() > 50: h.pop_front()
    _update_missions(rec)
    _update_achievements(rec)
    _update_challenges(rec)
    save_data()


func _refresh_challenges() -> void:
    var today := Time.get_date_string_from_system()
    var date := Time.get_date_dict_from_system()
    var midnight := {"year":int(date.year), "month":int(date.month), "day":int(date.day), "hour":0, "minute":0, "second":0}
    var week := "W%d" % floori(float(Time.get_unix_time_from_datetime_dict(midnight)) / 604800.0)
    if String(data.get("daily_key", "")) != today:
        data["daily_key"] = today
        data["daily_progress"] = {}
        data["daily_claimed"] = []
    if String(data.get("weekly_key", "")) != week:
        data["weekly_key"] = week
        data["weekly_progress"] = {}
        data["weekly_claimed"] = []
    save_data()

func _update_challenges(rec: Dictionary) -> void:
    _refresh_challenges()
    var groups := [{"defs":DAILY_DEFS,"key":"daily_progress"},{"defs":WEEKLY_DEFS,"key":"weekly_progress"}]
    for group in groups:
        var progress: Dictionary = data[group.key]
        var is_daily: bool = group.key == "daily_progress"
        for m in group.defs:
            if (data["daily_claimed"] if is_daily else data["weekly_claimed"]).has(m.id):
                continue
            var add := 0
            match String(m.kind):
                "kills": add = int(rec.get("kills", 0))
                "damage": add = int(rec.get("damage", 0))
                "survive": add = int(float(rec.get("time", 0)))
                "wins": add = 1 if bool(rec.get("won", false)) else 0
                "matches": add = 1
            progress[m.id] = mini(int(progress.get(m.id, 0)) + add, int(m.goal))
        data[group.key] = progress

func challenge_status(m: Dictionary, weekly: bool = false) -> String:
    var key := "weekly_progress" if weekly else "daily_progress"
    var claimed_key := "weekly_claimed" if weekly else "daily_claimed"
    if data[claimed_key].has(m.id): return "CLAIMED"
    if int(data[key].get(m.id, 0)) >= int(m.goal): return "COMPLETE - CLAIM REWARD"
    return "%d / %d" % [int(data[key].get(m.id, 0)), int(m.goal)]

func claim_challenge(id: String, weekly: bool = false) -> bool:
    var defs: Array = WEEKLY_DEFS if weekly else DAILY_DEFS
    var key := "weekly_progress" if weekly else "daily_progress"
    var claimed_key := "weekly_claimed" if weekly else "daily_claimed"
    for m in defs:
        if m.id == id and not data[claimed_key].has(id) and int(data[key].get(id, 0)) >= int(m.goal):
            data[claimed_key].append(id)
            data["coins"] = int(data["coins"]) + int(m.reward)
            save_data()
            return true
    return false

func _update_missions(rec: Dictionary) -> void:
    var st: Dictionary = data["stats"]
    for m in MISSION_DEFS:
        if data["mission_claimed"].has(m.id): continue
        var value := 0
        match String(m.kind):
            "kills_match": value = int(rec["kills"])
            "damage_total": value = int(st["damage"])
            "survive_match": value = int(float(rec["time"]))
            "kills_total": value = int(st["kills"])
            "wins_total": value = int(st["wins"])
            "matches_total": value = int(st["matches"])
        var previous := int(data["mission_progress"].get(m.id, 0))
        data["mission_progress"][m.id] = mini(maxi(previous, value), int(m.goal))

func claim_mission(mission_id: String) -> bool:
    for m in MISSION_DEFS:
        if m.id == mission_id and not data["mission_claimed"].has(mission_id) and int(data["mission_progress"].get(mission_id, 0)) >= int(m.goal):
            data["mission_claimed"].append(mission_id)
            data["coins"] = int(data["coins"]) + int(m.reward)
            save_data()
            return true
    return false

func _update_achievements(rec: Dictionary) -> void:
    var st: Dictionary = data["stats"]
    for a in ACHIEVEMENT_DEFS:
        if data["achievement_unlocked"].has(a.id): continue
        var value := 0
        match String(a.kind):
            "matches": value = int(st["matches"])
            "kills": value = int(st["kills"])
            "damage": value = int(st["damage"])
            "wins": value = int(st["wins"])
            "ace": value = 1 if bool(rec["won"]) and int(rec["kills"]) >= 5 else 0
            "survive": value = int(float(rec["time"]))
        if value >= int(a.goal): data["achievement_unlocked"].append(a.id)

func mission_status(m: Dictionary) -> String:
    if data["mission_claimed"].has(m.id): return "CLAIMED"
    if int(data["mission_progress"].get(m.id, 0)) >= int(m.goal): return "COMPLETE - CLAIM REWARD"
    return "%d / %d" % [int(data["mission_progress"].get(m.id, 0)), int(m.goal)]
