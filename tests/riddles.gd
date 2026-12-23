extends Node3D
## Takes a picture of every place in the trench where a treasure can lie, for the picture scrolls. tools/riddles.py makes drawings of them.


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	for z: String in World.NAMES.keys():
		Game.story["seen"][z] = true
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: World = main.get("world")
	pl.flat = false
	pl.frozen = true
	pl.scripted = true
	for c: Node in pl.get_children():
		if c is Label:
			(c as Label).visible = false
	for p: Paw in pl.paws:
		p.visible = false
	while not w.ready_to_play:
		await get_tree().process_frame
	for i: int in 40:
		await get_tree().physics_frame
	w.motes.visible = false
	get_window().size = Vector2i(800, 700)
	pl.lamp.light_energy *= 1.4
	var out: Dictionary = {}
	for k: int in w.hunt.digs.size():
		var d: Dig = w.hunt.digs[k]
		if not d.zone in Trench.ZONES:
			continue
		var n: String = w.hunt.picture(k).get_file().get_basename()
		var at: Vector3 = d.global_position
		var best: float = -1e9
		var from: Vector3 = at + Vector3(4, 2.4, 0)
		for a: int in 24:      # from the side where most can be seen: far walls and something big behind it
			for h: float in [1.7, 2.8]:
				var v: Vector3 = Vector3(cos(a * TAU / 24.0), 0, sin(a * TAU / 24.0))
				var c: Vector3 = at + v * 5.2 + Vector3.UP * h
				if not w.shoals._free(c, 0.45) or not w.shoals._clear(c, at + Vector3.UP * 0.6, 0.15):
					continue
				var score: float = 0.0
				for s: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
					var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(c, c + (-v).rotated(Vector3.UP, s) * 40.0 + Vector3.UP * 2.0, 1)
					var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
					var far: float = 40.0 if hit.is_empty() else (hit["position"] as Vector3).distance_to(c)
					score += minf(far, 22.0) * 0.12
					if not hit.is_empty() and (hit["collider"] as Node).name != "Cave" and far < 26.0:      # something built
						score += 3.0
				if score > best:
					best = score
					from = c
		d.mark(false)
		pl.cam.look_at_from_position(from, at + Vector3.UP * 1.15)
		w._zone = ""
		w._cull_t = 0.0
		w._under = not w._under
		for i: int in 4:
			await get_tree().process_frame
			w._glide(from, 1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % n)
		var x: Vector2 = pl.cam.unproject_position(at + Vector3.UP * 0.05)
		out[n] = [x.x / 800.0, x.y / 700.0]
		print("draws ", n, " ", d.zone, " score ", snappedf(best, 0.1), " x ", out[n])
	var f: FileAccess = FileAccess.open("res://tests/raw/riddles.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	get_tree().quit()
