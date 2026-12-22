extends Node3D
## Pictures of people in the game's own light. FOLK = movement:x:z:turn:kind,...   kind: street, beach, clerk, cop.  T = how far into the movement.

func _ready() -> void:
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
	var f: Folk = Folk.new()
	add_child(f)
	var root: Vector3 = Vector3(0, 0, 66)
	var t: float = float(OS.get_environment("T")) if OS.has_environment("T") else 0.2
	for w: String in OS.get_environment("FOLK").split(","):
		var a: PackedStringArray = w.split(":")
		var kind: String = a[4] if a.size() > 4 else "street"
		var l: Dictionary = Looks.cop() if kind == "cop" else (Looks.clerk() if kind == "clerk" else Looks.someone(kind))
		var i: int = f.add(l)
		f.at[i] = Transform3D(Basis(Vector3.UP, float(a[3])).scaled(Vector3(float(l["wide"]), float(l["tall"]), float(l["wide"]))), root + Vector3(float(a[1]), 0, float(a[2])))
		var r: float = f.frame(a[0], t)
		f.pose(i, r, r, 0.0)
		if a[0] in ["phone", "call", "film", "walkphone", "walkcall", "sitphone"]:
			f.dress(i, l, "phone")
		var m: Array = Person.MOODS[a[5]] if a.size() > 5 else Person.MOODS["fine"]
		f.mood(i, m[0], m[1], m[2], 0.0, 0.0, m[3], m[4], m[5])
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.56, 0.80, 0.95)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var g: MeshInstance3D = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(60, 60)
	g.mesh = p
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.85, 0.80, 0.70)
	g.material_override = gm
	g.position = root - Vector3(0, 0.002, 0)
	add_child(g)
	var c: Camera3D = Camera3D.new()
	add_child(c)
	var v: PackedStringArray = OS.get_environment("CAM").split(",")   # height, distance, tilt, field of view, sideways
	c.fov = float(v[3])
	c.position = root + Vector3(float(v[4]) if v.size() > 4 else 0.0, float(v[0]), -float(v[1]))
	c.rotation = Vector3(float(v[2]), PI, 0)
	c.current = true
	f.draw(c.global_position)
	for i: int in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/raw/folk.png")
	get_tree().quit()
