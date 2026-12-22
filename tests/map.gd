extends Node3D
## The map on your wrist, with simulated hands: it opens on a tap, never by accident while you run, and the arrow is where you really are.
## Run: godot --headless --fixed-fps 90 --path . res://tests/map.tscn

var main: Node3D
var pl: Player
var w: City
var map: WristMap
var fails: int = 0


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	if not good:
		fails += 1


func tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _ready() -> void:
	seed(3)
	Game.saving = false
	Game.fresh()
	Game.tune = Game.MOLEHAUL.duplicate()   # measured in the city's own metres; tests/size.gd tries the other sizes
	Game.resize()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	map = main.get("map")
	pl.scripted = true
	await tick(20)
	for step: String in ["taps", "closing", "where_am_i", "waypoint", "running", "way_everywhere"]:
		await call(step)
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


func place(p: Vector3, yaw: float) -> void:
	pl._put(p)
	pl.turn(yaw - pl.cam.global_rotation.y)
	pl.velocity = Vector3.ZERO
	down()
	await tick(12)


## Arms hanging down in front of you.
func down() -> void:
	for i: int in 2:
		pl.hands[i].ctrl.position = pl.cam.position + pl.cam.basis * Vector3(-0.24 if i == 0 else 0.24, -0.40, -0.20)
		pl.hands[i].ctrl.basis = Basis.IDENTITY


## Left wrist up, the watch looking at your face. The other hand waits next to it.
func look_at_watch() -> void:
	pl.hands[0].ctrl.transform = pl.cam.transform * WristMap.reading_pose(Vector3(-0.02, -0.24, -0.34))
	pl.hands[1].ctrl.transform = pl.cam.transform * Transform3D(Basis.from_euler(Vector3(-0.3, 0.5, 0)), Vector3(0.25, -0.25, -0.30))


## Brings the pointing finger of the right hand to a place, in a few steps like a real hand.
func reach(p: Vector3, frames: int = 14) -> void:
	for i: int in frames:
		var d: Vector3 = p - pl.hands[1].fingertip()
		pl.hands[1].ctrl.global_position += d * (0.35 if i < frames - 1 else 1.0)
		await tick()


func watch_at() -> Transform3D:
	return pl.hands[0].watch.global_transform


func tap() -> void:
	var t: Transform3D = watch_at()
	await reach(t.origin + t.basis.z * 0.10)
	await reach(t.origin + t.basis.z * 0.004)
	await reach(t.origin + t.basis.z * 0.10)


func taps() -> void:
	await place(Vector3(-62, 0.7, -4.4), 0.4)
	ok("the map starts closed", not map.open)
	look_at_watch()
	await tick(60)
	ok("holding your wrist up doesn't open it", not map.open)
	await tap()
	ok("a tap on the watch opens it", map.open and map.visible)
	await tick(30)
	var a: Vector3 = map.global_position - watch_at().origin
	ok("it floats over the wrist", a.y > 0.05 and a.length() < 0.30, "%.2f m above, %.2f m away" % [a.y, a.length()])
	var sz: AABB = map._model.mesh.get_aabb()
	ok("about 30 cm wide", absf(sz.size.x - 0.30) < 0.02, "%.3f m, %d triangles" % [sz.size.x, (map._model.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3])
	ok("the game goes on while it is open", not get_tree().paused)
	await tap()
	ok("a second tap closes it", not map.open)
	# a finger that only passes by, behind the arm or far in front
	await tick(60)
	var t: Transform3D = watch_at()
	await reach(t.origin + t.basis.z * 0.12 - t.basis.x * 0.2)
	await reach(t.origin + t.basis.z * 0.12 + t.basis.x * 0.2)
	ok("a hand that passes 12 cm in front doesn't open it", not map.open)


func open_it() -> void:
	look_at_watch()
	await tick(60)
	if not map.open:
		await tap()
	await tick(24)


func closing() -> void:
	await open_it()
	ok("open again", map.open)
	down()
	await tick(60)
	ok("lowering your arm closes it", not map.open)
	await open_it()
	pl.hands[0].ctrl.global_position = pl.head_pos() + Vector3(-0.2, -0.75, -0.2)   # push off the ground with that hand
	await tick(4)
	ok("running on that hand closes it at once", not map.open, "hand on the ground: %s" % (pl.hands[0].state != Hand.FREE))


## The arrow on the map against where you really are, in fourteen places and directions.
func where_am_i() -> void:
	var worst: float = 0.0
	var turned: float = 0.0
	for p: Vector3 in [Vector3(-107, .7, -8), Vector3(-62, .7, -4.4), Vector3(-15, .7, -4.4), Vector3(40, .7, -4.6), Vector3(93, .7, 40), Vector3(-100, .7, 44), Vector3(-31, .7, -66), Vector3(8, .7, -49), Vector3(92, .7, -47), Vector3(-15, 12.6, -36), Vector3(-30, -1.1, 62), Vector3(100, .7, -90), Vector3(-20, -1.7, -6.8), Vector3(45, .7, 80)]:
		var yaw: float = randf_range(-PI, PI)
		await place(p, yaw)
		map.visible = true
		map.open = true
		map._grow = 1.0
		await get_tree().process_frame
		await get_tree().process_frame
		var c: Vector3 = WristMap.to_city(map._me.position)
		var h: Vector3 = pl.head_pos()
		worst = maxf(worst, Vector2(c.x - h.x, c.z - h.z).length())
		var f: Vector3 = -pl.cam.global_basis.z
		var a: Vector3 = -map._me.basis.z.normalized()
		turned = maxf(turned, Vector2(f.x, f.z).angle_to(Vector2(a.x, a.z)) if Vector2(f.x, f.z).length() > 0.1 else 0.0)
		map.open = false
		map._grow = 0.0
	ok("the arrow is where you are", worst < 0.5, "never more than %.3f m off" % worst)
	ok("and looks where you look", absf(turned) < 0.03, "%.3f rad" % turned)
	# the houses on the map against the houses you can touch
	var bad: int = 0
	for b: Array in w.data["nav"]:
		if float(b[4]) < 2.0:
			continue
		var m: Vector3 = Vector3((float(b[0]) + float(b[2])) * 0.5, 1.0, (float(b[1]) + float(b[3])) * 0.5)
		if WristMap.to_city(WristMap.to_map(m)).distance_to(m * Vector3(1, 0, 1)) > 0.01:
			bad += 1
	ok("houses on the map stand where they stand in the city", bad == 0)


func waypoint() -> void:
	await place(Vector3(-62, 0.7, -4.4), 0.0)
	await open_it()
	ok("open for picking a place", map.open)
	var bank: Vector3 = w.v3([10.7, 0.0, -13.65])
	for i: int in 3:   # above the bank, then down onto it
		await reach(map.global_transform * (WristMap.to_map(bank) + Vector3(0.002, 0.06, 0.002)))
	await reach(map.global_transform * (WristMap.to_map(bank) + Vector3(0.002, 0.008, 0.002)))
	ok("touching the map picks a place", map.goal != Vector3.INF and map.goal.distance_to(bank) < 1.0, "%s" % map.goal)
	ok("the way there follows the streets", map.path.size() >= 3 and Streets.long(map.path) > Vector2(-62, -4.4).distance_to(Vector2(bank.x, bank.z)) - 1.0, "%d corners, %.0f m" % [map.path.size(), Streets.long(map.path)])
	await reach(map.global_transform * (WristMap.to_map(bank) + Vector3(0.0, 0.08, 0.0)))
	down()
	await tick(60)
	ok("closed, but the place stays", not map.open and map.goal != Vector3.INF)
	# the small arrow on the watch: turn around and it keeps pointing the same way in the world
	var worst: float = 0.0
	for k: int in 8:
		pl.turn(PI / 4.0)
		look_at_watch()
		await tick(4)
		var next: Vector2 = map.path[1] if map.path[1].distance_to(Vector2(pl.head_pos().x, pl.head_pos().z)) > 5.0 else map.path[2]
		var to: Vector3 = Vector3(next.x - pl.head_pos().x, 0, next.y - pl.head_pos().z).normalized()
		var wa: Watch = pl.hands[0].watch
		var tip: Vector3 = Vector3(-sin(wa._arrow.rotation.z), cos(wa._arrow.rotation.z), 0)   # right and up on the watch
		var right: Vector3 = (wa.global_basis.x * Vector3(1, 0, 1)).normalized()
		var real: Vector3 = right * tip.x + Vector3.UP.cross(right) * tip.y
		worst = maxf(worst, real.angle_to(to))
	ok("the arrow on the watch points the way", worst < 0.02 and pl.hands[0].watch._arrow.visible, "%.3f rad off, turning all the way around" % worst)
	await place(bank + Vector3(0, 0.7, 3.0), 0.0)
	await tick(10)
	ok("it goes away when you are there", map.goal == Vector3.INF and not pl.hands[0].watch._arrow.visible)


## Three minutes of running in all kinds of ways, arms crossing right over the watch. It may never open.
func running() -> void:
	var opened: int = 0
	var far: float = 0.0
	for style: int in 6:
		await place(Vector3(-92, 0.7, -5.0), -PI / 2)
		var wide: float = [0.24, 0.12, 0.04, 0.0, 0.18, 0.08][style]
		var beat: float = [2.0, 2.4, 3.0, 2.6, 1.6, 3.4][style]
		var t: float = 0.0
		var at: Vector3 = pl.head_pos()
		for i: int in 90 * 30:
			t += 1.0 / 90.0
			for h: int in 2:
				var a: float = t * TAU * beat * 0.5 + PI * h
				var s: float = -1.0 if h == 0 else 1.0
				var twist: float = sin(t * 1.7 + h) * 1.4 if style > 1 else 0.0
				pl.hands[h].ctrl.position = pl.cam.position + pl.cam.basis * Vector3(s * wide + (0.10 * sin(a) * -s if style == 3 else 0.0), -0.42 - 0.24 * cos(a), -0.12 - 0.34 * sin(a))
				pl.hands[h].ctrl.basis = pl.cam.basis * Basis.from_euler(Vector3(0.4 * sin(a), 0, twist))
			await tick()
			if map.open:
				opened += 1
				map.set_open(false)
			if absf(pl.head_pos().x) > 100.0 or absf(pl.head_pos().z) > 60.0 or i % 900 == 899:
				far += pl.head_pos().distance_to(at)
				pl._put(Vector3(-92, 0.7, -5.0))
				at = pl.head_pos()
		far += pl.head_pos().distance_to(at)
	ok("three minutes of wild running never opened it", opened == 0, "%d times, ran %.0f m" % [opened, far])


## A way from every building to every other one, and none of them is silly.
func way_everywhere() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var n: int = 0
	for a: String in map._place.keys():
		for b: String in map._place.keys():
			if a == b:
				continue
			n += 1
			var p: Vector3 = map._place[a]
			var q: Vector3 = map._place[b]
			var way: PackedVector2Array = map.streets.way(p, q)
			var least: float = Vector2(p.x - q.x, p.z - q.z).length()
			if way.size() < 2 or way[0].distance_to(Vector2(p.x, p.z)) > 0.6 or way[-1].distance_to(Vector2(q.x, q.z)) > 0.6 or Streets.long(way) > absf(p.x - q.x) + absf(p.z - q.z) + 40.0 or Streets.long(way) < least - 0.1:
				bad.append("%s to %s" % [a, b])
	ok("a sensible way between all %d pairs of places" % n, bad.is_empty(), ", ".join(bad))
