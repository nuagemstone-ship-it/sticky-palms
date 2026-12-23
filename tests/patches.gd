extends Node3D
## Finds bare sand in the old sea and plans small patches of life there. Writes tests/raw/patches.json, copied to cave/patches.json by hand.


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var w: World = main.get("world")
	main.get("player").set("flat", false)
	main.get("player").set("frozen", true)
	while not w.ready_to_play:
		await get_tree().process_frame
	for i: int in 30:
		await get_tree().physics_frame
	var old: Array = (w.data["flora"] as Array).filter(func(d: Dictionary) -> bool: return float(d["p"][1]) > -60.0 and not d.has("patch"))
	var cells: Dictionary = {}
	for d: Dictionary in old:
		var k: Vector2i = Vector2i(floori(float(d["p"][0]) / 4.0), floori(float(d["p"][2]) / 4.0))
		if not cells.has(k):
			cells[k] = []
		(cells[k] as Array).append(d)
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 2312
	var out: Array = []
	var mids: Array[Vector3] = []
	var tints: Array[String] = ["ff8a5a", "ffc84a", "ff6a8a", "7ae0c0", "8a7aff", "5ac8ff", "ff9ad0", "c8f06a"]
	for t: int in 9000:
		var p: Vector3 = Vector3(r.randf_range(-92, 92), -3.0, r.randf_range(-88, 30))
		var g: Vector3 = w.ground(p, 40.0)
		var z: String = w.zone_at(g + Vector3.UP)
		if not z in ["reef", "meadow", "wreck", "ruins"] or g.y > -6.5 or w.water_level(g) < g.y + 4.0:
			continue
		var near: float = 99.0
		var like: Dictionary = {}
		var c: Vector2i = Vector2i(floori(g.x / 4.0), floori(g.z / 4.0))
		for a: int in range(-2, 3):
			for b: int in range(-2, 3):
				for d: Dictionary in cells.get(c + Vector2i(a, b), []):
					var q: float = w.v3(d["p"]).distance_to(g)
					if q < near:
						near = q
						like = d
		if like.is_empty() or near < 2.6 or mids.any(func(o: Vector3) -> bool: return o.distance_to(g) < 3.6) or not w.shoals._free(g + Vector3.UP * 1.2, 0.9):
			continue
		if w.hunt.digs.any(func(d: Dig) -> bool: return d.global_position.distance_to(g) < 2.4) or w.hunt.rocks.any(func(d: ScrollRock) -> bool: return d.global_position.distance_to(g) < 2.4):
			continue
		mids.append(g)
		var main_: String = ["coral_finger", "coral_branch", "coral_brain", "sponge_tube", "coral_soft", "coral_rose", "anemone", "coral_bubble"][r.randi() % 8]
		var many: int = r.randi_range(3, 5)
		for i: int in many:
			var m: String = main_ if i == 0 else ["seagrass", "seagrass", "starfish", "anemone", "seagrass", "coral_finger"][r.randi() % 6]
			var a: float = r.randf() * TAU
			var s: Vector3 = w.ground(g + Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else r.randf_range(0.45, 1.15)) + Vector3.UP * 1.2, 3.0)
			var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3.UP * 0.4, s + Vector3.DOWN * 0.4, 1))
			var n: Vector3 = h["normal"] if not h.is_empty() else Vector3.UP
			if n.y < 0.75:
				continue
			var size: float = r.randf_range(0.8, 1.25) if i == 0 else r.randf_range(0.45, 0.75)
			out.append({"m": m, "p": [snappedf(s.x, 0.001), snappedf(s.y, 0.001), snappedf(s.z, 0.001)], "n": [snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)], "s": snappedf(size, 0.01), "t": tints[r.randi() % 8] if m != "seagrass" else like["t"] if like["m"] == "seagrass" else "7ac86a", "y": snappedf(r.randf() * TAU, 0.01), "l": like["l"], "k": like.get("k", 0.6), "patch": 1})
	var f: FileAccess = FileAccess.open("res://tests/raw/patches.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("draws patches ", mids.size(), " plants ", out.size())
	get_tree().quit()
