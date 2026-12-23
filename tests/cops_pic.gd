extends Node3D
## Pictures of the police at work: running at you, aiming, arresting, searching. Run with a screen: godot res://tests/cops_pic.tscn

func _ready() -> void:
	seed(3)
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	Game.resize()
	Game.night = OS.has_environment("NIGHT")
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: City = main.get("world")
	pl.scripted = true
	pl.start_at(Vector3(-28, 0.62, -9.7), -PI * 0.5)
	while not w.crowd.ways.ready_yet():
		await get_tree().process_frame
	for i: int in 30:
		await get_tree().process_frame
	pl.start_at(Vector3(-28, 0.62, -9.7), -PI * 0.5)
	var stars: int = int(OS.get_environment("STARS")) if OS.has_environment("STARS") else 1
	w.law.report("robbery", pl.head_pos(), false)
	w.law._send_t = 99.0
	Game.stars = stars
	for i: int in 4:
		var c: Cop = w.law.enlist(Vector3(-19 + i * 1.2, 0.08, -10.4 + 0.45 * i))
		c.arm(stars)
		c.yaw = PI * 0.5
		c.job = Cop.SEARCH
	w.law.see(pl.head_pos())
	for k: int in 7:
		for i: int in 14:
			for h: int in 2:
				pl.hands[h].ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), Vector3(-0.22 if h == 0 else 0.22, -0.20, -0.36) * Game.m)
			w.law._send_t = 99.0
			w.law.grip = 0.0
			Game.health = 100.0
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/cops_%d.png" % k)
		print("cops_", k, " ", w.law.phase, " stars ", Game.stars, " ", w.law.cops.map(func(c: Cop) -> String: return c.act))
	get_tree().quit()
