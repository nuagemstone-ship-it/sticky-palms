class_name LogBoard
extends Node3D
## The log next to the diving bell in camp: everything there is to do in the trench, and what you have done.

var player: Player
var _left: Label3D
var _right: Label3D


func _ready() -> void:
	var wood: Color = Color(0.36, 0.17, 0.06)
	var m: MeshLib = MeshLib.new()
	m.box(MeshLib.at(Vector3(0, 1.08, -0.03)), Vector3(1.72, 1.50, 0.05), Color(0.13, 0.17, 0.26))
	for x: float in [-0.90, 0.90]:
		m.box(MeshLib.at(Vector3(x, 0.92, 0)), Vector3(0.10, 1.98, 0.12), wood)
	for y: float in [0.32, 1.85]:
		m.box(MeshLib.at(Vector3(0, y, 0.005)), Vector3(1.92, 0.10, 0.12), wood)
	add_child(m.ink(0.010).node())
	Boards.solid(self, Vector3(1.9, 1.9, 0.10), Vector3(0, 0.95, -0.02))
	var t: Label3D = MeshLib.text("DIVER'S LOG", 0.17, Color(1.0, 0.86, 0.46))
	t.position = Vector3(0, 1.68, 0.02)
	add_child(t)
	_left = MeshLib.text("", 0.098)
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_left.position = Vector3(-0.38, 0.98, 0.02)
	_right = MeshLib.text("", 0.098, Color(0.55, 1.0, 0.72))
	_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_right.position = Vector3(0.56, 0.98, 0.02)
	for l: Label3D in [_left, _right]:
		l.line_spacing = -2.0
		l.visibility_range_end = 14.0
		add_child(l)
	Game.changed.connect(_write)
	Game.restarted.connect(_write)
	_write()


func _write() -> void:
	var d: Dictionary = Game.story["deep"]
	var done: Callable = func(k: String) -> String: return "done!" if d.has(k) and (k != "sub" or int(d["sub"]) >= 3) else "..."
	_left.text = "Submarine\nLighthouse\nWhale\nSinging shells\nThe King\nRing Run\nSongs\nAquarium"
	_right.text = "\n".join([done.call("sub"), done.call("beam"), done.call("whale"), done.call("song"), done.call("king"),
		["bronze", "silver", "GOLD"][int(d["medal"])] + "  %.1f" % float(d["run"]) if d.has("medal") else "...", "%d of 6" % ShellPlayer.have().size(), "%d of 12" % (d.get("tank", {}) as Dictionary).size()])
