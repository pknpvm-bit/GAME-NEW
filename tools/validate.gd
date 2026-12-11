extends SceneTree
## Run: godot --headless --path . --script tools/validate.gd
## Loads every .gd and .tscn under res:// and fails (exit 1) if any does not load.

var failures := 0
var checked := 0

func _init() -> void:
	_scan("res://")
	print("Validated %d files, %d failures" % [checked, failures])
	quit(1 if failures > 0 else 0)

func _scan(path: String) -> void:
	for d in DirAccess.get_directories_at(path):
		if d.begins_with(".") or d == "build" or d == "tools":
			continue
		_scan(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			var p := path.path_join(f)
			checked += 1
			var res = load(p)
			if res == null:
				failures += 1
				printerr("FAILED TO LOAD: ", p)
