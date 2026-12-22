extends Node3D
## can a hand get under the ground anywhere?
func _ready() -> void:
	Game.saving = false
	Game.fresh()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: City = main.get("world")
	w.crowd.on = false
	pl.scripted = true
	for i: int in 10:
		await get_tree().physics_frame
	seed(7)
	var h: Hand = pl.hands[1]
	var bad: int = 0
	var where: Dictionary = {}
	var n: int = 0
	var ax: Array = w.data["ax"]
	var sz: Array = w.data["sz"]
	for i: int in 60000:
		var x: float = randf_range(-116, 107)
		var z: float = randf_range(-105, 52)
		var road: bool = false
		for a: Variant in ax:
			road = road or absf(x - float(a)) < 2.9
		for a: Variant in sz:
			road = road or absf(z - float(a)) < 2.9
		var from: Vector3 = Vector3(x, randf_range(0.2, 0.6), z)
		if w.inside_solid(from) or not h._wall(from, 0.05).is_empty():
			continue
		var skip: bool = false
		for q: Array in w.data["holes"]:
			skip = skip or Vector2(x - float(q[0]), z - float(q[1])).length() < 1.6
		for q: Dictionary in w.data["pools"]:
			var r: Array = q["r"]
			skip = skip or (x > float(r[0]) - 1.0 and x < float(r[2]) + 1.0 and z > float(r[1]) - 1.0 and z < float(r[3]) + 1.0)
		if skip:
			continue
		n += 1
		var to: Vector3 = Vector3(x + randf_range(-0.5, 0.5), randf_range(-0.6, -0.02), z + randf_range(-0.5, 0.5))
		var r: Array = h._sweep(from, to)
		var p: Vector3 = r[0]
		# and again from there, the way the game does it while you lean on the ground
		for k: int in 3:
			var r2: Array = h._sweep(p, to + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)))
			p = r2[0]
		if p.y < 0.05:
			bad += 1
			var key: String = "road" if road else "pavement"
			where[key] = int(where.get(key, 0)) + 1
			if bad < 12:
				print("under at ", p, " from ", from, " to ", to, " hit ", r[1], " ", key)
	print("tried ", n, " under the ground ", bad, " ", where, " pieces ", w.pieces)
	# walls and roofs: from the street up to 30 m
	n = 0
	bad = 0
	for i: int in 60000:
		var nav: Array = w.data["nav"][randi() % (w.data["nav"] as Array).size()]
		var y: float = randf_range(0.3, float(nav[4]) + 0.4)
		var side: int = randi() % 4
		var x: float = randf_range(float(nav[0]), float(nav[2]))
		var z: float = randf_range(float(nav[1]), float(nav[3]))
		var into: Vector3 = Vector3.ZERO
		match side:
			0: x = float(nav[0]) - 0.35; into = Vector3(1, 0, 0)
			1: x = float(nav[2]) + 0.35; into = Vector3(-1, 0, 0)
			2: z = float(nav[1]) - 0.35; into = Vector3(0, 0, 1)
			3: z = float(nav[3]) + 0.35; into = Vector3(0, 0, -1)
		if y > float(nav[4]):
			into = Vector3.DOWN
			x = randf_range(float(nav[0]) + 0.6, float(nav[2]) - 0.6)
			z = randf_range(float(nav[1]) + 0.6, float(nav[3]) - 0.6)
		var from: Vector3 = Vector3(x, y, z)
		if w.inside_solid(from) or not h._wall(from, 0.05).is_empty():
			continue
		var to: Vector3 = from + into * 0.7 + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
		if not w.inside_solid(to):
			continue
		n += 1
		var r: Array = h._sweep(from, to)
		if w.inside_solid(r[0]):
			bad += 1
			if bad < 8:
				print("inside a wall at ", r[0], " from ", from, " to ", to)
	print("walls: tried ", n, " inside ", bad)
	get_tree().quit()
