extends RefCounted
## Player inventory: 3 gun slots + melee slot, ammo, consumables, armor, backpack, attachments.

const WeaponDB := preload("res://scripts/combat/weapon_db.gd")

var slots: Array = [null, null, null, {"id": "khukri", "rarity": 0, "ammo": 0, "att": {}}]
var cur := 3
var ammo := {"5.56": 0, "7.62": 0, "9mm": 0, "12g": 0}
var heal := {"bandage": 0, "medkit": 0}
var grenades := 0
var bag_att: Array = []
var armor_level := 0
var armor_dur := 0.0
var armor_max := 0.0
var backpack := 0

func ammo_cap() -> int:
    return 90 + 40 * backpack

func heal_cap(id: String) -> int:
    return (10 if id == "bandage" else 3) + backpack

func current() -> Dictionary:
    return slots[cur]

func mag_size(w: Dictionary) -> int:
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    var m: int = wd["mag"]
    var att: Dictionary = w["att"]
    if att.has("mag"):
        m += 10
    return m

func make_weapon(id: String, rarity: int) -> Dictionary:
    var w := {"id": id, "rarity": rarity, "ammo": 0, "att": {}}
    w["ammo"] = mag_size(w)
    return w

func _res(ok: bool, msg: String, drop: Dictionary = {}, left: int = 0) -> Dictionary:
    return {"ok": ok, "msg": msg, "drop": drop, "left": left}

func _weapon_item(w: Dictionary) -> Dictionary:
    var att: Dictionary = w["att"]
    for k in att:
        bag_att.append(att[k])
    return {"kind": "weapon", "id": w["id"], "rarity": w["rarity"]}

func add_item(it: Dictionary) -> Dictionary:
    var k: String = it["kind"]
    match k:
        "weapon":
            var w := make_weapon(it["id"], int(it["rarity"]))
            for i in 3:
                if slots[i] == null:
                    slots[i] = w
                    if cur == 3:
                        cur = i
                    return _res(true, "Picked up " + WeaponDB.item_name(it))
            var idx := cur if cur < 3 else 0
            var old: Dictionary = slots[idx]
            slots[idx] = w
            return _res(true, "Swapped weapon", _weapon_item(old))
        "ammo":
            var t: String = it["type"]
            var room := ammo_cap() - int(ammo[t])
            if room <= 0:
                return _res(false, "%s ammo full" % t)
            var take := mini(room, int(it["n"]))
            ammo[t] = int(ammo[t]) + take
            return _res(true, "+%d %s ammo" % [take, t], {}, int(it["n"]) - take)
        "heal":
            var id: String = it["id"]
            if int(heal[id]) >= heal_cap(id):
                return _res(false, "Can't carry more")
            heal[id] = int(heal[id]) + 1
            return _res(true, "Picked up " + WeaponDB.item_name(it))
        "armor":
            var lv: int = it["level"]
            if lv > armor_level or armor_dur <= 0.0:
                armor_level = lv
                armor_dur = WeaponDB.ARMOR_DURABILITY[lv]
                armor_max = armor_dur
                return _res(true, "Equipped Armor Lv%d" % lv)
            return _res(false, "You wear equal or better armor")
        "attach":
            if bag_att.size() >= 6:
                return _res(false, "Attachment bag full")
            bag_att.append(it["id"])
            return _res(true, "Picked up " + WeaponDB.item_name(it))
        "grenade":
            if grenades >= 5:
                return _res(false, "Grenades full")
            var gt := mini(5 - grenades, int(it["n"]))
            grenades += gt
            return _res(true, "+%d grenade" % gt, {}, int(it["n"]) - gt)
        "backpack":
            var bl: int = it["level"]
            if bl > backpack:
                backpack = bl
                return _res(true, "Backpack Lv%d: more capacity" % bl)
            return _res(false, "You have an equal or bigger backpack")
    return _res(false, "Unknown item")

func next_slot() -> int:
    for step in range(1, 5):
        var idx := (cur + step) % 4
        if slots[idx] != null:
            return idx
    return cur

func drop_slot(i: int) -> Dictionary:
    if i < 0 or i > 2 or slots[i] == null:
        return {}
    var w: Dictionary = slots[i]
    slots[i] = null
    var item := _weapon_item(w)
    if cur == i:
        cur = 3
        for j in 3:
            if slots[j] != null:
                cur = j
                break
    return item

func attach_to_current(bag_index: int) -> String:
    var w: Dictionary = current()
    var wd: Dictionary = WeaponDB.WEAPONS[w["id"]]
    if bag_index < 0 or bag_index >= bag_att.size():
        return "No attachment"
    var id: String = bag_att[bag_index]
    var info: Dictionary = WeaponDB.ATTACH[id]
    var types: Array = info["types"]
    if not types.has(wd["type"]):
        return "%s does not fit %s" % [info["name"], wd["name"]]
    var att: Dictionary = w["att"]
    var slot: String = info["slot"]
    bag_att.remove_at(bag_index)
    if att.has(slot):
        bag_att.append(att[slot])
    att[slot] = id
    return "Attached " + String(info["name"])
