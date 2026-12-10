extends RefCounted
## Wires combat, loot, effects, combat HUD and inventory UI into a scene (world or practice arena).

const FxScript := preload("res://scripts/combat/fx_pool.gd")
const LootScript := preload("res://scripts/combat/loot_manager.gd")
const CombatScript := preload("res://scripts/combat/player_combat.gd")
const TargetScript := preload("res://scripts/combat/training_target.gd")
const CombatHudScript := preload("res://scripts/ui/combat_hud.gd")
const InvUiScript := preload("res://scripts/ui/inventory_ui.gd")
const BusScript := preload("res://scripts/ai/combat_bus.gd")
const ManagerScript := preload("res://scripts/ai/match_manager.gd")

static func attach(scene: Node3D, player: CharacterBody3D, hud_layer: CanvasLayer,
        loot_points: Array, cover_points: Array, practice: bool) -> Node:
    var bus := Node.new()
    bus.set_script(BusScript)
    scene.add_child(bus)
    var fx := Node3D.new()
    fx.set_script(FxScript)
    scene.add_child(fx)
    var lm := Node3D.new()
    lm.set_script(LootScript)
    scene.add_child(lm)
    lm.set("player", player)
    var combat := Node3D.new()
    combat.set_script(CombatScript)
    player.add_child(combat)
    combat.call("setup", player, lm, fx)
    if practice:
        lm.call("rack", Vector3(0.0, 0.0, -6.0))
        _targets(scene)
    else:
        lm.call("populate", loot_points, cover_points)
    var chud := Control.new()
    chud.set_script(CombatHudScript)
    hud_layer.add_child(chud)
    chud.call("setup", combat)
    var ilayer := CanvasLayer.new()
    ilayer.layer = 6
    scene.add_child(ilayer)
    var ui := Control.new()
    ui.set_script(InvUiScript)
    ilayer.add_child(ui)
    ui.call("setup", combat)
    combat.set("open_inventory_cb", Callable(ui, "toggle"))
    return combat

static func _targets(scene: Node3D) -> void:
    for i in 9:
        var t := Node3D.new()
        t.set_script(TargetScript)
        t.position = Vector3(float(i % 3 - 1) * 8.0, 0.0, -20.0 - 8.0 * float(i))
        if i % 3 == 2:
            t.set("moving", true)
        scene.add_child(t)

static func attach_ai(scene: Node3D, combat: Node, loot_points: Array, cover_points: Array, flat: bool) -> Node:
    var mgr := Node3D.new()
    mgr.set_script(ManagerScript)
    scene.add_child(mgr)
    mgr.call("setup", combat, loot_points, cover_points, flat)
    return mgr
