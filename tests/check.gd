extends Node
func _ready() -> void:
	for f: String in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var s: Script = load("res://scripts/" + f)
			if s == null or not s.can_instantiate():
				print("BROKEN ", f)
	get_tree().quit()
