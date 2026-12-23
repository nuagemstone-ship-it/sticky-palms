extends Node3D
## Pictures of your hands: every pose from a few sides.  r.sh shot x hands

func _ready() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.42, 0.52)
	add_child(env)
	var poses: Array = [[0.0, 0.04, 0.04], [0.25, 0.3, 0.3], [0.9, 1.0, 1.0], [0.9, 0.0, 1.0], [0.0, 1.0, 1.0], [0.45, 0.72, 0.72]]
	var turns: Array[Vector3] = [Vector3(0.3, PI * 0.5, 0), Vector3(0.3, -PI * 0.5, 0), Vector3(1.2, 0.5, 0)]
	for y: int in 3:
		for x: int in 6:
			var h: HandModel = HandModel.new()
			h.build(y != 1)
			var w: Array[float] = []
			w.assign(poses[x])
			h.pose(w, 9.0)
			h.basis = Basis.from_euler(turns[y]) * Basis(Vector3(1, 0, 0), PI)
			h.position = Vector3(-0.70 + 0.28 * x, 0.27 - 0.27 * y, 0)
			h.watch.text = "12 m"
			add_child(h)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 40
	cam.position = Vector3(0, 0, 1.25)
	add_child(cam)
	for i: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/raw/hands.png")
	print("draws")
	get_tree().quit()
