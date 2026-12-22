extends Node3D
## A picture of single models in the game's own light. LOOK = names and places: "tree_0:-4:0:0.4,palm_1:2:0"  (name : x : y : turn : size)

func _ready() -> void:
	var m: Dictionary = {}
	for k: String in ["prop", "leaves", "painted"]:
		m[k] = ShaderMaterial.new()
		(m[k] as ShaderMaterial).shader = load("res://scripts/%s.gdshader" % k)
		for t: String in ["top_day", "top_night", "roofs"]:
			(m[k] as ShaderMaterial).set_shader_parameter(t, load("res://city/%s.res" % t))
		(m[k] as ShaderMaterial).set_shader_parameter("clouds", load("res://city/sky.res"))
	(m["leaves"] as ShaderMaterial).set_shader_parameter("leaves", load("res://city/leaves.res"))
	var root: Vector3 = Vector3(0, 0.4, 66) if not OS.has_environment("AT") else Vector3.ZERO
	for w: String in OS.get_environment("LOOK").split(","):
		var a: PackedStringArray = w.split(":")
		if a[0].begins_with("car"):   # painted copies
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true
			mm.mesh = load("res://models/%s.res" % a[0])
			mm.instance_count = 1
			var c0: Color = Color(a[5]).srgb_to_linear() if a.size() > 5 else Color.WHITE
			mm.set_instance_custom_data(0, c0)
			mm.set_instance_color(0, Color.WHITE)
			mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(a[3])), root + Vector3(float(a[1]), float(a[2]), 0)))
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = m["painted"]
			add_child(mmi)
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = load("res://models/%s.res" % a[0])
		mi.material_override = m["leaves" if a[0].get_slice("_", 0) in ["tree", "hedge", "planter", "flowers"] or a[0] in ["bush_0", "bush_2"] else "prop"]
		add_child(mi)
		mi.transform = Transform3D(Basis(Vector3.UP, float(a[3]) if a.size() > 3 else 0.0).scaled(Vector3.ONE * (float(a[4]) if a.size() > 4 else 1.0)), root + Vector3(float(a[1]), float(a[2]), float(a[5]) if a.size() > 5 else 0.0))
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.56, 0.84, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var c: Camera3D = Camera3D.new()
	add_child(c)
	var v: PackedStringArray = OS.get_environment("CAM").split(",")   # height, distance, tilt, field of view
	c.fov = float(v[3])
	c.position = root + Vector3(0, float(v[0]), float(v[1]))
	c.rotation.x = float(v[2])
	if OS.has_environment("AT"):   # the same place and view as a picture in the city: from x,y,z to x,y,z
		var q: PackedStringArray = OS.get_environment("AT").split(",")
		c.look_at_from_position(Vector3(float(q[0]), float(q[1]), float(q[2])), Vector3(float(q[3]), float(q[4]), float(q[5])))
	c.current = true
	for i: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/raw/look.png")
	get_tree().quit()
