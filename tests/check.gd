extends SceneTree
## Loads every script and says which one doesn't compile.
func _init() -> void:
	for f: String in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd") and not (load("res://scripts/" + f) as GDScript).can_instantiate():
			print("BROKEN ", f)
	quit()
