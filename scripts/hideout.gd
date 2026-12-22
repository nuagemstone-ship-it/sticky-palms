class_name Hideout
extends Room
## Bob's old boathouse, now your loft. Sleep here to turn day into night. With stars on you there is no sleeping.

var _bed: Node3D
var _asleep: float = -1.0
var _lying: float = 0.0
var _title: Label3D
var _line: Label3D


func _init() -> void:
	ready_to_enter = true


func _ready() -> void:
	for t: Dictionary in info["things"]:
		var n: Node3D = null
		match t["k"]:
			"screen_help": n = Screens.help()
			"screen_move": n = Screens.tuning()
			"screen_fps": n = Screens.fps(get_tree().get_first_node_in_group("main"))
			"screen_bed":
				n = Screens.screen("screen_small", "bed", 0.72, 0.42)
				_title = Screens.say(n, "", 0.056, Vector3(0, -0.035, Screens.FRONT + 0.001))
				_line = Screens.say(n, "", 0.034, Vector3(0, -0.115, Screens.FRONT + 0.001), Screens.GREY, 500)
			"papermap": n = _paper("papermap", Rect2(0, 0, 1, 1), Vector2(2.05, 1.60), true)
			"pinboard": n = _paper("wallart", Rect2(0, 980.0 / 1792.0, 1920.0 / 2048.0, 800.0 / 1792.0), Vector2(1.72, 0.717), false)
			"poster_0", "poster_1", "poster_2": n = _paper("wallart", Rect2(int(str(t["k"]).right(1)) * 660.0 / 2048.0, 0, 640.0 / 2048.0, 960.0 / 1792.0), Vector2(0.60, 0.90), false)
			"bed":
				n = Node3D.new()
				_bed = n
		if n != null:
			add_child(n)
			n.global_transform = Transform3D(Basis(Vector3.UP, float(t["r"])), city.v3(t["p"]))
	_glass()
	Game.changed.connect(_bedside)
	_bedside()


static var _pictures: Dictionary = {}


## Something on paper, stuck to the wall. The map is pinned at its corners and hangs a little loose.
func _paper(picture: String, part: Rect2, size: Vector2, pins: bool) -> Node3D:
	if not _pictures.has(picture):
		var img: Image = load("res://city/%s.res" % picture)
		if img.is_compressed() and not RenderingServer.has_os_feature("astc"):
			img.decompress()
		_pictures[picture] = ImageTexture.create_from_image(img)
	var root: Node3D = Node3D.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 16 if pins else 1
	var ny: int = 12 if pins else 1
	for y: int in ny:
		for x: int in nx:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: Vector2 = Vector2(float(x + c.x) / nx, float(y + c.y) / ny)
				var z: float = 0.0
				if pins:   # folds stand off the wall, corners curl
					z = 0.012 * absf(sin(u.x * PI * 4.0)) + 0.010 * absf(sin(u.y * PI * 3.0)) + 0.035 * pow(absf(u.x - 0.5) * 2.0, 6.0) * pow(maxf(u.y * 2.0 - 1.0, 0.0), 3.0)
				st.set_uv(u)
				st.add_vertex(Vector3((u.x - 0.5) * size.x, (0.5 - u.y) * size.y, 0.004 + z))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/paper.gdshader")
	m.set_shader_parameter("art", _pictures[picture])
	m.set_shader_parameter("part", Vector4(part.position.x, part.position.y, part.size.x, part.size.y))
	m.set_shader_parameter("night", 1.0 if Game.night else 0.0)
	Game.night_changed.connect(func(on: bool) -> void: m.set_shader_parameter("night", 1.0 if on else 0.0))
	mi.material_override = m
	root.add_child(mi)
	var b: MeshLib = MeshLib.new()
	if pins:
		for q: Array in [[-1, 1, Color(0.80, 0.03, 0.03)], [1, 1, Color(0.03, 0.18, 0.70)], [-1, -1, Color(0.95, 0.52, 0.03)], [1, -1, Color(0.80, 0.03, 0.03)]]:
			b.box(MeshLib.at(Vector3(float(q[0]) * (size.x * 0.5 - 0.05), float(q[1]) * (size.y * 0.5 - 0.05), 0.024)), Vector3(0.034, 0.034, 0.030), q[2])
	else:   # a slim frame
		for s: float in [-1.0, 1.0]:
			b.box(MeshLib.at(Vector3(s * (size.x * 0.5 + 0.012), 0, 0.012)), Vector3(0.024, size.y + 0.048, 0.026), Color(0.95, 0.90, 0.80))
			b.box(MeshLib.at(Vector3(0, s * (size.y * 0.5 + 0.012), 0.012)), Vector3(size.x, 0.024, 0.026), Color(0.95, 0.90, 0.80))
	var f: MeshInstance3D = MeshInstance3D.new()
	f.mesh = b.mesh()
	root.add_child(f)
	return root


## The big window to the sea, the one to the street, and the front door that always stands open.
func _glass() -> void:
	for d: Dictionary in city.data["panes"] + city.data["doors"]:
		if d["at"] != "hideout":
			continue
		var size: Vector3 = Vector3(float(d["w"]), float(d["h"]), 0.05)
		var b: StaticBody3D = StaticBody3D.new()
		Screens.box_on(b, size, Vector3(0, size.y * 0.5, 0))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = Glass.window(size, 4 if d["k"] == "view" else (3 if size.x > 2.0 else 1))
		b.add_child(mi)
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, float(d["r"])), city.v3(d["p"]))
		if city.data["doors"].has(d):   # swung open against the wall inside
			b.global_transform = b.global_transform * Transform3D(Basis.IDENTITY, Vector3(-size.x * 0.5, 0, -0.06)) * Transform3D(Basis(Vector3.UP, 1.72), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(size.x * 0.5, 0, 0))


func _bedside() -> void:
	if Game.wanted():
		_title.text = "No sleep tonight"
		_line.text = "not while the cops want you"
	else:
		_title.text = "Sleep until " + ("morning" if Game.night else "night")
		_line.text = "sit on the bed for a moment"


func _physics_process(dt: float) -> void:
	if near:
		_sleep(dt)


## Lie down (or just sit on the bed) for a moment: day turns into night and back.
func _sleep(dt: float) -> void:
	if _bed == null:
		return
	var p: Vector3 = _bed.to_local(city.player.head_pos())
	var on: bool = absf(p.x) < 0.52 and absf(p.z) < 0.92 and p.y > 0.4 and p.y < 1.35 and city.player.velocity.length() < 0.6 and not Game.wanted()
	if _asleep >= 0.0:
		_asleep += dt
		city.player.dim(minf(1.0, _asleep * 1.4))
		if _asleep > 1.3:
			_asleep = -1.0
			_lying = -4.0
			if Game.sleep():
				Sfx.play("morning" if not Game.night else "evening", _bed.global_position, -4.0, 0.0)
		return
	_lying = _lying + dt if on else minf(_lying, 0.0)
	if _lying > 1.6:
		_asleep = 0.0
