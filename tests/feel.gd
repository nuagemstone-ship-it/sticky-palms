extends Node3D
## Is the movement still exactly Molehaul's? Drives the hands in a copy of one of its caves and compares every number with what Molehaul
## itself did in the same place. Run: HZ=90 godot --headless --fixed-fps 90 --path . res://tests/feel.tscn   (HZ = 72, 90 or 120)

const WANT: Dictionary = {   # measured in Molehaul 0.9 itself, in this same cave: metres and metres per second
	90: {"run": 15.4994, "top": 8.8841, "jump": 3.4752, "push": 1.2177, "squeezed": 1.2177, "resting": 2.9912, "plant": 0.0000, "wall": 3.2678, "land": 0.2795, "climb": 7.3800, "hang": 0.0051, "shove": 5.5010},
	72: {"run": 14.4524, "top": 9.7239, "jump": 3.3901, "push": 1.2366, "squeezed": 1.2366, "resting": 2.7375, "plant": 0.0000, "wall": 4.5702, "land": 0.2710, "climb": 7.3413, "hang": 0.0066, "shove": 5.5777},
	120: {"run": 16.4201, "top": 9.6427, "jump": 3.4900, "push": 1.2157, "squeezed": 1.2157, "resting": 2.9247, "plant": 0.0000, "wall": 1.6742, "land": 0.2851, "climb": 7.3917, "hang": 0.0049, "shove": 4.7954},
}
var DT: float = 1.0 / 90.0
var pl: Player
var fails: int = 0
var want: Dictionary = {}


## The cave from Molehaul, nothing else in it.
class Gym extends Place:
	func _ready() -> void:
		var c: Node = (load("res://tests/gym/molehaul_cave.scn") as PackedScene).instantiate()
		for m: Node in c.get_children():
			if m is MeshInstance3D:
				(m as MeshInstance3D).visible = false
		add_child(c)


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	if not good:
		fails += 1


## The same as Molehaul to the millimetre.
func same(what: String, v: float) -> void:
	ok("    same as Molehaul: " + what, absf(v - float(want[what])) < 0.0011, "%.4f, Molehaul %.4f" % [v, want[what]])


func _ready() -> void:
	seed(5)
	var hz: int = int(OS.get_environment("HZ")) if OS.has_environment("HZ") else 90
	Engine.physics_ticks_per_second = hz
	DT = 1.0 / hz
	want = WANT[hz]
	Game.saving = false
	Game.fresh()
	Game.tune = Game.MOLEHAUL.duplicate()
	Game.resize()
	var gym: Gym = Gym.new()
	pl = Player.new()
	pl.world = gym
	pl.scripted = true
	add_child(gym)
	add_child(pl)
	for p: Hand in pl.hands:
		p.add_to_group("hands")
	pl._put(Vector3(0, -2.0, 3.6))
	await tick(10)
	for step: String in ["rest", "slopes", "run", "jump", "feel", "landing", "climb", "shove", "turn_by_wall"]:
		await call(step)
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


func tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func hand(i: int, off: Vector3) -> void:
	pl.hands[i].ctrl.global_position = pl.head_pos() + off


func idle_hands() -> void:
	hand(0, Vector3(-0.25, -0.3, -0.25))
	hand(1, Vector3(0.25, -0.3, -0.25))


func tuck() -> void:
	hand(0, Vector3(-0.05, -0.2, 0))
	hand(1, Vector3(0.05, -0.2, 0))


func grip(i: int, on: bool) -> void:
	var p: Hand = pl.hands[i]
	p.grip_edge = on and not p.grip
	p.grip = on


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _ease(t: float) -> float:
	return t * t * t * (10.0 - 15.0 * t + 6.0 * t * t)


func stroke(i: int, a: Vector3, b: Vector3, secs: float) -> void:
	# absolute controller path in play space, so body motion does not cheat
	var n: int = int(secs / DT)
	var org: XROrigin3D = pl.origin
	var headl: Vector3 = pl.cam.position
	for k: int in n:
		var off: Vector3 = a.lerp(b, _ease(float(k + 1) / n))
		if i == 2:
			pl.hands[0].ctrl.position = headl + Vector3(-0.25, 0, 0) + off
			pl.hands[1].ctrl.position = headl + Vector3(0.25, 0, 0) + off
		else:
			pl.hands[i].ctrl.position = headl + Vector3(-0.25 if i == 0 else 0.25, 0, 0) + off
		await tick()


func rest() -> void:
	pl._put(Vector3(0, -1.8, 2.5))
	idle_hands()
	await tick(150)
	var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3.DOWN * 3)
	var a: Vector3 = pl.head_pos()
	await tick(90)
	ok("stands still on the floor", not h.is_empty() and pl.head_pos().distance_to(a) < 0.02, "head %.2f m up, drift %.3f m" % [a.y - (h["position"] as Vector3).y, pl.head_pos().distance_to(a)])


func slopes() -> void:
	# drop onto sloping ground in many places without using your hands: you must stay put
	var bad: int = 0
	var tried: int = 0
	var worst: float = 0.0
	for k: int in 400:
		if tried >= 25:
			break
		var h: Dictionary = ray(Vector3(randf_range(-10, 10), -2.5, randf_range(-40, -22)), Vector3(0, 0, 0) + Vector3(0, -30, 0) + Vector3(0, 0, 0))
		var x: Vector3 = Vector3(randf_range(-10, 10), -3.0, randf_range(-40, -22))
		h = ray(x, x + Vector3.DOWN * 9)
		if h.is_empty() or (h["normal"] as Vector3).y > 0.93 or (h["normal"] as Vector3).y < 0.62:
			continue
		pl._put((h["position"] as Vector3) + Vector3.UP * 0.75)
		tuck()
		await tick(35)
		if not pl.on_ground:
			continue
		tried += 1
		var a: Vector3 = pl.head_pos()
		await tick(60)
		worst = maxf(worst, pl.head_pos().distance_to(a))
		if pl.head_pos().distance_to(a) > 0.03:
			bad += 1
	ok("you don't slide on slopes unless you push", bad == 0 and tried > 10, "%d slopes, worst drift %.3f m" % [tried, worst])


func run() -> void:
	pl._put(Vector3(0, -2.0, 4.0))
	idle_hands()
	await tick(60)
	var a: Vector3 = pl.head_pos()
	var top: float = 0.0
	for c: int in 4:
		for i: int in 2:
			await stroke(i, Vector3(0, -0.52, -0.45), Vector3(0, -0.70, 0.30), 0.18)
			top = maxf(top, Vector2(pl.velocity.x, pl.velocity.z).length())
			await stroke(i, Vector3(0, -0.45, 0.30), Vector3(0, -0.3, -0.45), 0.10)
			top = maxf(top, Vector2(pl.velocity.x, pl.velocity.z).length())
	var d: Vector3 = pl.head_pos() - a
	ok("runs forward by pushing the floor", d.z < -6.0 and absf(d.x) < 2.0, "%.1f m in 2.2 s, top speed %.1f m/s" % [-d.z, top])
	same("run", -d.z)
	same("top", top)


func jump() -> void:
	pl._put(Vector3(0, -2.0, 2.0))
	idle_hands()
	await tick(60)
	var y: float = pl.head_pos().y
	await stroke(2, Vector3(0, -0.40, -0.1), Vector3(0, -0.95, -0.1), 0.14)
	await stroke(2, Vector3(0, -0.70, -0.1), Vector3(0, -0.3, -0.1), 0.08)
	var top: float = y
	for k: int in 90:
		await tick()
		top = maxf(top, pl.head_pos().y)
	ok("hard push down jumps high", top - y > 0.7 and top - y < 3.6, "%.2f m high" % (top - y))
	same("jump", top - y)


func _peak(y: float) -> float:
	var top: float = y
	for k: int in 100:
		await tick()
		top = maxf(top, pl.head_pos().y)
	return top - y


func feel() -> void:
	# an ordinary push, then relax the arms slowly like a person does
	pl._put(Vector3(0, -2.0, 2.0))
	idle_hands()
	await tick(60)
	var y: float = pl.head_pos().y
	await stroke(2, Vector3(0, -0.42, -0.15), Vector3(0, -0.88, -0.1), 0.26)
	var h: float = await _peak(y)
	ok("ordinary push jumps, even if you don't pull your hands back", h > 0.55 and h < 2.2, "%.2f m" % h)
	same("push", h)

	# same, with grip squeezed the whole time, as people hold controllers
	pl._put(Vector3(0, -2.0, 2.0))
	idle_hands()
	grip(0, true)
	grip(1, true)
	await tick(60)
	y = pl.head_pos().y
	await stroke(2, Vector3(0, -0.42, -0.15), Vector3(0, -0.88, -0.1), 0.26)
	h = await _peak(y)
	ok("holding grip doesn't glue you to the ground", h > 0.55, "%.2f m" % h)
	same("squeezed", h)
	grip(0, false)
	grip(1, false)

	# one hand resting on the ground while the other pushes
	pl._put(Vector3(0, -2.0, 4.0))
	idle_hands()
	await tick(60)
	hand(0, Vector3(-0.3, -0.62, 0.0))
	await tick(20)
	var z: float = pl.head_pos().z
	await stroke(1, Vector3(0, -0.50, -0.45), Vector3(0, -0.72, 0.25), 0.22)
	await tick(45)
	ok("a resting hand doesn't hold you back", z - pl.head_pos().z > 1.2, "%.1f m" % (z - pl.head_pos().z))
	same("resting", z - pl.head_pos().z)

	# flying forward, then planting a hand: it must stop you
	pl._put(Vector3(0, -2.35, 5.0))
	idle_hands()
	await tick(4)
	pl.velocity = Vector3(0, 0, -6.0)
	await tick(3)
	for k: int in 10:
		pl.hands[1].ctrl.position = pl.cam.position + Vector3(0.25, -0.3, -0.3).lerp(Vector3(0.25, -0.75, -0.3), (k + 1) / 10.0)
		await tick()
	await tick(6)
	var v: float = Vector2(pl.velocity.x, pl.velocity.z).length()
	z = pl.head_pos().z
	await tick(20)
	ok("planting a hand stops you", absf(pl.head_pos().z - z) < 0.12, "%.2f m drift, %.1f m/s" % [absf(pl.head_pos().z - z), v])
	same("plant", absf(pl.head_pos().z - z))

	# leaning on a wall without grip must not hold you up
	pl._put(Vector3(1, -40, -72))
	idle_hands()
	var wall: Dictionary = {}
	for k: int in 24:   # find a wall with nothing to stand on below it
		var d: Vector3 = Vector3(cos(TAU * k / 24), 0, sin(TAU * k / 24))
		var t: Dictionary = ray(pl.head_pos(), pl.head_pos() + d * 20)
		if not t.is_empty() and absf((t["normal"] as Vector3).y) < 0.35:
			var c: Vector3 = (t["position"] as Vector3) - d * 0.5
			if ray(c, c + Vector3.DOWN * 4.0).is_empty():
				wall = {"position": t["position"], "d": d}
				break
	var wd: Vector3 = wall["d"]
	pl._put((wall["position"] as Vector3) - wd * 0.5)
	y = pl.head_pos().y
	for i: int in 2:
		hand(i, wd * 0.6 + wd.cross(Vector3.UP) * (-0.2 if i == 0 else 0.2) + Vector3.DOWN * 0.15)
	await tick(90)
	ok("no Spider-Man: a bare hand slides down walls", y - pl.head_pos().y > 0.6, "slid %.1f m" % (y - pl.head_pos().y))
	same("wall", y - pl.head_pos().y)
	idle_hands()


func landing() -> void:
	# coming down fast must not turn into a long slide
	var worst: float = 0.0
	for k: int in 4:
		pl._put(Vector3(-4.0 if k % 2 == 0 else 4.0, -1.2, 3.0))
		tuck()
		await tick(3)
		pl.velocity = Vector3(5.0 if k % 2 == 0 else -5.0, 0.5, 0)
		pl._powered = true
		pl._push_t = 1.0
		var a: Vector3 = Vector3.INF
		for i: int in int(2.0 / DT):
			await tick()
			tuck()
			if a == Vector3.INF and pl.on_ground:
				a = pl.head_pos()
		if a != Vector3.INF:
			worst = maxf(worst, Vector2(pl.head_pos().x - a.x, pl.head_pos().z - a.z).length())
	ok("landing at speed doesn't make you slide", worst < 0.65 and worst > 0.0, "%.2f m at most" % worst)
	same("land", worst)


func climb() -> void:
	# grab a shaft wall and go up hand over hand
	pl._put(Vector3(1, -40, -72))
	var best: Dictionary = {}
	for k: int in 16:
		var d: Vector3 = Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16))
		var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + d * 20)
		if not h.is_empty() and (best.is_empty() or (h["position"] as Vector3).distance_to(pl.head_pos()) > (best["position"] as Vector3).distance_to(pl.head_pos()) and absf((h["normal"] as Vector3).y) < 0.4):
			best = h
	var n: Vector3 = best["normal"]
	n = Vector3(n.x, 0, n.z).normalized()
	pl._put((best["position"] as Vector3) + n * 0.45)
	pl.cam.look_at(pl.head_pos() - n)
	await tick(1)
	pl.yaw = atan2(n.x, n.z)
	var y0: float = pl.head_pos().y
	var side: Vector3 = Vector3.UP.cross(n)
	var held: bool = true
	for c: int in 9:
		var i: int = c % 2
		var x: Vector3 = side * (-0.2 if i == 0 else 0.2) + Vector3.UP * 0.35
		var from: Vector3 = pl.head_pos() + x * 0.6
		var h2: Dictionary = ray(pl.head_pos(), pl.head_pos() + x - n * 1.2)
		var aim: Vector3 = (h2["position"] if not h2.is_empty() else pl.head_pos() + x - n) - n * 0.06
		for k: int in 12:
			pl.hands[i].ctrl.global_position = from.lerp(aim, (k + 1) / 12.0)
			if k == 7:
				grip(i, true)
			await tick()
		if not pl.hands[i].grabbed:
			print("  missed grab ", c, " hand ", pl.hands[i].pos, " aim ", aim, " head ", pl.head_pos(), " hit ", h2.get("position"))
		held = held and pl.hands[i].grabbed
		grip(1 - i, false)
		var s: Vector3 = pl.hands[i].ctrl.position
		var pull: Vector3 = Vector3.DOWN * 0.75 + n * (pl.head_pos().distance_to(aim + n * 0.06 - x) - 0.42)
		for k: int in 22:
			pl.hands[i].ctrl.position = s.lerp(s + pull, (k + 1) / 22.0)
			await tick()
	var y1: float = pl.head_pos().y
	var a: Vector3 = pl.head_pos()
	await tick(90)
	ok("climbs a wall hand over hand", y1 - y0 > 4.0 and held, "%.1f m up in 9 pulls, every grab held: %s" % [y1 - y0, held])
	same("climb", y1 - y0)
	ok("hangs from one hand without slipping", pl.head_pos().distance_to(a) < 0.10, "moved %.3f m in 1 s" % pl.head_pos().distance_to(a))
	same("hang", pl.head_pos().distance_to(a))
	grip(0, false)
	grip(1, false)
	idle_hands()
	pl._put(Vector3(1, -40, -72))
	a = pl.head_pos()
	tuck()
	await tick(45)
	ok("falls when it lets go", pl.head_pos().y < a.y - 0.4)
	pl.cam.rotation = Vector3.ZERO


func shove() -> void:
	# push off a wall sideways while in the air
	pl._put(Vector3(0, -1.0, 0))
	var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3(0, 0, 14))
	pl._put((h["position"] as Vector3) + Vector3(0, 0, -0.55))
	var z: float = pl.head_pos().z
	await stroke(2, Vector3(0, -0.15, 0.2), Vector3(0, -0.15, 0.95), 0.16)
	await stroke(2, Vector3(0, -0.15, 0.4), Vector3(0, -0.3, 0.0), 0.08)
	await tick(40)
	ok("shoves off a wall", z - pl.head_pos().z > 1.0, "%.1f m away from it" % (z - pl.head_pos().z))
	same("shove", z - pl.head_pos().z)


func turn_by_wall() -> void:
	# snap turning next to a wall must not put a hand through it
	pl._put(Vector3(0, -1.0, 0))
	var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3(0, 0, 14))
	pl._put((h["position"] as Vector3) + (h["normal"] as Vector3) * 0.35)
	hand(0, Vector3(-0.6, -0.1, 0))
	hand(1, Vector3(0.6, -0.1, 0))
	var bad: int = 0
	for k: int in 8:
		await tick(6)
		pl.turn(PI / 4.0)
		await tick(2)
		for p: Hand in pl.hands:
			if not ray(pl.head_pos(), p.pos).is_empty():
				bad += 1
	ok("snap turning by a wall keeps hands on your side", bad == 0, "%d bad" % bad)
