extends Node3D
## A look at single models: SHOT="name,name,..." (turn with TURN=degrees)

func _ready() -> void:
	var names: PackedStringArray = OS.get_environment("SHOT").split(",")
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.20, 0.46, 0.56)
	add_child(env)
	var cols: int = ceili(sqrt(names.size() * 1.5))
	var rows: int = ceili(float(names.size()) / cols)
	var turn: float = deg_to_rad(float(OS.get_environment("TURN")) if OS.has_environment("TURN") else 60.0)
	for i: int in names.size():
		var m: MeshInstance3D = Models.node(names[i])
		var b: AABB = m.mesh.get_aabb()
		var k: float = 0.86 / b.size[b.size.max_axis_index()]
		var h: Node3D = Node3D.new()
		add_child(h)
		h.position = Vector3((i % cols) - (cols - 1) * 0.5, (rows - 1) * 0.5 - i / cols, 0)
		h.basis = Basis(Vector3.RIGHT, 0.22) * Basis(Vector3.UP, turn)
		m.scale = Vector3.ONE * k
		m.position = -b.get_center() * k
		h.add_child(m)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows, cols * 9.0 / 16.0) * 1.02
	cam.position = Vector3(0, 0, 6)
	add_child(cam)
	for i: int in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/raw/gallery.png")
	print("draws")
	get_tree().quit()
