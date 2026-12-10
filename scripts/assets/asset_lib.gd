extends RefCounted
## Optional free 3D models (glTF / GLB) from res://assets/models/<category>/.
## Every caller falls back to the built-in procedural shapes when a category folder is empty.
## Flat folders only (no sub-folders). Pick LOW-POLY models, a few per category is enough.

const CATEGORIES := ["characters", "weapons", "trees", "rocks", "vehicles", "towers"]
const ROOT := "res://assets/models/"
const CHAR_FLIP := true       # glTF models face +Z; the player walks toward -Z. Set false if they look backwards.
const WEAPON_LEN := {"ar": 0.9, "smg": 0.6, "shotgun": 0.95, "sniper": 1.2, "pistol": 0.3, "melee": 0.55}
const WEAPON_KEYS := {
    "ar": ["rifle", "assault", "ak47", "ak-47", "m4", "carbine"],
    "smg": ["smg", "submachine", "uzi"],
    "shotgun": ["shotgun"],
    "sniper": ["sniper"],
    "pistol": ["pistol", "handgun", "glock"],
    "melee": ["knife", "machete", "sword", "blade", "axe"],
}

static var _files := {}
static var _scanned := false
static var _scene_cache := {}
static var _entry_cache := {}

static func scan() -> void:
    if _scanned:
        return
    _scanned = true
    for cat in CATEGORIES:
        var list: Array = []
        var dir: String = ROOT + String(cat)
        for f in DirAccess.get_files_at(dir):
            var name: String = f
            if name.ends_with(".import"):
                name = name.trim_suffix(".import")
            elif name.ends_with(".remap"):
                name = name.trim_suffix(".remap")
            var low := name.to_lower()
            var full := dir + "/" + name
            if (low.ends_with(".glb") or low.ends_with(".gltf")) and not list.has(full):
                list.append(full)
        list.sort()
        _files[cat] = list

static func count(cat: String) -> int:
    scan()
    var l: Array = _files[cat]
    return l.size()

static func report() -> String:
    scan()
    var parts: Array = []
    for cat in CATEGORIES:
        var n := count(cat)
        if n > 0:
            parts.append("%s %d" % [cat, n])
    if parts.is_empty():
        return "none (using built-in shapes)"
    return ", ".join(parts)

static func load_scene(path: String) -> PackedScene:
    if _scene_cache.has(path):
        return _scene_cache[path]
    var res = load(path)
    var ps := res as PackedScene
    _scene_cache[path] = ps
    return ps

static func instantiate(cat: String, idx: int) -> Node3D:
    scan()
    var l: Array = _files[cat]
    if idx < 0 or idx >= l.size():
        return null
    var ps := load_scene(l[idx])
    if ps == null:
        return null
    return ps.instantiate() as Node3D

# ---------- geometry helpers ----------
static func _scene_aabb(node: Node, xf: Transform3D) -> AABB:
    var local := xf
    var n3 := node as Node3D
    if n3 != null:
        local = xf * n3.transform
    var out := AABB()
    var first := true
    var mi := node as MeshInstance3D
    if mi != null and mi.mesh != null:
        out = local * mi.mesh.get_aabb()
        first = false
    for c in node.get_children():
        var sub := _scene_aabb(c, local)
        if sub.size == Vector3.ZERO:
            continue
        if first:
            out = sub
            first = false
        else:
            out = out.merge(sub)
    return out

static func _merge(node: Node, parent_xf: Transform3D, out: ArrayMesh) -> void:
    var local := parent_xf
    var n3 := node as Node3D
    if n3 != null:
        local = parent_xf * n3.transform
    var mi := node as MeshInstance3D
    if mi != null and mi.mesh != null:
        var mesh := mi.mesh
        var nb := local.basis.inverse().transposed()
        for s in mesh.get_surface_count():
            if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
                continue
            var arr := mesh.surface_get_arrays(s)
            var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
            var nv := PackedVector3Array()
            nv.resize(verts.size())
            for i in verts.size():
                nv[i] = local * verts[i]
            arr[Mesh.ARRAY_VERTEX] = nv
            var norms = arr[Mesh.ARRAY_NORMAL]
            if norms != null:
                var nn := PackedVector3Array()
                nn.resize(verts.size())
                for i in verts.size():
                    nn[i] = (nb * norms[i]).normalized()
                arr[Mesh.ARRAY_NORMAL] = nn
            arr[Mesh.ARRAY_TANGENT] = null
            var mat: Material = mi.get_active_material(s)
            out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
            out.surface_set_material(out.get_surface_count() - 1, mat)
    for c in node.get_children():
        _merge(c, local, out)

## Merged static mesh of model `idx`, normalized. mode: "height" (target = height in m),
## "length" (target = longest horizontal size), "fit" (stretched to a given size at placement).
static func entry(cat: String, idx: int, mode: String, target: float) -> Dictionary:
    var key := "%s:%d:%s:%.2f" % [cat, idx, mode, target]
    if _entry_cache.has(key):
        return _entry_cache[key]
    var result := {}
    var root := instantiate(cat, idx)
    if root != null:
        root.transform = Transform3D.IDENTITY
        var mesh := ArrayMesh.new()
        _merge(root, Transform3D.IDENTITY, mesh)
        root.free()
        if mesh.get_surface_count() > 0:
            var bb := mesh.get_aabb()
            var size := bb.size
            var s := 1.0
            var yaw_fix := 0.0
            if mode == "height":
                s = target / maxf(size.y, 0.001)
            elif mode == "length":
                if size.x > size.z:
                    yaw_fix = PI * 0.5
                s = target / maxf(maxf(size.x, size.z), 0.001)
            var c := bb.get_center()
            result = {"mesh": mesh, "scale": s, "yaw_fix": yaw_fix, "size": size,
                "offset": Vector3(-c.x, -bb.position.y, -c.z)}
    _entry_cache[key] = result
    return result

static func place(e: Dictionary, pos: Vector3, yaw: float, mul: float) -> Transform3D:
    var s: float = float(e["scale"]) * mul
    var b := Basis(Vector3.UP, yaw + float(e["yaw_fix"])) * Basis(Vector3(s, 0, 0), Vector3(0, s, 0), Vector3(0, 0, s))
    var off: Vector3 = e["offset"]
    return Transform3D(b, pos + b * off)

static func place_fit(e: Dictionary, pos: Vector3, yaw: float, size: Vector3) -> Transform3D:
    var es: Vector3 = e["size"]
    var sx := size.x / maxf(es.x, 0.001)
    var sy := size.y / maxf(es.y, 0.001)
    var sz := size.z / maxf(es.z, 0.001)
    var b := Basis(Vector3.UP, yaw) * Basis(Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz))
    var off: Vector3 = e["offset"]
    return Transform3D(b, pos + b * off)

# ---------- characters / weapons (kept as full scenes) ----------
static func _find_anim(root: Node) -> AnimationPlayer:
    for n in root.find_children("*", "AnimationPlayer", true, false):
        return n as AnimationPlayer
    return null

## Rigged character scaled to 1.8 m, feet at y=0, facing -Z. Meta "anim" holds the AnimationPlayer (if any).
static func make_character() -> Node3D:
    var n := count("characters")
    if n == 0:
        return null
    var root := instantiate("characters", randi() % n)
    if root == null:
        return null
    root.transform = Transform3D.IDENTITY
    var bb := _scene_aabb(root, Transform3D.IDENTITY)
    if bb.size.y < 0.01:
        root.free()
        return null
    var s := 1.8 / bb.size.y
    var c := bb.get_center()
    root.scale = Vector3.ONE * s
    root.position = Vector3(-c.x * s, -bb.position.y * s, -c.z * s)
    var holder := Node3D.new()
    holder.add_child(root)
    holder.rotation.y = PI if CHAR_FLIP else 0.0
    var ap := _find_anim(root)
    if ap != null:
        holder.set_meta("anim", ap)
    return holder

## Weapon model whose FILE NAME contains a keyword for this weapon type (e.g. "rifle", "smg").
static func make_weapon(wtype: String) -> Node3D:
    scan()
    var keys: Array = WEAPON_KEYS.get(wtype, [])
    var paths: Array = _files["weapons"]
    var cands: Array = []
    for p in paths:
        var low := String(p).get_file().to_lower()
        for k in keys:
            if low.contains(String(k)):
                cands.append(p)
                break
    if cands.is_empty():
        return null
    var path: String = cands[randi() % cands.size()]
    var ps := load_scene(path)
    if ps == null:
        return null
    var root := ps.instantiate() as Node3D
    if root == null:
        return null
    root.transform = Transform3D.IDENTITY
    var bb := _scene_aabb(root, Transform3D.IDENTITY)
    var sz := bb.size
    var longest := maxf(sz.x, maxf(sz.y, sz.z))
    if longest < 0.001:
        root.free()
        return null
    var s := float(WEAPON_LEN[wtype]) / longest
    var holder := Node3D.new()
    var pivot := Node3D.new()
    holder.add_child(pivot)
    pivot.add_child(root)
    root.scale = Vector3.ONE * s
    root.position = -bb.get_center() * s
    if sz.x >= sz.y and sz.x >= sz.z:
        pivot.rotation.y = PI * 0.5
    elif sz.y >= sz.x and sz.y >= sz.z:
        pivot.rotation.x = PI * 0.5
    return holder
