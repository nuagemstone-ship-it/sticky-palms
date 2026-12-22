extends Node3D
## Walks the whole city: is there ground everywhere, can you get out of the hideout, up on a roof, down into the drains and out again, into the sea?
## Run: godot --headless --fixed-fps 90 --path . res://tests/city.tscn

var main: Node3D
var pl: Player
var w: City
var fails: int = 0


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	if not good:
		fails += 1


func tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _ready() -> void:
	seed(9)
	Game.saving = false
	Game.fresh()
	Game.tune = Game.MOLEHAUL.duplicate()   # measured in the city's own metres; tests/size.gd tries the other sizes
	Game.resize()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	pl.scripted = true
	await tick(20)
	var only: String = OS.get_environment("ONLY")
	for step: String in only.split(",") if only != "" else ["ground", "falling", "out_of_the_door", "roofs", "drains", "swimming", "both_times_of_day"]:
		await call(step)
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


func grip(i: int, on: bool) -> void:
	var p: Hand = pl.hands[i]
	p.grip_edge = on and not p.grip
	p.grip = on


func idle() -> void:
	for i: int in 2:
		grip(i, false)
		pl.hands[i].ctrl.global_position = pl.head_pos() + pl.cam.global_basis * Vector3(-0.25 if i == 0 else 0.25, -0.28, -0.22)


func place(p: Vector3, facing: Vector3) -> void:
	pl._put(p)
	pl.velocity = Vector3.ZERO
	pl.cam.look_at(pl.cam.global_position + facing)
	idle()
	await tick(3)


func inside_house(x: float, z: float, by: float = 0.3) -> bool:
	for b: Array in w.data["nav"]:
		if x > float(b[0]) - by and x < float(b[2]) + by and z > float(b[1]) - by and z < float(b[3]) + by:
			return true
	return false


func hole(x: float, z: float) -> bool:
	for h: Array in w.data["holes"]:
		if absf(x - float(h[0])) < float(h[2]) + 0.15 and absf(z - float(h[1])) < float(h[2]) + 0.15:
			return true
	for p: Dictionary in w.data["pools"]:
		var r: Array = p["r"]
		if x > float(r[0]) - 0.3 and x < float(r[2]) + 0.3 and z > float(r[1]) - 0.3 and z < float(r[3]) + 0.3:
			return true
	return false


## A look down every metre and a half: there has to be something to stand on.
func ground() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var n: int = 0
	var x: float = -117.0
	while x < 108.0:
		var z: float = -105.6
		while z < 80.0:
			if not inside_house(x, z) and not hole(x, z):
				n += 1
				var top: float = 1.6 if z < 52.6 else 0.9
				var h: Dictionary = ray(Vector3(x, top, z), Vector3(x, -4.2, z))
				var low: float = -0.12 if z < 52.6 else -3.6
				if h.is_empty() or (h["position"] as Vector3).y < low:
					bad.append("(%.1f, %.1f)" % [x, z])
			z += 1.5
		x += 1.5
	ok("ground under every step", bad.is_empty(), "%d places looked at, %d holes %s" % [n, bad.size(), " ".join(bad.slice(0, 8))])


## Dropped from the sky in 160 places, you always land on something and never go through.
func falling() -> void:
	var bad: PackedStringArray = PackedStringArray()
	for i: int in 160:
		var p: Vector3 = Vector3(randf_range(-115, 106), 0, randf_range(-104, 76))
		var h: Dictionary = ray(p + Vector3.UP * 60, p + Vector3.DOWN * 5)
		if h.is_empty():
			continue
		var y: float = (h["position"] as Vector3).y
		pl._put(Vector3(p.x, y + 2.2, p.z))
		pl.velocity = Vector3(randf_range(-3, 3), -9.0, randf_range(-3, 3))
		idle()
		await tick(75)
		var q: Vector3 = pl.head_pos()
		if q.y < -3.6 or w.inside_solid(q):
			bad.append("%s ended at %s" % [p.snappedf(0.1), q.snappedf(0.1)])
	ok("you never fall through anything", bad.is_empty(), "; ".join(bad))


## Runs with both arms in one direction, the way you do it yourself.
func run(dir: Vector3, secs: float) -> void:
	var side: Vector3 = dir.cross(Vector3.UP)
	var t: float = 0.0
	for i: int in int(secs * 90):
		t += 1.0 / 90.0
		for h: int in 2:
			var a: float = t * TAU * 1.5 + PI * h
			pl.hands[h].ctrl.global_position = pl.head_pos() + side * (-0.2 if h == 0 else 0.2) - dir * 0.38 * cos(a) + Vector3.DOWN * (0.52 - 0.22 * sin(a))
		await tick()


func out_of_the_door() -> void:
	await place(City.HOME, Vector3(1, 0, 0.3))
	await tick(30)
	ok("a new game starts standing in the hideout", absf(pl.head_pos().y - 0.65) < 0.2, "%s" % pl.head_pos().snappedf(0.01))
	await place(Vector3(-110.6, 0.7, -8.48), Vector3(1, 0, 0))
	await run(Vector3(1, 0, 0), 2.5)
	idle()
	await tick(40)
	ok("you can run out of the front door", pl.head_pos().x > -107.5, "%.1f m past the door" % (pl.head_pos().x + 108.9))


## Hand over hand up a wall and over the edge, onto the roof.
func climb_to_roof(at: Vector3, n: Vector3, roof: float, out_z: float = INF) -> bool:
	await place(at, -n)
	var side: Vector3 = Vector3.UP.cross(n)
	for c: int in 60:
		var i: int = c % 2
		var x: Vector3 = side * (-0.17 if i == 0 else 0.17) + Vector3.UP * 0.30
		var from: Vector3 = pl.head_pos() + x * 0.6
		var h: Dictionary = ray(pl.head_pos() + x + n * 0.1, pl.head_pos() + x - n * 1.4)
		var aim: Vector3 = (h["position"] as Vector3) - n * 0.05 if not h.is_empty() else pl.head_pos() + x - n * 0.62
		if h.is_empty():   # past the edge: reach over it and hold the top
			for far: float in [0.62, 0.74, 0.86, 0.98]:
				var e: Vector3 = pl.head_pos() + side * (-0.17 if i == 0 else 0.17) - n * far
				var d: Dictionary = ray(e + Vector3.UP * 0.4, e + Vector3.DOWN * 0.7)
				if not d.is_empty() and (d["normal"] as Vector3).y > 0.7:
					aim = (d["position"] as Vector3) - n * 0.05 + Vector3.UP * 0.03
					break
		for k: int in 10:
			pl.hands[i].ctrl.global_position = from.lerp(aim, (k + 1) / 10.0)
			if k == 6:
				grip(i, true)
			await tick()
			if pl.hands[i].grabbed and k > 6:   # got it: don't push yourself away from the wall
				break
		if OS.has_environment("DBG") and c < 14:
			print("  c", c, " head ", pl.head_pos().snappedf(0.01), " aim ", aim.snappedf(0.01), " hand ", pl.hands[i].pos.snappedf(0.01), " state ", pl.hands[i].state, " hit ", h.get("position", "-"), " vel ", pl.velocity.snappedf(0.01))
		grip(1 - i, false)
		var s: Vector3 = pl.hands[i].ctrl.position
		var pull: Vector3 = Vector3.DOWN * 0.72 + (n * 0.62 if h.is_empty() else n * ((pl.head_pos() - (h["position"] as Vector3)).dot(n) - 0.42))   # stay close to the wall
		for k: int in 16:
			pl.hands[i].ctrl.position = s.lerp(s + pull, (k + 1) / 16.0)
			await tick()
		if out_z != INF and pl.head_pos().y > 0.35 and pl.head_pos().z < out_z:   # out of the hole and next to it
			break
		if out_z == INF and pl.head_pos().y > roof + 0.45 and h.is_empty() and w.inside_solid(Vector3(pl.head_pos().x, roof - 0.4, pl.head_pos().z)):
			break
	idle()
	await tick(60)
	return pl.head_pos().y > roof + 0.2


func roofs() -> void:
	for t: Array in [["the corner store", Vector3(-9.2, 0.7, -17.0), Vector3(1, 0, 0), 4.2], ["the bank", Vector3(1.2, 0.7, -21.0), Vector3(-1, 0, 0), 4.9], ["the motel", Vector3(-80.0, 0.7, 19.0), Vector3(0, 0, -1), 3.9]]:
		var good: bool = await climb_to_roof(t[1], t[2], t[3])
		ok("up the wall onto the roof of " + str(t[0]), good, "head at %.1f m, roof at %.1f m" % [pl.head_pos().y, t[3]])


func drains() -> void:
	for s: Array in w.data["shafts"]:
		await place(Vector3(float(s[0]), 0.9, float(s[1]) + 0.1), Vector3(0, 0, -1))
		await tick(110)
		var y: float = pl.head_pos().y
		if not (y < -1.3 and y > -2.4):
			ok("down the hole at " + str(s[2]), false, "head at %.2f m" % y)
			continue
		var good: bool = await climb_to_roof(Vector3(float(s[0]), y, float(s[1]) - 0.02), Vector3(0, 0, 1), 0.1, float(s[1]) - 0.62)
		ok("down and up again at " + str(s[2]), good, "head at %.1f m" % pl.head_pos().y)
	# from one end of the long tunnel to the other there is always a floor and room for your head
	var bad: int = 0
	var x: float = -116.0
	while x < 107.0:
		var f: Dictionary = ray(Vector3(x, -1.3, -4.95), Vector3(x, -4.5, -4.95))
		if f.is_empty() or not ray(Vector3(x, -1.75, -4.95), Vector3(x + 0.5, -1.75, -4.95)).is_empty():
			bad += 1
		x += 0.5
	ok("the long tunnel is open from the harbor to the marina", bad == 0, "%d spots blocked" % bad)


func swimming() -> void:
	await place(Vector3(-124.0, -1.0, -40), Vector3(1, 0, 0))
	await tick(200)
	ok("the sea carries you", pl.in_water and pl.head_pos().y > -5.5, "head at %.1f m" % pl.head_pos().y)


func both_times_of_day() -> void:
	Game.night = true
	Game.night_changed.emit(true)
	await tick(3)
	ok("night comes on", w.night)
	Game.night = false
	Game.night_changed.emit(false)
	await tick(3)
	ok("and day again", not w.night)
