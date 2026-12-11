extends Node
## Global constants and match rules (autoload "Game").

const VERSION := "1.5.0"
const MATCH_MODES := ["CLASSIC", "QUICK CLASH", "PRACTICE"]
var match_mode: int = 0
var map_layout: int = 0
const TOTAL_COMBATANTS := 50
const AI_COUNT := 49
const REVIVES_PER_MATCH := 1
const DEBUG_TELEPORT := false     # developer cheat: tap the map to teleport. Keep false.
const BOTS_START_ARMED := true   # bots begin with a pistol + 24 rounds so fights start early; set false for a no-weapon start
const MAX_APK_BYTES := 500 * 1024 * 1024

enum Graphics { LOW, MEDIUM, HIGH }
var graphics_quality: int = Graphics.MEDIUM

func _ready() -> void:
	assert(TOTAL_COMBATANTS == AI_COUNT + 1)
