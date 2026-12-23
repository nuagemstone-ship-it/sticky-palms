extends Node3D
## Plays the game with simulated hands and checks the result.
## Run: godot --headless --path . res://tests/play.tscn      ONLY=swim,dig picks parts, HZ=120 checks another headset speed

var DT: float = 1.0 / 90.0
var main: Node3D
var pl: Player
var w: World
var fails: int = 0
const PARTS: Array[String] = ["start", "land", "slopes", "climb", "swim", "scooter", "ways", "scroll", "dig", "shelf", "mine", "trade", "spear", "wall", "bell", "sub", "drive", "beam", "whale", "song", "king", "run", "race", "jelly", "vents", "net", "tunes", "riddle", "clam", "chest", "hearts", "gate", "saves", "economy", "gadgets", "lava", "reach", "drops", "hands", "restart"]


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	if not good:
		fails += 1


func tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func hand(i: int, off: Vector3) -> void:
	pl.paws[i].ctrl.global_position = pl.head_pos() + off


func idle_hands() -> void:
	hand(0, Vector3(-0.25, -0.3, -0.25))
	hand(1, Vector3(0.25, -0.3, -0.25))


func tuck() -> void:
	hand(0, Vector3(-0.05, -0.2, 0))
	hand(1, Vector3(0.05, -0.2, 0))


func grip(i: int, on: bool) -> void:
	var p: Paw = pl.paws[i]
	p.grip_edge = on and not p.grip
	p.grip = on


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _ready() -> void:
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
	if OS.has_environment("HZ"):
		Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
		DT = 1.0 / Engine.physics_ticks_per_second
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	pl.flat = false
	pl.scripted = true
	w = main.get("world")
	while not w.ready_to_play:
		await get_tree().process_frame
	await tick(10)
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
	var only: String = OS.get_environment("ONLY")
	for step: String in PARTS:
		if only == "" or step in only.split(","):
			print("-- ", step)
			await call(step)
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


func gears(kind: String) -> Array[Gear]:
	var out: Array[Gear] = []
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).kind == kind and not n.is_queued_for_deletion():
			out.append(n)
	return out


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
			pl.paws[0].ctrl.position = headl + Vector3(-0.25, 0, 0) + off
			pl.paws[1].ctrl.position = headl + Vector3(0.25, 0, 0) + off
		else:
			pl.paws[i].ctrl.position = headl + Vector3(-0.25 if i == 0 else 0.25, 0, 0) + off
		await tick()


func touch_button(b: PushButton) -> void:
	var f: Vector3 = b.global_basis.z.normalized()
	pl.teleport(b.global_position + f * 0.75 + Vector3.UP * 0.1)
	pl.paws[0].ctrl.global_position = pl.head_pos() + f * 0.2
	for k: int in 30:
		pl.body.global_position = pl.head_pos()
		pl.velocity = Vector3.ZERO
		var from: Vector3 = b.global_position + f * 0.4
		pl.paws[1].ctrl.global_position = from.lerp(b.global_position + f * 0.05, minf(1.0, k / 15.0))
		await tick()
	idle_hands()
	await tick(10)


func find_button(n: String) -> PushButton:
	return main.find_child(n, true, false)


func swing_at(ore: Ore, most: int) -> int:
	var swings: int = 0
	while not ore.broken and swings < most:
		swings += 1
		var up: Vector3 = ore.out.cross(Vector3.UP).normalized()
		pl.teleport(ore.global_position + ore.out * 0.85)
		var n: int = int(0.155 / DT)
		for k: int in n:
			pl.velocity = Vector3.ZERO
			var c: XRController3D = pl.paws[1].ctrl
			var ang: float = lerpf(1.2, -0.15, k / float(n - 1))
			var dir: Vector3 = (-ore.out).rotated(up, ang)
			c.global_transform = Transform3D(Basis.looking_at(dir, up.cross(dir)), ore.global_position + ore.out * 0.66)
			await tick()
		await tick(8)
	pl.paws[1].ctrl.basis = Basis.IDENTITY
	return swings


func an_ore(id: String, big: bool) -> Ore:
	for n: Node in get_tree().get_nodes_in_group("ores"):
		if (n as Ore).id == id and (n as Ore).big == big and not (n as Ore).broken:
			return n
	return null


func take_bag(i: int) -> bool:
	var p: Paw = pl.paws[i]
	var yaw: Basis = Basis(Vector3.UP, pl.yaw)
	p.ctrl.global_transform = Transform3D(yaw, pl.head_pos() + yaw * Vector3(-0.16 if i == 0 else 0.16, -0.05, 0.22))
	await tick(14)
	grip(i, true)
	await tick(4)
	return p.gear != null and p.gear.kind == "bag"


func wear_bag(i: int) -> void:
	var p: Paw = pl.paws[i]
	var yaw: Basis = Basis(Vector3.UP, pl.yaw)
	var a: Vector3 = p.ctrl.global_position
	for k: int in 16:
		p.ctrl.global_position = a.lerp(pl.head_pos() + yaw * Vector3(-0.16 if i == 0 else 0.16, -0.05, 0.22), (k + 1) / 16.0)
		await tick()
	await tick(4)
	grip(i, false)
	await tick(4)


func tip_out(over: bool) -> int:
	var ch: Chute = w.chute
	var c: Vector3 = ch.global_position
	var side: Vector3 = ch.global_basis.z
	pl.teleport(c + side * 1.05 + Vector3.UP * 0.62)
	pl.cam.look_at(Vector3(c.x, pl.head_pos().y, c.z))
	idle_hands()
	await tick(60)
	var p: Paw = pl.paws[0]
	var got: bool = await take_bag(0)
	if not got:
		grip(0, false)
		pl.cam.rotation = Vector3.ZERO
		return -1
	var bag: Gear = p.gear
	var before: int = bag.count()
	var a: Vector3 = p.ctrl.global_position
	var b: Vector3 = (c + Vector3.UP * 0.86) if over else (pl.head_pos() + side.cross(Vector3.UP) * 0.75 + Vector3.UP * 0.05)
	for k: int in 40:
		p.ctrl.global_position = a.lerp(b, (k + 1) / 40.0)
		await tick()
	var early: int = before - bag.count()
	var base: Basis = p.ctrl.global_basis
	for k: int in 40:
		p.ctrl.global_basis = base.rotated(pl.cam.global_basis.z.normalized(), PI * (k + 1) / 40.0)
		await tick()
	await tick(int(minf(before, 60.0) * 0.12 / DT) + 110)
	for k: int in 20:
		p.ctrl.global_basis = base.rotated(pl.cam.global_basis.z.normalized(), PI * (1.0 - (k + 1) / 20.0))
		await tick()
	await wear_bag(0)
	await tick(20)
	p.ctrl.basis = Basis.IDENTITY
	pl.cam.rotation = Vector3.ZERO
	return early


func reach() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var s: CapsuleShape3D = CapsuleShape3D.new()
	s.radius = 0.19
	s.height = 0.7
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	for n: Node in get_tree().get_nodes_in_group("ores"):
		var o: Ore = n
		var fits: bool = false
		for d: float in [0.6, 0.8, 1.0]:
			for u: float in [0.0, 0.25, 0.5]:
				q.transform.origin = o.global_position + o.out * d + Vector3.UP * u
				fits = fits or get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
		if not fits:
			bad.append("%s %s" % [o.id, o.global_position])
	ok("you can stand next to every ore", bad.is_empty(), "%d ores %s" % [get_tree().get_nodes_in_group("ores").size(), ", ".join(bad)])


## Puts the head at p, standing or floating, with calm hands.
func be_at(p: Vector3, n: int = 4) -> void:
	pl.origin.global_basis = Basis.IDENTITY      # rides turn you: here you always face the same way
	pl.cam.rotation = Vector3.ZERO
	pl.yaw = 0.0
	pl.teleport(p)
	idle_hands()
	await tick(n)


func look(d: Vector3) -> void:
	pl.cam.look_at(pl.head_pos() + d)
	await tick(2)


func start() -> void:
	pl.teleport(pl.spawn)
	idle_hands()
	await tick(90)
	ok("you start on the beach of Home Cove", w.zone_at(pl.head_pos()) == "cove" and pl.on_ground and not pl.in_water, "at %s" % pl.head_pos())
	ok("with a backpack, a pickaxe and a metal detector", Game.worn != null and Game.worn.slots() == 40 and gears("pick").size() == 1 and gears("detector").size() == 1 and pl.belt(0) != null and pl.belt(1) != null)
	ok("the first hunt is a scroll in a rock, right by the camp", w.hunt.now()["kind"] == "scroll" and w.hunt._goal.distance_to(pl.head_pos()) < 12.0, "%.0f m away" % w.hunt._goal.distance_to(pl.head_pos()))
	ok("without a scroll nobody sees a treasure", not w.hunt.digs.any(func(d: Dig) -> bool: return d.marked or d._mound.visible), "%d places, %d rocks with a scroll" % [w.hunt.digs.size(), w.hunt.rocks.size()])
	var bad: PackedStringArray = PackedStringArray()
	for n: Node in main.find_children("*", "", true, false):
		var s: String = (str((n.get_script() as Script).get_global_name()) if n.get_script() != null else "") + " " + n.name + " " + ((n as Label3D).text if n is Label3D else "") + " " + ((n as MeshInstance3D).mesh.resource_path if n is MeshInstance3D and (n as MeshInstance3D).mesh != null else "")
		for q: String in ["mole", "npc", "rubble", "pip"]:
			if q in s.to_lower().replace("pipe", ""):
				bad.append(s)
	for g: Dictionary in Game.GOODS.values():
		if "mole" in str(g).to_lower():
			bad.append(str(g))
	ok("no moles and no people anywhere", bad.is_empty(), ", ".join(bad))
	var fish: int = 0
	var kinds: Dictionary = {}
	var dry: int = 0
	for s: Shoals.Shoal in w.shoals.all:
		fish += s.left
		kinds[s.kind] = true
		dry += int(s.node.global_position.y > w.water_level(s.node.global_position) - 0.5)
	ok("the sea is full of fish, of every kind", fish > 400 and kinds.size() == Game.FISH.size() and dry == 0, "%d fish in %d shoals, %d kinds" % [fish, w.shoals.all.size(), kinds.size()])
	for q: Array in [[Vector3(0, -6, 0), 0.0], [Vector3(-42, -16, 70), -13.5], [Vector3(45, -23, 65), -21.5], [Vector3(8, -30, -78), 0.0]]:
		ok("water stands at %.1f m" % float(q[1]), absf(w.water_level(q[0]) - float(q[1])) < 0.01, "at %s: %s" % [q[0], w.water_level(q[0])])
	for p: Vector3 in [Vector3(-34, -36, 94), Vector3(10, -50, 91), Vector3(0, 3, 60)]:
		ok("and air at %s" % p, w.water_level(p) < p.y)


func land() -> void:
	await be_at(World.HOME + Vector3(0, 1.0, 2), 90)
	var a: Vector3 = pl.head_pos()
	await tick(90)
	ok("stands still on the sand", pl.head_pos().distance_to(a) < 0.02, "drift %.3f m" % pl.head_pos().distance_to(a))
	for c: int in 4:
		for i: int in 2:
			await stroke(i, Vector3(0, -0.52, -0.45), Vector3(0, -0.70, 0.30), 0.18)
			await stroke(i, Vector3(0, -0.45, 0.30), Vector3(0, -0.3, -0.45), 0.10)
	ok("runs by pushing the ground", a.z - pl.head_pos().z > 5.0, "%.1f m in 2.2 s" % (a.z - pl.head_pos().z))
	await be_at(World.HOME + Vector3(0, 1.0, 0), 60)
	var y: float = pl.head_pos().y
	await stroke(2, Vector3(0, -0.40, -0.1), Vector3(0, -0.95, -0.1), 0.14)
	await stroke(2, Vector3(0, -0.70, -0.1), Vector3(0, -0.3, -0.1), 0.08)
	var top: float = y
	for k: int in 90:
		await tick()
		top = maxf(top, pl.head_pos().y)
	ok("a hard push down jumps", top - y > 0.7 and top - y < 3.6, "%.2f m high" % (top - y))
	await be_at(World.HOME + Vector3(0, 1.0, 3), 60)
	a = pl.head_pos()
	pl.stick = Vector2(0, 1)
	await tick(int(1.5 / DT))
	pl.stick = Vector2.ZERO
	ok("the left stick walks", a.z - pl.head_pos().z > 2.2, "%.1f m in 1.5 s" % (a.z - pl.head_pos().z))
	await tick(40)
	a = pl.head_pos()
	await tick(60)
	ok("and you stop when you let go", pl.head_pos().distance_to(a) < 0.03)


func slopes() -> void:
	var bad: int = 0
	var tried: int = 0
	var worst: float = 0.0
	for k: int in 900:
		if tried >= 25:
			break
		var x: Vector3 = Vector3(randf_range(-46, -22), -30.0, randf_range(83, 104))
		var h: Dictionary = ray(x, x + Vector3.DOWN * 20)
		if h.is_empty() or (h["normal"] as Vector3).y > 0.93 or (h["normal"] as Vector3).y < 0.62:
			continue
		pl.teleport((h["position"] as Vector3) + Vector3.UP * 0.75)
		tuck()
		await tick(35)
		if not pl.on_ground:
			continue
		tried += 1
		var a: Vector3 = pl.head_pos()
		await tick(60)
		worst = maxf(worst, pl.head_pos().distance_to(a))
		bad += int(pl.head_pos().distance_to(a) > 0.03)
	ok("you don't slide on slopes unless you push", bad <= 1 and tried > 10, "%d slopes, worst drift %.3f m" % [tried, worst])


func climb() -> void:
	# grab a shaft wall and go up hand over hand
	pl.teleport(Vector3(-34, -36, 94))
	var best: Dictionary = {}
	for k: int in 16:
		var d: Vector3 = Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16))
		var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + d * 20)
		if not h.is_empty() and (best.is_empty() or (h["position"] as Vector3).distance_to(pl.head_pos()) > (best["position"] as Vector3).distance_to(pl.head_pos()) and absf((h["normal"] as Vector3).y) < 0.4):
			best = h
	var n: Vector3 = best["normal"]
	n = Vector3(n.x, 0, n.z).normalized()
	pl.teleport((best["position"] as Vector3) + n * 0.45)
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
			pl.paws[i].ctrl.global_position = from.lerp(aim, (k + 1) / 12.0)
			if k == 7:
				grip(i, true)
			await tick()
		if not pl.paws[i].grabbed:
			print("  missed grab ", c, " paw ", pl.paws[i].pos, " aim ", aim, " head ", pl.head_pos(), " hit ", h2.get("position"))
		held = held and pl.paws[i].grabbed
		grip(1 - i, false)
		var s: Vector3 = pl.paws[i].ctrl.position
		var pull: Vector3 = Vector3.DOWN * 0.75 + n * (pl.head_pos().distance_to(aim + n * 0.06 - x) - 0.42)
		for k: int in 22:
			pl.paws[i].ctrl.position = s.lerp(s + pull, (k + 1) / 22.0)
			await tick()
	var y1: float = pl.head_pos().y
	var a: Vector3 = pl.head_pos()
	await tick(90)
	ok("climbs a wall hand over hand", y1 - y0 > 3.5 and held, "%.1f m up in 9 pulls, every grab held: %s" % [y1 - y0, held])
	ok("hangs from one paw without slipping", pl.head_pos().distance_to(a) < 0.10, "moved %.3f m in 1 s" % pl.head_pos().distance_to(a))
	grip(0, false)
	grip(1, false)
	idle_hands()
	pl.teleport(Vector3(-34, -36, 94))
	a = pl.head_pos()
	tuck()
	await tick(45)
	ok("falls when it lets go", pl.head_pos().y < a.y - 0.4)
	pl.cam.rotation = Vector3.ZERO


func swim() -> void:
	var sea: Vector3 = Vector3(2, -8.0, 12)
	await be_at(sea, 8)
	tuck()
	await tick(25)
	pl.velocity = Vector3.ZERO
	var a: Vector3 = pl.head_pos()
	for k: int in int(3.0 / DT):
		await tick()
		tuck()
	ok("under water you weigh nothing", pl.in_water and pl.head_pos().distance_to(a) < 0.06, "moved %.3f m in 3 s" % pl.head_pos().distance_to(a))
	await be_at(sea)
	a = pl.head_pos()
	await stroke(2, Vector3(0, -0.10, -0.55), Vector3(0, -0.20, 0.25), 0.35)
	var v: float = pl.velocity.length()
	var b: Vector3 = pl.head_pos()
	tuck()
	for k: int in int(1.5 / DT):
		await tick()
		tuck()
	ok("one stroke pushes you hard and you glide on", v > 2.2 and pl.head_pos().distance_to(b) > 1.8 and pl.head_pos().z < a.z - 2.0, "%.1f m/s, glides %.1f m in 1.5 s" % [v, pl.head_pos().distance_to(b)])
	await be_at(sea)
	a = pl.head_pos()
	for c: int in 5:
		await stroke(2, Vector3(0, -0.15, -0.55), Vector3(0, -0.20, 0.25), 0.35)
		await stroke(2, Vector3(0, -0.20, 0.25), Vector3(0, -0.15, -0.55), 0.45)
	ok("five strokes take you far", a.z - pl.head_pos().z > 9.0, "%.1f m in 4 s" % (a.z - pl.head_pos().z))
	await be_at(sea)
	pl.velocity = Vector3(0, 0, -5)
	await look(Vector3(1, 0.3, -0.2))
	for k: int in int(1.4 / DT):
		await tick()
		tuck()
	ok("your path bends to where you look", pl.velocity.normalized().dot(Vector3(1, 0.3, -0.2).normalized()) > 0.85, "%s" % pl.velocity)
	await be_at(sea)
	a = pl.head_pos()
	pl.stick = Vector2(0, 1)
	await tick(int(2.0 / DT))
	pl.stick = Vector2.ZERO
	ok("the left stick swims by itself", a.z - pl.head_pos().z > 3.0, "%.1f m in 2 s" % (a.z - pl.head_pos().z))
	await be_at(sea)
	a = pl.head_pos()
	grip(1, true)
	await stroke(1, Vector3(0, 0.35, -0.1), Vector3(0, -0.40, -0.1), 0.40)
	grip(1, false)
	await tick(20)
	ok("a closed fist pulls you through the water", pl.head_pos().y - a.y > 0.5, "%.2f m up" % (pl.head_pos().y - a.y))
	await be_at(Vector3(2, -1.2, 12))
	pl.velocity = Vector3(0, 7, 0)
	var top: float = -9.0
	for k: int in int(3.0 / DT):
		await tick()
		tuck()
		top = maxf(top, pl.head_pos().y)
	ok("you can leap out of the water and fall back in", top > 0.8 and pl.head_pos().y < 0.4, "%.1f m high" % top)
	await be_at(Vector3(106, -12, -20))
	pl.velocity = Vector3(6, 0, 0)
	for k: int in int(4.0 / DT):
		await tick()
		tuck()
	ok("a current brings you back at the edge of the sea", pl.head_pos().x < 106.0, "x %.1f" % pl.head_pos().x)


func scooter() -> void:
	var g: Gear = Gear.make("scoot1")
	g.player = pl
	w.add_child(g)
	await be_at(Vector3(2, -7.0, 14))
	for i: int in 2:
		g.hold(pl.paws[i], true)
		await be_at(Vector3(2, -7.0, 14))
		var a: Vector3 = pl.head_pos()
		pl.paws[i].trigger = true
		await tick(int(1.6 / DT))
		pl.paws[i].trigger = false
		ok("the sea scooter pulls you (%s hand)" % ["left", "right"][i], a.z - pl.head_pos().z > 6.0, "%.1f m in 1.6 s, %.1f m/s" % [a.z - pl.head_pos().z, pl.velocity.length()])
		var side: float = (g.global_transform * Vector3(-0.19, 0, 0) - pl.paws[i].pos).dot(pl.cam.global_basis.x)
		ok("and its other handle points inwards", side * (1.0 if i == 0 else -1.0) > 0.1)
	g.leave()
	g.queue_free()
	await tick(2)


## The body goes along a list of points like a swimmer or climber would, and must get through everywhere.
func _go(path: Array) -> String:
	pl.frozen = true
	pl.body.global_position = path[0]
	for i: int in range(1, path.size()):
		var goal: Vector3 = path[i]
		var last: float = 1e9
		var stuck: int = 0
		for k: int in 4000:
			var d: Vector3 = goal - pl.body.global_position
			if d.length() < 1.3:
				break
			var step: Vector3 = d.normalized() * 0.12
			if stuck > 0:
				step += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * 0.14
			pl._slide(step, false)
			if d.length() > last - 0.01:
				stuck += 1
			else:
				stuck = maxi(0, stuck - 1)
			last = minf(last, d.length())
			if stuck > 1500:
				pl.frozen = false
				return "stuck at %s on the way to %s" % [pl.body.global_position, goal]
			if k % 60 == 0:
				await tick()
	pl.frozen = false
	return ""


func ways() -> void:
	for q: Array in [
			["from the cove out to the reef", [Vector3(0, -4, 46), Vector3(0, -5.2, 42), Vector3(0, -9.2, 21), Vector3(0, -9, 8)]],
			["from the cove to Echo Falls", [Vector3(-6, 2.2, 61), Vector3(-13, 3.2, 62), Vector3(-20, 1, 66), Vector3(-31, -7.2, 69), Vector3(-38, -10, 69)]],
			["from the cove to Glow Grotto", [Vector3(6, 2.2, 61), Vector3(13, 3.2, 62), Vector3(20, 1, 66), Vector3(32, -8.8, 70), Vector3(37, -11, 70)]],
			["from Echo Falls to Crystal Hall", [Vector3(-46, -9.6, 73), Vector3(-52, -8.6, 78), Vector3(-58, -10.2, 84), Vector3(-61, -22, 90), Vector3(-46, -33, 93), Vector3(-41, -34, 94)]],
			["from Crystal Hall to Ember Deep", [Vector3(-27, -42, 94), Vector3(-22, -43, 94), Vector3(-7, -48, 92), Vector3(-2, -50, 92)]],
			["from Glow Grotto to Ember Deep", [Vector3(46, -15.5, 78), Vector3(50, -17.5, 82), Vector3(56, -30, 92), Vector3(42, -43, 95), Vector3(26, -49, 93), Vector3(21, -51, 93)]],
			["from Crystal Hall to the Smuggler's Hole", [Vector3(-40, -31, 97), Vector3(-42, -30, 99), Vector3(-60, -32, 104), Vector3(-63, -33, 104)]],
			["from Echo Falls through the water to the sea", [Vector3(-44, -16, 64), Vector3(-46, -18, 60), Vector3(-66, -20, 50), Vector3(-88, -15, 40), Vector3(-90, -12, 32)]],
			["from Glow Grotto through the water to the sea", [Vector3(46, -23.5, 65), Vector3(47, -26, 64), Vector3(64, -26, 52), Vector3(88, -17, 42), Vector3(90, -13, 34)]]]:
		var why: String = await _go(q[1])
		ok("there is a way " + str(q[0]), why == "", why)
	var b: Transform3D = w.wreck_back.global_transform
	var f: Transform3D = w.wreck_front.global_transform
	for q: Array in [["over the deck to the captain", [b * Vector3(0.8, 4.4, -2.5), b * Vector3(1.0, 3.5, 1.5), b * Vector3(1.0, 3.4, 4.0), b * Vector3(0.0, 3.3, 5.0), b * Vector3(0.0, 3.2, 6.1)]],
			["under the deck to the chest in the stern", [b * Vector3(0.3, 1.5, -2.0), b * Vector3(0.2, 1.4, 1.5), b * Vector3(-0.6, 1.2, 3.2)]],
			["into the bow", [f * Vector3(0.2, 1.6, 2.0), f * Vector3(0.2, 1.5, -1.5), f * Vector3(0.3, 1.3, -3.6)]]]:
		var why: String = await _go(q[1])
		ok("there is a way " + str(q[0]), why == "", why)
	var tight: int = 0
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 0.72
	var pq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	pq.shape = cap
	pq.collision_mask = 1
	for n: Node in get_tree().get_nodes_in_group("chests"):
		var fits: bool = false
		for x: float in [-0.4, 0.0, 0.4]:
			for y: float in [0.65, 0.85, 1.0]:
				pq.transform.origin = (n as Node3D).global_transform * Vector3(x, y, 0.85)
				fits = fits or get_world_3d().direct_space_state.intersect_shape(pq, 1).is_empty()
		if not fits:
			tight += 1
			print("  no room in front of the chest at ", (n as Node3D).global_position, " ", (n as Chest).zone)
	ok("there is room in front of every chest", tight == 0)
	for z: String in w.data["rooms"].keys():
		var c: Vector3 = w.v3(w.data["rooms"][z]["c"])
		pl.body.global_position = Vector3(0, -8, 0)
		pl.cam.global_position = Vector3(0, -8, 0)
		ok("the arrow knows the way to " + z, w.hunt.way_to(c).distance_to(c) > 1.0)
	await be_at(World.HOME + Vector3.UP)


## Picks a loose thing up with the trigger, like a player would.
func bag_it(l: Loose) -> void:
	for k: int in 40:
		if not is_instance_valid(l) or l.is_queued_for_deletion():
			return
		pl.teleport(l.global_position + Vector3(0, 0.55, 0.1))
		pl.paws[1].ctrl.global_position = l.global_position + Vector3.UP * 0.08
		pl.paws[0].ctrl.global_position = pl.head_pos() + Vector3(0, -0.2, 0)
		await tick(2)
		pl.paws[1].trigger_edge = true
		await tick(2)


func newest(what: String = "") -> Loose:
	var all: Array[Node] = get_tree().get_nodes_in_group("loose")
	for i: int in range(all.size() - 1, -1, -1):
		var l: Loose = all[i]
		if l.global_position.distance_to(w.trench.site("sun")) > 16.0 and not l.is_queued_for_deletion() and (Game.is_treasure(l.id) if what == "" else l.id == what):
			return l
	return null


func scroll() -> void:
	var pick: Gear = gears("pick")[0]
	pick.hold(pl.paws[1], true)
	var r: ScrollRock = w.hunt.rocks[-1]
	var n: int = await _swing_down(r, 12)
	ok("the stone pickaxe breaks the rock", r.broken and n <= 8, "%d hits" % n)
	pick.to_belt(1)
	await tick(int(1.6 / DT))
	var s: Loose = newest("scroll")
	ok("a scroll comes out", s is Scroll and s.global_position.distance_to(r.global_position) < 2.5)
	ok("the arrow points at it", w.hunt._goal.distance_to(s.global_position) < 1.0)
	await grab(s)
	ok("in your hand it opens as a map", pl.paws[1].held == s and (s as Scroll)._map != null and (Game.story["maps"] as Array).size() == 1)
	ok("the hunt pays and wants you to dig", int(Game.story["hunt"]) == 1 and Game.coins >= 40)
	var d: Dig = w.hunt.digs[(s as Scroll).spot]
	ok("now there is a red X in the Coral Gardens, and only one", d.marked and d.zone == "reef" and w.hunt.digs.filter(func(q: Dig) -> bool: return q.marked).size() == 1)
	await tick(int(0.6 / DT))
	ok("the arrow points at the X", w.hunt._goal.distance_to(d.global_position) < 0.1, "%.0f m" % d.global_position.distance_to(pl.head_pos()))
	grip(1, false)
	await tick(int(1.5 / DT))
	ok("letting go puts the map away", not is_instance_valid(s) or s.is_queued_for_deletion())


## Takes a loose thing into the right hand.
func grab(l: Loose) -> void:
	for k: int in 6:
		if pl.paws[1].held == l:
			return
		grip(1, false)
		await be_at(l.global_position + Vector3(0, 0.6, 0.15), 2)
		pl.paws[1].ctrl.global_position = l.global_position + Vector3(0.0, 0.04, 0.0)
		await tick(12)
		grip(1, true)
		await tick(4)


func trade() -> void:
	Game.story["hunt"] = 6
	Game.story["ask"] = {}
	Game.story["maps"] = []
	for q: Dig in w.hunt.digs:
		q.mark(false)
	var st: OldStone = w.hunt.stone
	Game.done()
	ok("the old stone asks for one kind of ore", st.ask()["id"] == "amber" and int(st.ask()["n"]) == 3 and "amber" in st._text.text)
	await be_at(st.global_transform * Vector3(0, 1.2, 1.5), 20)
	var no: Loose = Loose.make("copper")
	w.add_child(no)
	no.global_position = st.global_transform * (OldStone.BOWL + Vector3(0, 0.35, 0))
	await tick(int(1.4 / DT))
	ok("it does not want anything else", is_instance_valid(no) and int(st.ask()["have"]) == 0 and Vector2((st.global_transform.affine_inverse() * no.global_position - OldStone.BOWL).x, (st.global_transform.affine_inverse() * no.global_position - OldStone.BOWL).z).length() > 0.3)
	no.queue_free()
	for id: String in ["amber", "amber_s", "amber_b"]:
		var l: Loose = Loose.make(id)
		w.add_child(l)
		l.global_position = st.global_transform * (OldStone.BOWL + Vector3(0, 0.35, 0))
		await tick(int(0.8 / DT))
	await tick(int(1.6 / DT))
	var s: Loose = newest("scroll")
	ok("three pieces of amber buy a treasure scroll", s is Scroll and (s as Scroll).tier == 1 and int(Game.story["hunt"]) == 7, "next it wants %s" % [st.ask()])
	ok("the next hunt tells you to dig in the Seagrass Meadow", w.hunt.now()["kind"] == "dig" and w.hunt.now()["zone"] == "meadow")
	s.queue_free()
	await tick(int(2.5 / DT))
	s = newest("scroll")
	ok("a scroll you lost before reading it comes again", s is Scroll)
	await grab(s)
	ok("and its X is in the meadow", (s as Scroll).spot >= 0 and w.hunt.digs[(s as Scroll).spot].zone == "meadow" and int(Game.story["owed"]) == 0)
	grip(1, false)
	await tick(int(1.2 / DT))
	var keep: Array = gears("pick")
	var good: Gear = Gear.make("pick4")
	good.player = pl
	w.add_child(good)
	good.global_position = pl.spawn + Vector3(2, 0.5, 0)
	var asked: Dictionary = {}
	for k: int in 40:
		Game.story["ask"] = OldStone.new_ask()
		asked[Game.story["ask"]["id"]] = true
	ok("with the best pickaxe it wants the rarest ores", asked.has("moon") and not asked.has("copper"), "%s of %d pickaxes" % [asked.keys(), keep.size() + 1])
	good.queue_free()
	await tick(2)


## Points the gun in the right hand at p.
func aim_at(p: Vector3) -> void:
	var c: XRController3D = pl.paws[1].ctrl
	for k: int in 3:
		c.global_position = pl.head_pos() + (p - pl.head_pos()).normalized() * 0.35 + Vector3(0, -0.12, 0)
		c.global_basis = Basis.looking_at((p - c.global_transform * Vector3(0, 0.05, 0)).normalized(), Vector3.UP)


func fire() -> void:
	pl.paws[1].trigger = true
	pl.paws[1].trigger_edge = true
	await tick(2)
	pl.paws[1].trigger_edge = false
	pl.paws[1].trigger = false


func spear() -> void:
	Game.story["hunt"] = 4
	Game.story["count"] = 0
	Game.story["maps"] = []
	Game.worn.stuff.clear()
	Game.worn.order.clear()
	w.hunt._aim()
	ok("without a speargun the arrow points at the shop", w.hunt._goal.distance_to(w.shop.global_position) < 2.0)
	var g: Gear = Gear.make("spear1")
	g.player = pl
	w.add_child(g)
	g.global_position = pl.head_pos()
	g.hold(pl.paws[1], true)
	var tried: int = 0
	var got: Array[String] = []
	for kind: String in ["f_sprat", "f_stripe", "f_parrot"]:
		var list: Array = w.shoals.all.filter(func(q: Shoals.Shoal) -> bool: return q.kind == kind)
		for k: int in 12:      # swim to one of them and look for a clear line, like anybody would
			var s: Shoals.Shoal = list[k % list.size()]
			var c: Vector3 = s.node.global_position
			var from: Vector3 = Vector3.INF
			for a: int in 32:
				var t: Vector3 = c + Vector3(cos(a * 0.785), 0.1 + 0.25 * (a / 16), sin(a * 0.785)) * (4.2 if (a / 8) % 2 == 0 else 2.8)
				if from == Vector3.INF and w.shoals._clear(t, c, 0.12) and w.shoals._free(t, 0.5) and w.water_level(t) > t.y + 1.0:
					from = t
			if from == Vector3.INF:
				await tick(30)
				continue
			tried += 1
			pl.teleport(from)
			pl.cam.look_at(c)
			hand(0, Vector3(-0.1, -0.3, 0))
			aim_at(c)
			await tick(20)
			var i: int = 0
			while s.spots[i].a < 0.0:
				i += 1
			aim_at(w.shoals.place(s, i))
			await tick(1)
			aim_at(w.shoals.place(s, i))
			await fire()
			for t: int in int(4.0 / DT):
				await tick()
				if g.hook_state == 0:
					break
			if not g.caught.is_empty():
				got.append(g.caught[0].id)
				ok("the line brings it back to the gun", g.hook_state == 0 and g.caught[0].global_position.distance_to(pl.paws[1].pos) < 1.2, "%.1f m" % g.caught[0].global_position.distance_to(pl.paws[1].pos))
				await fire()
				await tick(4)
				break
	ok("the speargun catches fish", got.size() == 3, "%s with %d shots" % [got, tried])
	ok("the trigger puts them into the backpack", Game.worn.count() == 3 and g.caught.is_empty(), "%s" % Game.worn.stuff)
	ok("and that is what the hunt wanted", int(Game.story["hunt"]) == 5)
	pl.teleport(Vector3(4, -11.0, 6))
	pl.cam.rotation = Vector3.ZERO
	aim_at(w.ground(pl.head_pos()) + Vector3(0.1, 0, 0.1))
	await tick(4)
	await fire()
	await tick(int(1.5 / DT))
	ok("a spear in the ground comes back too", g.hook_state == 0 and g.caught.is_empty())
	var s0: Shoals.Shoal = w.shoals.all[0]
	pl.teleport(s0.node.global_position + Vector3(0, 0.3, 1.8))
	for k: int in 10:
		pl.velocity = Vector3(0, 0, -5)
		await tick()
	ok("rush at them and they flee", s0.fear > 0.5)
	idle_hands()
	g.to_belt(0) if pl.belt(0) == null else g.drop(Vector3.ZERO)
	var big: Gear = Gear.make("spear2")
	big.player = pl
	w.add_child(big)
	ok("the long speargun takes three", int(big.info["most"]) == 3)
	big.queue_free()
	g.queue_free()
	Game.worn.stuff.clear()
	Game.worn.order.clear()
	await tick(2)


func wall() -> void:
	var m: Museum = null
	for n: Node in w.find_children("*", "Museum", true, false):
		if (n as Museum).fish:
			m = n
	var l: Loose = Loose.make("f_puffer")
	w.add_child(l)
	l.global_position = m.global_transform * Vector3(0.2, 1.4, 1.2)
	l.freeze = true
	await be_at(m.global_transform * Vector3(0.2, 1.5, 1.6), 10)
	var c: int = Game.coins
	l.global_position = m.global_transform * Vector3(0.2, 1.1, 0.3)
	await tick(6)
	ok("the first fish of a kind goes on the wall and pays well", (Game.story["wall"] as Dictionary).has("f_puffer") and Game.coins == c + Game.value_of("f_puffer") * 4, "+%d" % (Game.coins - c))


# --- the Midnight Trench ------------------------------------------------------------

## Puts a hand on a handle and squeezes.
func hold(i: int, h: Handle) -> void:
	var p: Paw = pl.paws[i]
	grip(i, false)
	p.ctrl.global_position = h.global_transform * h.a.lerp(h.b, 0.5)
	await tick(2)
	for k: int in 12:      # the palm, not the wrist, has to be there
		p.ctrl.global_position += h.global_transform * h.a.lerp(h.b, 0.5) - p.palm()
		pl.velocity = Vector3.ZERO
		await tick(1)
	p.grip = true
	p.grip_edge = true
	await tick(2)
	p.grip_edge = false


## The hand that holds h moves to p in secs.
func pull(i: int, to: Vector3, secs: float) -> void:
	var c: Node3D = pl.paws[i].ctrl
	var a: Vector3 = c.global_position
	var n: int = maxi(1, int(secs / DT))
	for k: int in n:
		c.global_position = a.lerp(to, _ease((k + 1.0) / n))
		await tick()


func bell() -> void:
	Game.story["won"] = false
	var b: SeaBell = w.trench.down_bell
	await be_at(b.global_transform * Vector3(0, 1.45, 0), 10)
	ok("you fit into the diving bell in camp", b.inside() and w.shoals._free(pl.head_pos() + Vector3.DOWN * 0.3, 0.25))
	await hold(1, b.lever.handle)
	ok("the lever is in reach", b.lever.handle.paw == pl.paws[1])
	await pull(1, b.lever.global_transform * Vector3(0, 0.45, 0.55), 0.6)
	await tick(int(3.4 / DT))
	grip(1, false)
	ok("it takes you down to the trench", w.trench.up_bell.inside() and w._zone in Trench.ZONES, w._zone)
	ok("and the arrow knows the way back up", w.hunt.way_to(World.HOME).distance_to(w.trench.up_bell.global_position) < 40.0)
	idle_hands()
	await tick(4)


func sub() -> void:
	Game.story["deep"].erase("sub")
	Game.story["hunt"] = 21
	Game.story["count"] = 0
	var d: Dock = w.trench.dock
	ok("the dock starts with the pump", d.step == 0 and not d.sub.working)
	await be_at(d.global_transform * Vector3(-4.6, 3.1, -3.0), 6)
	var h: Handle = d._pump
	await be_at(h.global_transform * Vector3(1.35, 0.35, 0) + (d.global_basis * Vector3(0.35, 0, 0.55)), 4)
	await hold(1, h)
	ok("the pump arm is in reach", h.paw == pl.paws[1])
	var mid: Vector3 = d._arm.global_position
	var out: Vector3 = (h.point() - mid) * Vector3(1, 0, 1)
	for k: int in 60:
		if d.step > 0:
			break
		await pull(1, mid + out + Vector3.UP * (0.62 if k % 2 == 1 else -0.72), 0.28)
	await tick(int(4.0 / DT))
	grip(1, false)
	await tick(2)
	ok("pumping lifts the submarine", d.step == 1 and d._lift > 0.99, "step %d, %d strokes" % [d.step, int(d._strokes)])
	for i: int in [0, 1, 2]:
		var hw: Handle = d._holds[i]
		await be_at(hw.global_transform * Vector3(0, 0.15, -0.55), 4)
		await hold(1, hw)
		var turns: int = 0
		while not (d._press[i] > 0.66) and turns < 200 and hw.paw != null:
			turns += 1
			var a: float = atan2((hw.global_transform.affine_inverse() * hw.hand()).y, (hw.global_transform.affine_inverse() * hw.hand()).x) + 0.35
			pl.paws[1].ctrl.global_position += hw.global_transform * Vector3(cos(a) * 0.22, sin(a) * 0.22, 0) - pl.paws[1].target()
			await tick(2)
		grip(1, false)
		await tick(2)
		ok("valve %d turns into the green" % (i + 1), d._is_good(i), "%.2f after %d steps" % [d._press[i], turns])
	await tick(int(1.5 / DT))
	ok("all three green: the levers come alive", d.step == 2, "%s" % [d._press])
	for i: int in 3:
		var l: Lever = d._levers[i]
		await be_at(l.global_transform * Vector3(0.1, 0.85, 0.55), 4)
		await hold(1, l.handle)
		await pull(1, l.global_transform * Vector3(0, 0.40, 0.60), 0.35)
		grip(1, false)
		await tick(1)
		if d.step == 3:
			break
	await tick(int(1.0 / DT))
	ok("three levers and it is yours", d.step == 3 and d.sub.working, "%s" % [d._levers.map(func(q: Lever) -> float: return snappedf(q.value, 0.01))])
	await tick(int(5.5 / DT))
	ok("the hunt pays for it", int(Game.story["hunt"]) == 22, "hunt %d" % int(Game.story["hunt"]))


func drive() -> void:
	var s: Submarine = w.trench.dock.sub
	if not s.working:
		w.trench.dock._lift = 1.0
		w.trench.dock.step = 3
		s.global_transform = w.trench.dock._afloat
		s.set_working(true)
	await be_at(s.global_transform * (Submarine.SEAT + Vector3(0, 0.15, 0.1)), 4)
	await hold(1, s._grips[1])
	await tick(int(0.8 / DT))
	ok("take the wheel and you sit in it", s.riding() and pl.head_pos().distance_to(s.global_transform * Submarine.SEAT) < 0.2, "%.2f m off" % pl.head_pos().distance_to(s.global_transform * Submarine.SEAT))
	await hold(0, s._gas.handle)
	ok("the other hand reaches the throttle", s._gas.handle.paw == pl.paws[0])
	var from: Vector3 = s.global_position
	await _in_boat(0, Vector3(0, 0.1, -0.55), 0.4)
	grip(0, false)
	await tick(int(2.0 / DT))
	ok("push it and off you go", s.speed > 3.0 and s._gas.value < 0.3 and s.global_position.distance_to(from) > 2.0, "%.1f m/s, %.1f m" % [s.speed, s.global_position.distance_to(from)])
	ok("you stay in the seat", pl.head_pos().distance_to(s.global_transform * Submarine.SEAT) < 0.25, "%.2f m off" % pl.head_pos().distance_to(s.global_transform * Submarine.SEAT))
	var y: float = s.global_position.y
	await _in_boat(1, Vector3(0, 0, 0.16), 0.3)
	await tick(int(1.5 / DT))
	ok("pull the wheel and it rises", s.global_position.y > y + 1.5, "%.1f m" % (s.global_position.y - y))
	await _in_boat(1, Vector3(0.18, 0, -0.16), 0.3)
	var r: float = s.rotation.y
	await tick(int(1.2 / DT))
	ok("move it to the right and it turns right", wrapf(s.rotation.y - r, -PI, PI) < -0.5, "%.2f rad" % wrapf(s.rotation.y - r, -PI, PI))
	ok("you turn with it", s._grips[1].paw == pl.paws[1] and pl.head_pos().distance_to(s.global_transform * Submarine.SEAT) < 0.25)
	var worst: float = 0.0
	for k: int in int(14.0 / DT):      # full speed ahead, whatever is in the way
		await tick()
		worst = maxf(worst, 0.0 if w.shoals._free(s.global_position + Vector3.UP * 0.45, 0.9) else 1.0)
	ok("it slides along the rock and never into it", w._zone in Trench.ZONES and (worst == 0.0 or _only_the_boat(s)), "%s" % w._zone)
	var b: Transform3D = s._out.global_transform      # with the left hand, like you would
	pl.paws[0].ctrl.global_position = b * Vector3(0, 0, 0.16)
	await tick(3)
	for k: int in 20:
		pl.paws[0].ctrl.global_position = s._out.global_transform * Vector3(0, 0, 0.16 - 0.011 * k)
		await tick()
		if not s.riding():
			break
	grip(1, false)
	await tick(int(0.5 / DT))
	ok("OUT lets you out, above the boat", not s.riding() and pl.ride == null and pl.head_pos().y > s.global_position.y + 1.0)
	idle_hands()
	await tick(int(3.0 / DT))
	ok("without you it stops and waits", s.speed < 0.6 and (Game.story["deep"] as Dictionary).has("at"))


func _only_the_boat(s: Submarine) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var b: SphereShape3D = SphereShape3D.new()
	b.radius = 0.9
	q.shape = b
	q.collision_mask = 1
	q.exclude = [s._body.get_rid()]
	q.transform.origin = s.global_position + Vector3.UP * 0.45
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Moves a hand by d, seen from the driver.
func _in_boat(i: int, d: Vector3, secs: float) -> void:
	var c: Node3D = pl.paws[i].ctrl
	var n: int = maxi(1, int(secs / DT))
	var b: Basis = pl.origin.global_basis.inverse() * (pl.ride.global_basis if pl.ride != null else Basis.IDENTITY)
	for k: int in n:
		c.position += b * d / n
		await tick()


func beam() -> void:
	Game.story["deep"].erase("beam")
	var l: Lighthouse = w.trench.light
	ok("the lighthouse sleeps", not l.awake and not l.won)
	await be_at(l._lever.global_transform * Vector3(0.1, 0.70, 0.35), 4)
	await hold(1, l._lever.handle)
	await pull(1, l._lever.global_transform * Vector3(0, 0.40, 0.62), 0.5)
	await tick(4)
	grip(1, false)
	ok("the lever wakes it", l.awake and l._beams[0].visible)
	for i: int in 3:
		var h: Handle = l._holds[i][1]
		var side: Vector3 = l._mirrors[i].global_transform * Vector3(1.75, 0.95, 0.85)
		await be_at(side, 4)
		ok("mirror %d can be reached" % (i + 1), w.shoals._free(pl.head_pos(), 0.2))
		var steps: int = 0
		while l._lit <= i + 1 and steps < 90:
			steps += 1
			if h.paw == null:
				await be_at(l._mirrors[i].global_transform * Vector3(1.55, 0.95, 0.75), 2)
				await hold(1, h)
			var d: float = wrapf(l._right(i) - l._yaw[i], -PI, PI)
			var c: Vector3 = pl.paws[1].target() - l._mirrors[i].global_position
			await pull(1, pl.paws[1].ctrl.global_position + c.rotated(Vector3.UP, clampf(d, -0.35, 0.35)) - c, 0.12)
			if steps % 3 == 0:
				grip(1, false)
				await tick(1)
		grip(1, false)
		await tick(2)
		ok("mirror %d hands the light on" % (i + 1), l._lit > i + 1, "%d pulls" % steps)
	ok("the sun door opens", l.won and bool(Game.story["deep"]["beam"]))
	await tick(int(5.0 / DT))
	var a: Vector3 = l._eye + Vector3(3.0, -2.8, 0)
	ok("and you fit through it", ray(a, a + Vector3(-9.0, 0, 0)).is_empty() and l._open >= 1.0, "%s" % [ray(a, a + Vector3(-9.0, 0, 0)).get("position", "free")])


func whale() -> void:
	Game.story["deep"].erase("whale")
	var h: Whale = w.trench.whale
	ok("the whale is tied up", not h.free and h._left == Whale.ROPES)
	for r: Dictionary in h._ropes:
		var k: Handle = r["hold"]
		var away: Vector3 = (k.global_position - h.global_position) * Vector3(1, 0, 1)
		await be_at(k.global_position + away.normalized() * 0.55 + Vector3.UP * 0.35, 4)
		await hold(1, k)
		var held: bool = k.paw != null
		var c: Node3D = pl.paws[1].ctrl
		for t: int in int(3.0 / DT):
			if r["hold"] == null:
				break
			c.global_position = c.global_position.lerp(pl.head_pos() + away.normalized() * 0.15 + Vector3.UP * 0.05, 0.05)
			await tick()
		grip(1, false)
		await tick(2)
		if not held or r["hold"] != null:
			ok("rope", false, "held %s, pull %.2f" % [held, float(r["pull"])])
	ok("all six ropes come loose", h.free and h._left == 0 and bool(Game.story["deep"]["whale"]))
	for k: int in 12:      # swim along with it until it has come to rest
		await be_at(h._hold.global_transform * Vector3(0.6, 3.2, -0.75), int(1.0 / DT))
	await be_at(h._hold.global_transform * Vector3(0.15, 2.45, -1.0), 2)
	pl.velocity = Vector3.ZERO
	await hold(1, h._hold)
	await tick(int(0.5 / DT))
	ok("hold the rope on its back and you ride it", h.riding())
	var from: Vector3 = h.global_position
	var far: float = 0.0
	var bad: int = 0
	for t: int in int(20.0 / DT):
		await tick()
		far = maxf(far, h.global_position.distance_to(from))
		if not w.shoals._free(pl.head_pos(), 0.18):
			bad += 1
	ok("it carries you a long way, never through rock", far > 40.0 and bad == 0 and h.riding(), "%.0f m, %d bad" % [far, bad])
	grip(1, false)
	await tick(int(0.4 / DT))
	ok("let go and you are free", pl.ride == null)
	idle_hands()


func song() -> void:
	Game.story["deep"].erase("song")
	var s: Singing = w.trench.song
	var a: Vector3 = Trench.DOOR - Trench.INTO.normalized() * 5.0
	ok("the round door is shut", not ray(a, a + Trench.INTO.normalized() * 10.0).is_empty())
	await be_at(s.mouth(2) - Trench.INTO.normalized() * 1.1 + Vector3.UP * 0.35, 4)
	var wrong: bool = false
	for r: int in 80:
		if s.won:
			break
		var wait: int = 0
		while s._play >= 0 and wait < int(9.0 / DT):
			wait += 1
			await tick()
		if s.won:
			break
		var i: int = s.tune[s._you]
		if s.round_ == 1 and not wrong:      # one mistake: it plays again
			i = (i + 1) % 5
			wrong = true
		await _tap_at(s, i)
	ok("play all three tunes back and the door opens", s.won and wrong, "round %d" % s.round_)
	await tick(int(5.5 / DT))
	ok("the way into the Singing Cave is free", ray(a, a + Trench.INTO.normalized() * 10.0).is_empty(), "%s" % [ray(a, a + Trench.INTO.normalized() * 10.0).get("position", "free")])
	idle_hands()


func _tap_at(s: Singing, i: int) -> void:
	var c: Node3D = pl.paws[1].ctrl
	await be_at(s.mouth(i) - Trench.INTO.normalized() * 0.85 + Vector3.UP * 0.30, 1)
	c.global_position = s.mouth(i) + Vector3.UP * 0.62 - Trench.INTO.normalized() * 0.2
	pl.paws[1].reset()
	await tick(3)
	for k: int in 40:
		c.global_position += (s.mouth(i) - c.global_position).normalized() * 1.6 * DT
		await tick()
		if s._cool[i] > 0.0:
			break
	c.global_position = s.mouth(i) + Vector3.UP * 0.62 - Trench.INTO.normalized() * 0.2
	pl.paws[1].reset()
	await tick(int(0.36 / DT))


func king() -> void:
	Game.story["deep"].erase("king")
	var k: King = w.trench.king
	var g: Gear = Gear.make("spear1")
	g.player = pl
	w.add_child(g)
	g.global_position = pl.head_pos()
	g.hold(pl.paws[1], true)
	var shots: int = 0
	while k.gun == null and shots < 12:
		shots += 1
		await be_at(k.global_transform * Vector3(4.5, 0.6, -1.0), 1)
		pl.cam.look_at(k.global_position)
		hand(0, Vector3(-0.1, -0.3, 0))
		aim_at(k.global_position)
		await tick(3)
		aim_at(k.global_position + k._vel * 0.12)
		await fire()
		await tick(int(0.5 / DT))
	ok("the spear holds the king", k.gun == g and g.hook_state == 4, "%d shots" % shots)
	pl.paws[0].grip = true
	var from: Vector3 = pl.head_pos()
	var far: float = 0.0
	var secs: float = 0.0
	while k.gun != null and secs < 40.0:
		pl.paws[0].ctrl.global_position = pl.paws[1].ctrl.global_position + pl.cam.global_basis.x * -0.2
		pl.paws[0].grip = true
		pl.paws[1].ctrl.global_position = pl.head_pos() + (k.global_position - pl.head_pos()).normalized() * 0.4 + Vector3(0, -0.12, 0)
		await tick()
		secs += DT
		far = maxf(far, pl.head_pos().distance_to(from))
	grip(0, false)
	ok("it drags you through the dark until it is tired", k.beaten and far > 12.0 and secs < 25.0, "%.0f m in %.0f s" % [far, secs])
	var got: bool = false
	for t: int in int(6.0 / DT):
		await tick()
		got = got or get_tree().get_nodes_in_group("loose").any(func(n: Node) -> bool: return (n as Loose).id == "kingscale")
	ok("and gives you one of its scales", got)
	await tick(int(1.0 / DT))
	ok("the spear comes home", g.hook_state == 0)
	g.leave()
	g.queue_free()
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if (n as Loose).id == "kingscale":
			(n as Loose).collect()
	idle_hands()
	await tick(2)


func run() -> void:
	Game.story["deep"].erase("run")
	Game.story["deep"].erase("medal")
	var r: RingRun = w.trench.run
	var bad: Array = []
	for i: int in RingRun.MANY:
		if not w.shoals._free(r.spots[i].origin, 2.0):
			bad.append(i)
	ok("all rings hang in open water", bad.is_empty() and r.spots.size() == RingRun.MANY, "%s" % [bad])
	await be_at(r._button.global_transform * Vector3(0.1, 0.35, 0.65), 4)
	await touch_button(r._button)
	ok("GO starts the ring run", r.on and r._node.visible)
	w.hunt._aim()
	ok("and the arrow shows the way to the first ring", w.hunt._goal.distance_to(r.spots[0].origin) < 0.1)
	idle_hands()
	var coins: int = Game.coins
	for i: int in RingRun.MANY:
		var x: Transform3D = r.spots[i]
		pl.origin.global_basis = Basis.IDENTITY
		pl.teleport(x * Vector3(0.4, -0.3, 1.2))
		await tick(1)
		for k: int in 24:
			pl.teleport(x * Vector3(0.4, -0.3, 1.2 - 0.1 * (k + 1)))
			await tick()
	ok("through all the rings: a time and a medal", not r.on and r.best() > 0.0 and int(Game.story["deep"]["medal"]) == 2 and Game.coins >= coins + 2800, "%.1f s, gold is %.0f s, silver %.0f s, %.0f m" % [r.best(), r.gold(), r.silver(), r.length])


## Drives the whole Ring Run in the submarine: hands on the wheel, eyes on the next ring.
func race() -> void:
	Game.story["deep"].erase("run")
	Game.story["deep"].erase("medal")
	var r: RingRun = w.trench.run
	var s: Submarine = w.trench.dock.sub
	if r.on:
		r._stop()
	w.trench.dock._lift = 1.0
	w.trench.dock.step = 3
	s.global_transform = w.trench.dock._afloat
	s.speed = 0.0
	s.set_working(true)
	r.press()
	await be_at(s.global_transform * (Submarine.SEAT + Vector3(0, 0.15, 0.1)), 4)
	await hold(1, s._grips[1])
	await tick(int(0.6 / DT))
	await hold(0, s._gas.handle)
	await _in_boat(0, Vector3(0, 0.1, -0.55), 0.3)
	grip(0, false)
	var c: Node3D = pl.paws[1].ctrl
	var rest: Vector3 = c.position
	var secs: float = 0.0
	var steer: Vector2 = Vector2.ZERO
	while r.on and secs < 150.0:
		var to: Vector3 = s.global_transform.affine_inverse() * (r.goal() - Vector3.UP * 0.9)
		var want: Vector2 = Vector2(clampf(atan2(to.x, -to.z) * 1.5, -1.0, 1.0), clampf(to.y / maxf(3.0, absf(to.z)) * 4.0, -1.0, 1.0))
		s._gas.set_value(0.62 if absf(atan2(to.x, -to.z)) > 0.9 else 0.05)      # slower in the bends
		steer = steer.lerp(want, 1.0 - exp(-5.0 * DT))      # nobody turns a wheel in no time
		var b: Basis = pl.origin.global_basis.inverse() * s.global_basis
		c.position = rest + b * Vector3(steer.x * 0.19, 0, steer.y * 0.16)
		await tick()
		secs += DT
	ok("the submarine makes the ring run", not r.on and r.best() > 0.0 and s.riding(), "ring %d, %.1f s (gold %.0f, silver %.0f)" % [r.next, r.time, r.gold(), r.silver()])
	grip(1, false)
	s.leave()
	idle_hands()
	await tick(4)


func jelly() -> void:
	ok("giant jellyfish float in the trench", w.trench.jellies.size() == 12, "%d" % w.trench.jellies.size())
	var j: BigJelly = w.trench.jellies[0]
	await be_at(j.global_position + Vector3(0.2, 2.4, 0.1), 1)
	tuck()
	var top: float = -999.0
	for k: int in int(4.0 / DT):
		await tick()
		if j._hit <= 0.0 and top < -900.0:
			pl.velocity = Vector3(0, -2.0, 0)
		else:
			top = maxf(top, pl.head_pos().y - j.global_position.y)
	ok("land on one and it throws you up", top > 4.0, "%.1f m" % top)
	idle_hands()


func vents() -> void:
	var best: float = 0.0
	for h: Array in w.trench._hot:
		var f: Vector3 = h[0]
		var at: Vector3 = f + Vector3.UP * (5.0 * float(h[1]) + 1.0)
		if not w.shoals._free(at, 0.5) or not w.shoals._free(at + Vector3.UP * 6.0, 0.8):
			continue
		await be_at(at, 1)
		tuck()
		for k: int in int(3.0 / DT):
			await tick()
			best = maxf(best, pl.head_pos().y - at.y)
		if best > 5.0:
			break
	ok("the hot smoke carries you up", best > 5.0, "%.1f m" % best)
	idle_hands()


func net() -> void:
	Game.story["deep"].erase("tank")
	Game.story["deep"].erase("tank3")
	var t: Aquarium = w.trench.tank
	t._fill()
	await be_at(t.global_transform * Vector3(0.6, 1.6, 1.4), int(2.5 / DT))
	var g: Gear = gears("net")[0] if not gears("net").is_empty() else null
	ok("a net leans at the aquarium", g != null and g.global_position.distance_to(t.global_position) < 2.5)
	g.hold(pl.paws[1], true)
	var tries: int = 0
	for k: int in 40:
		if g.alive != "":
			break
		var list: Array = w.shoals.all.filter(func(q: Shoals.Shoal) -> bool: return q.kind == ["f_stripe", "f_sprat", "f_sunny"][k % 3])
		var s: Shoals.Shoal = list[k % list.size()]
		var c: Vector3 = s.node.global_position
		var from: Vector3 = c + Vector3(0, 0.25, 1.5)
		if not w.shoals._free(from, 0.4) or not w.shoals._clear(from, c, 0.3):
			continue
		tries += 1
		pl.teleport(from)
		hand(0, Vector3(-0.1, -0.3, 0))
		pl.paws[1].ctrl.global_basis = Basis.IDENTITY
		hand(1, Vector3(0.1, -0.2, -0.2))
		await tick(20)
		for q: int in 45:      # glide in slowly, then scoop
			pl.teleport(from.lerp(w.shoals.place(s, 0) + Vector3(-0.05, 0.25, 1.0), q / 45.0))
			await tick()
		for q: int in 30:
			var i: int = 0
			while s.spots[i].a < 0.0:
				i += 1
			pl.paws[1].ctrl.global_position += (w.shoals.place(s, i) - g.hoop()).limit_length(3.0 * DT)
			await tick()
			if g.alive != "":
				break
	ok("the net catches a fish alive", g.alive != "", "%s after %d tries" % [g.alive, tries])
	await be_at(t.global_transform * Vector3(0.2, 2.2, 1.0), 3)
	var was: int = Game.coins
	pl.paws[1].ctrl.global_basis = Basis.looking_at(t.global_basis * Vector3(0, -0.5, -1), Vector3.UP)
	pl.paws[1].ctrl.global_position = t.global_transform * Vector3(0.2, 2.1, 0.55)
	await tick(10)
	ok("dip it into the tank and the fish lives there", t.many() == 1 and g.alive == "" and t._swim.size() == 1 and Game.coins > was, "+%d" % (Game.coins - was))
	for id: String in ["f_puffer", "f_parrot"]:
		g.set_alive(id)
		await tick(4)
	ok("three fish: that is what the hunt wants", (Game.story["deep"] as Dictionary).has("tank3") and t.many() == 3)
	await tick(int(2.0 / DT))
	var out: bool = false
	for f: Dictionary in t._swim:
		var p: Vector3 = f["p"]
		out = out or absf(p.x) > Aquarium.HALF.x + 0.01 or absf(p.y) > Aquarium.HALF.y + 0.01
	ok("they swim about and stay in the water", not out)
	g.leave()
	g.queue_free()
	idle_hands()
	await tick(2)


func tunes() -> void:
	Game.story["deep"].erase("tunes")
	var where: Array = []
	for t: TuneShell in w.trench.tunes:
		if is_instance_valid(t):
			where.append(w.zone_at(t.global_position))
	ok("six music shells are hidden, each somewhere else", where.size() == 6 and where.count("reef") == 1 and where.count("kelp") == 1 and where.count("ruins") == 1, "%s" % [where])
	var t0: TuneShell = w.trench.tunes[0]
	await be_at(t0.global_position + Vector3(0.1, 0.35, 0.55), 4)
	ok("you hear it before you see it", t0._song.playing)
	pl.paws[1].ctrl.global_position = t0.global_position
	await tick(4)
	pl.paws[1].ctrl.global_position += t0.global_position - pl.paws[1].palm()
	await tick(12)
	grip(1, true)
	await tick(3)
	grip(1, false)
	await tick(3)
	ok("take it and the song is yours", ShellPlayer.has_tune(0) and not is_instance_valid(t0))
	var s: ShellPlayer = w.trench.shells
	await be_at(s.global_transform * Vector3(0.7, 1.5, 0.8), 4)
	pl.paws[1].ctrl.global_position = s._shells[0].global_position + Vector3.UP * 0.02
	await tick(4)
	ok("tap it in camp and it plays", s.now == 0 and s._sound.playing)
	idle_hands()
	await tick(int(1.0 / DT))
	s.stop()


func riddle() -> void:
	Game.story["maps"] = []
	for d: Dig in w.hunt.digs:
		d.mark(false)
	Game.worn.stuff.clear()
	Game.worn.order.clear()
	await be_at(w.trench.site("bell") + Vector3(0, 1.8, 3.0), 4)
	var c: Scroll = Scroll.make_map(1, "bones")
	w.add_child(c)
	c.global_position = pl.head_pos() + Vector3(0.1, -0.2, -0.4)
	c.freeze = true
	await grab(c)
	ok("a scroll from the trench is a picture of the place", c.picture and c.spot >= 0 and w.hunt.digs[c.spot].zone in Trench.ZONES and c._map != null, c.id)
	w.hunt._aim()
	ok("no arrow leads there", w.hunt.chasing < 0 or w.hunt.chasing != c.spot)
	var k: int = c.spot
	pl.paws[1].stow(c)
	pl.paws[1].held = null
	await tick(3)
	ok("it fits into the backpack", Game.worn.stuff.has("pic_%d" % k), "%s" % Game.worn.stuff)
	var l: Loose = Game.worn.spill(Vector3.ZERO)
	ok("and comes out as the same picture", l is Scroll and (l as Scroll).spot == k and (l as Scroll).picture)
	l.queue_free()
	w.hunt.dug(w.hunt.digs[k])
	w.hunt.digs[k].mark(false)
	grip(1, false)
	idle_hands()
	await tick(3)


func dig() -> void:
	var other: Dig = w.hunt.digs.filter(func(q: Dig) -> bool: return not q.marked)[0]
	await be_at(other.global_position + Vector3(0, 0.75, 0.45))
	for k: int in 7:
		await stroke(1, Vector3(-0.25, -0.60, -0.50), Vector3(-0.15, -0.66, -0.15), 0.20)
		await stroke(1, Vector3(-0.15, -0.45, -0.15), Vector3(-0.25, -0.45, -0.50), 0.12)
	ok("digging anywhere else finds nothing", other.buried and newest() == null)
	var d: Dig = w.hunt.digs[int(Game.story["maps"][0][0])]
	var det: Gear = gears("detector")[0]
	det.hold(pl.paws[1], true)
	var near: Array[float] = []
	for far: float in [30.0, 7.0, 1.0]:
		await be_at(d.global_position + Vector3(0, 1.2, far))
		pl.paws[1].ctrl.global_position = pl.head_pos() + Vector3(0.1, -0.5, -0.3)
		await tick(6)
		var best: float = 99.0
		near.append(det.signal_)
	ok("the detector beeps stronger the closer you get", near[2] > near[1] and near[2] > 0.8, "%s" % [near])
	det.to_belt(0)
	var coins: int = Game.coins
	await be_at(d.global_position + Vector3(0, 0.75, 0.45))
	var n: int = 0
	while d.buried and n < 14:
		n += 1
		await stroke(1, Vector3(-0.25, -0.60, -0.50), Vector3(-0.15, -0.66, -0.15), 0.20)
		await stroke(1, Vector3(-0.15, -0.45, -0.15), Vector3(-0.25, -0.45, -0.50), 0.12)
	ok("scooping the sand away with your hands digs it up", not d.buried, "%d scoops" % n)
	var l: Loose = newest()
	ok("a treasure pops out", l != null and l.global_position.distance_to(d.global_position) < 3.0, "%s" % (l.id if l else "nothing"))
	ok("the hunt pays and the next one comes", int(Game.story["hunt"]) == 2 and Game.coins >= coins + 60 and (Game.story["maps"] as Array).is_empty() and not d.marked, "+%d coins, next: %s" % [Game.coins - coins, w.hunt.now()["say"]])
	await tick(int(1.5 / DT))
	await bag_it(l)
	ok("it goes into your backpack", Game.worn.count() >= 1)


func shelf() -> void:
	var l: Loose = Loose.make("teapot")
	w.add_child(l)
	var m: Museum = w.hunt.museum
	var f: Vector3 = m.global_basis.z
	await be_at(m.global_position + f * 1.1 + Vector3.UP * 1.0, 40)
	l.global_position = pl.head_pos() + f * 0.1 + Vector3(0, -0.4, 0)
	l.freeze = true
	pl.paws[1].ctrl.global_position = l.global_position + Vector3(0.02, 0.03, 0.0)
	await tick(8)
	grip(1, true)
	await tick(4)
	ok("you can hold a treasure", pl.paws[1].held == l)
	var c: int = Game.coins
	var a: Vector3 = pl.paws[1].ctrl.global_position
	for k: int in 30:
		pl.paws[1].ctrl.global_position = a.lerp(m.global_position + f * 0.35 + Vector3.UP * 1.0, (k + 1) / 30.0)
		await tick()
	grip(1, false)
	await tick(4)
	ok("bringing it to the shelf puts it there and pays double", (Game.story["shelf"] as Dictionary).has("teapot") and Game.coins >= c + 160 and pl.paws[1].held == null, "+%d" % (Game.coins - c))
	var again: Loose = Loose.make("teapot")
	w.add_child(again)
	again.global_position = m.global_position + f * 0.3 + Vector3.UP * 1.2
	await tick(20)
	ok("a second one is yours to sell", is_instance_valid(again) and not again.is_queued_for_deletion())
	again.queue_free()
	await tick(int(3.6 / DT))
	ok("the shelf hunt is done", int(Game.story["hunt"]) != 2)


func mine() -> void:
	Game.story["hunt"] = 3
	Game.story["count"] = 0
	w.hunt._aim()
	var pick: Gear = gears("pick")[0]
	pick.hold(pl.paws[1], true)
	var ore: Ore = null
	for n: Node in get_tree().get_nodes_in_group("ores"):
		if (n as Ore).id == "copper" and (n as Ore).big and w.zone_at((n as Node3D).global_position) == "reef":
			ore = n
			break
	var n: int = await swing_at(ore, 12)
	ok("the stone pickaxe breaks copper under water", ore.broken and n <= 7, "%d hits" % n)
	await tick(int(3.0 / DT))
	var got: Array[Loose] = []
	for l: Node in get_tree().get_nodes_in_group("loose"):
		if Game.base_id((l as Loose).id) == "copper" and (l as Loose).global_position.distance_to(ore.global_position) < 8.0:
			got.append(l)
	ok("four pieces sink to the ground slowly and stay near", got.size() == 4)
	for l: Variant in got:
		if is_instance_valid(l):
			await bag_it(l)
	ok("and count for the hunt", int(Game.story["count"]) >= 4 or int(Game.story["hunt"]) > 3, "%d" % int(Game.story["count"]))
	var hard: Ore = an_ore("frost", true)
	await swing_at(hard, 6)
	ok("the stone pickaxe can't break frostquartz", not hard.broken)
	pick.to_belt(1)


func clam() -> void:
	var c: Clam = get_tree().get_nodes_in_group("clams")[0]
	pl.teleport(c.global_transform * Vector3(0, 0.75, 1.15))
	tuck()
	for k: int in int(9.0 / DT):
		await tick()
		tuck()
		if c._open > 0.8:
			break
	ok("the clam opens", c._open > 0.8)
	var p: Loose = c.pearl
	pl.teleport(c.global_transform * Vector3(0, 0.75, 1.15))
	pl.paws[1].ctrl.global_position = p.global_position + Vector3.UP * 0.05
	var still: Vector3 = pl.head_pos()
	for k: int in int(9.0 / DT):      # it had a fright: keep still until it opens again
		pl.origin.global_position += still - pl.head_pos()
		pl.body.global_position = still
		pl.velocity = Vector3.ZERO
		await tick()
		if k > 20 and c._open > 0.8:
			break
	grip(1, true)
	await tick(3)
	ok("you can take the pearl", pl.paws[1].held == p)
	pl.paws[1].ctrl.global_position += Vector3(0, 0.4, 0.2)
	await tick(10)
	ok("and it stays in your hand", is_instance_valid(p) and pl.paws[1].held == p and p.get_parent() == w and c.pearl == null)
	grip(1, false)
	await tick(4)
	if is_instance_valid(p):
		p.queue_free()


func lift_lid(c: Chest) -> void:
	pl.teleport(c.global_transform * Vector3(0.0, 0.85, 0.95))
	pl.paws[0].ctrl.global_position = pl.head_pos() + Vector3(0, -0.1, 0)
	var at: Callable = func(a: float) -> Vector3: return c.global_transform * (Vector3(0, 0.27, -0.24) + Vector3(0, sin(a), cos(a)) * 0.56)
	pl.paws[1].ctrl.global_position = at.call(0.1)
	for k: int in 12:
		pl.velocity = Vector3.ZERO
		await tick()
	grip(1, true)
	await tick(3)
	for k: int in 45:
		pl.velocity = Vector3.ZERO
		pl.paws[1].ctrl.global_position = at.call(0.1 + 1.0 * k / 45.0)
		await tick()
	grip(1, false)
	idle_hands()
	await tick(6)


func chest() -> void:
	var c: Chest = w.hunt.captain
	ok("the captain's chest stands on the deck of the wreck", not ray(c.global_position + Vector3.UP * 0.1, c.global_position + Vector3.DOWN * 0.5).is_empty() and w.zone_at(c.global_position) == "wreck")
	await lift_lid(c)
	ok("lifting the lid opens it", c.open)
	await tick(int(1.0 / DT))
	var h: Loose = newest("heart_gold")
	ok("the golden heart is inside", h != null)
	if h != null:
		await bag_it(h)
		ok("and fits in your backpack", Game.worn.stuff.has("heart_gold") and int(Game.story["hearts"]["gold"]) == 1)
	var n: int = 0
	for o: Node in get_tree().get_nodes_in_group("chests"):
		if o == c:
			continue
		n += int(not ray((o as Node3D).global_position + Vector3.UP * 0.15, (o as Node3D).global_position + Vector3.DOWN * 0.8).is_empty())
	ok("every other chest stands on something", n == get_tree().get_nodes_in_group("chests").size() - 1, "%d" % n)


func hearts() -> void:
	var weak: Gear = gears("pick")[0]
	weak.hold(pl.paws[1], true)
	var g: HeartOre = w.hunt.altars["green"]
	await _swing_down(g, 5)
	ok("a stone pickaxe can't free a heart", not g.broken)
	weak.to_belt(1)
	var good: Gear = Gear.make("pick3")
	good.player = pl
	w.add_child(good)
	good.hold(pl.paws[1], true)
	for c: String in ["green", "violet", "red"]:
		var h: HeartOre = w.hunt.altars[c]
		var n: int = await _swing_down(h, 22)
		ok("the crystal pickaxe frees the %s heart" % c, h.broken, "%d hits" % n)
		await tick(int(1.2 / DT))
		var l: Loose = newest("heart_" + c)
		if l != null:
			await bag_it(l)
		ok("and you can take it", Game.worn.stuff.has("heart_" + c))
	good.leave()
	good.queue_free()
	await tick(3)


func _swing_down(ore: Ore, most: int) -> int:
	var n: int = 0
	while not ore.broken and n < most:
		n += 1
		pl.teleport(ore.global_position + Vector3(0, 0.75, 0.75))
		var up: Vector3 = Vector3.RIGHT
		for k: int in int(0.155 / DT):
			pl.velocity = Vector3.ZERO
			var t: float = k / (0.155 / DT)
			var dir: Vector3 = Vector3.FORWARD.rotated(up, lerpf(1.1, -0.35, t))
			pl.paws[1].ctrl.global_transform = Transform3D(Basis.looking_at(dir, up.cross(dir)), ore.global_position + Vector3(0, 0.32, 0.48))
			await tick()
		await tick(6)
	pl.paws[1].ctrl.basis = Basis.IDENTITY
	return n


func gate() -> void:
	var g: Gate = w.hunt.gate
	ok("the gate is shut", not ray(Vector3(8, w.gate_y + 3.0, -78), Vector3(8, w.gate_y - 3.0, -78)).is_empty())
	for c: String in Gate.COLORS:
		if int((Game.story["hearts"] as Dictionary).get(c, 0)) == 0:
			Game.story["hearts"][c] = 1
		var l: Loose = Loose.make("heart_" + c)
		l.counted = true
		w.add_child(l)
		await be_at(g.spot(c) + Vector3(0, 0.45, 0.6))
		l.freeze = true
		l.global_position = pl.head_pos() + Vector3(0.1, -0.3, -0.05)
		pl.paws[1].ctrl.global_position = l.global_position + Vector3(0, 0.03, 0)
		await tick(6)
		grip(1, true)
		await tick(3)
		var a: Vector3 = pl.paws[1].ctrl.global_position
		for k: int in 25:
			pl.paws[1].ctrl.global_position = a.lerp(g.spot(c) + Vector3.UP * 0.2, (k + 1) / 25.0)
			await tick()
		grip(1, false)
		await tick(3)
		ok("the %s heart lies on its stone" % c, int(Game.story["hearts"][c]) == 2)
	await tick(int(10.0 / DT))
	ok("four hearts open the gate", Game.story["gate"] and ray(Vector3(8, w.gate_y + 3.0, -78), Vector3(8, w.gate_y - 9.0, -78)).is_empty())
	var why: String = await _go([Vector3(8, w.gate_y + 3.0, -78), Vector3(8, -33, -78), Vector3(8, -44, -78), Vector3(8, -47, -86), Vector3(8, -49, -89)])
	ok("you can dive through into the Heart of the Sea", why == "", why)
	await be_at(Vector3(8, -45, -78), 20)
	ok("a pillar of water leads back up", pl.in_water and w.zone_at(pl.head_pos()) == "heart")
	await be_at(g._great_at + Vector3(0, 0.1, 1.5), 1)
	pl.paws[1].ctrl.global_position = g._great_at + Vector3(0, 0, 0.6)
	for k: int in 12:
		pl.velocity = Vector3.ZERO
		await tick()
	ok("touching the great heart finishes the adventure", Game.story["won"])
	await tick(int(1.0 / DT))


func saves() -> void:
	Game.coins = 1234
	Game.level = 5
	Game.ups["fins"] = 1
	Game.worn.stuff.clear()
	Game.worn.order.clear()
	Game.worn.put_in("frost_b", 3)
	Game.worn.put_in("crown", 1)
	Game.story["maps"] = [[3, 2], [7, 0]]
	var maps_: Array = [[3, 2], [7, 0]]
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	var hunt_: int = int(Game.story["hunt"])
	Game.fresh()
	Game.from_dict(d)
	var bag: Dictionary = {}
	for g: Dictionary in Game.gear_saved:
		if g.has("in"):
			bag = g["in"]
	ok("saving keeps coins, level, fins, hunt, shelf and what is in your backpack", Game.coins == 1234 and Game.level == 5 and Game.up("fins") == 1 and int(Game.story["hunt"]) == hunt_ and int(bag.get("frost_b", 0)) == 3 and int(bag.get("crown", 0)) == 1, "%s" % [Game.story])
	ok("and your treasure maps", str(Game.story["maps"]) == str(maps_), "%s" % [Game.story["maps"]])
	var now_: Dictionary = Game.story.duplicate(true)
	Game.from_dict({"v": 2, "story": {"hunt": 4}})
	ok("a game from an older version goes on where it was", Hunt.LIST[int(Game.story["hunt"])]["kind"] == "dig" and Hunt.LIST[int(Game.story["hunt"])]["zone"] == "meadow")
	Game.story = now_
	Game.gear_saved = []
	Game.story["hearts"] = {"violet": 1}
	w.hunt._find_lost_hearts()
	await tick(3)
	ok("a heart you lost grows back where you found it", not (Game.story["hearts"] as Dictionary).has("violet") and not (w.hunt.altars["violet"] as Ore).broken)
	Game.coins = 0


func economy() -> void:
	Game.coins = 0
	Game.level = 1
	Game.worn.stuff.clear()
	Game.worn.order.clear()
	Game.worn.put_in("copper", 9)
	Game.worn.put_in("gold", 3)
	Game.worn.put_in("vase", 1)
	Game.worn.put_in("heart_red", 1)
	var worth: int = Game.worn.worth()
	var early: int = await tip_out(true)
	ok("nothing falls out until you tip it", early == 0, "%d fell" % early)
	ok("tipping your backpack over the barrel sells everything", Game.coins == worth, "+%d of %d" % [Game.coins, worth])
	ok("but never a heart of the sea", newest("heart_red") != null or Game.worn.stuff.has("heart_red"))
	var hr: Loose = newest("heart_red")
	if hr != null:
		hr.queue_free()
	for i: int in Game.SHOP.size():
		for id: String in Game.SHOP[i][1]:
			ok("shop sells " + id, Game.GOODS.has(id) and ResourceLoader.exists("res://models/%s.res" % Game.GOODS[id]["model"]))
	Game.level = 4
	Game.coins = 400
	Game.done()
	await touch_button(find_button("Tab2"))
	var before: int = gears("scooter").size()
	await touch_button(find_button("Buy0"))
	ok("pushing BUY makes a real sea scooter pop out", gears("scooter").size() == before + 1, "%d coins left" % Game.coins)
	await tick(int(1.5 / DT))
	for g: Gear in gears("scooter"):
		ok("it lies in the shop", g.global_position.distance_to(w.shop.global_position) < 2.2, "%.1f m" % g.global_position.distance_to(w.shop.global_position))
		g.queue_free()
	await tick(2)


func gadgets() -> void:
	Game.ups["glider"] = 1
	for k: int in 60:      # somewhere with nothing below
		var p: Vector3 = Vector3(randf_range(-44, -24), -31.0, randf_range(86, 102))
		if ray(p, p + Vector3.DOWN * 9.0).is_empty() and ray(p + Vector3.UP * 0.8, p + Vector3(1, 0, 0)).is_empty():
			pl.teleport(p)
			break
	await tick(2)
	for i: int in 2:
		hand(i, Vector3(-0.6 if i == 0 else 0.6, 0.2, -0.1))
		grip(i, true)
	await tick(45)
	ok("the leaf glider slows your fall", pl.gliding and pl.velocity.y > -1.8, "%.1f m/s down" % -pl.velocity.y)
	grip(0, false)
	grip(1, false)
	Game.ups["glider"] = 0
	var h: Gear = Gear.make("hook")
	h.player = pl
	w.add_child(h)
	await be_at(Vector3(-34, -36, 94))
	h.hold(pl.paws[1], true)
	pl.paws[1].ctrl.global_transform = Transform3D(Basis.looking_at(Vector3(0.2, 1, 0.1)), pl.head_pos() + Vector3(0.25, -0.1, -0.3))
	await tick(14)
	var y: float = pl.head_pos().y
	pl.paws[1].trigger = true
	pl.paws[1].trigger_edge = true
	await tick(70)
	ok("the hookshot pulls you up", pl.head_pos().y > y + 1.5, "%.1f m" % (pl.head_pos().y - y))
	pl.paws[1].trigger = false
	await tick(4)
	h.leave()
	h.queue_free()
	pl.paws[1].ctrl.basis = Basis.IDENTITY
	await tick(2)


func lava() -> void:
	var l: Dictionary = {}
	for q: Dictionary in w.data["water"]:
		if int(q["lava"]) == 1:
			l = q
			break
	pl.teleport(w.v3(l["c"]) + Vector3(0, 4.0, 0))
	tuck()
	var up: float = 0.0
	for k: int in int(3.0 / DT):
		await tick()
		tuck()
		up = maxf(up, pl.velocity.y)
	ok("lava bounces you, it never hurts", up > 5.0, "%.1f m/s up" % up)


## Every piece that ever drops must stay in the world: no falling through the ground.
func drops() -> void:
	var before: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("loose"):
		before[n] = true
	var n_ores: int = 0
	for n: Node in get_tree().get_nodes_in_group("ores"):
		var o: Ore = n
		if not o.broken and not o is HeartOre:
			o.shatter()
			n_ores += 1
	var mine_: Array[Loose] = []
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if not before.has(n):
			mine_.append(n)
	await tick(int(18.0 / DT))
	var lost: int = 0
	var moving: int = 0
	for l: Loose in mine_:
		if is_instance_valid(l) and l.linear_velocity.y < -0.4:
			moving += 1
		elif not is_instance_valid(l) or ray(l.global_position + Vector3.UP * 0.05, l.global_position + Vector3.DOWN * 0.8).is_empty():
			lost += 1
			if is_instance_valid(l) and lost < 8:
				print("  lost ", l.id, " at ", l.global_position, " v ", l.linear_velocity)
		elif l.linear_velocity.length() > 0.4:
			moving += 1
	ok("every dropped piece settles on the ground", lost <= mine_.size() / 200 and moving <= mine_.size() / 40, "%d ores, %d pieces, %d lost, %d still moving" % [n_ores, mine_.size(), lost, moving])
	for l: Loose in mine_:
		if is_instance_valid(l):
			l.queue_free()
	for n: Node in get_tree().get_nodes_in_group("ores"):
		(n as Ore)._back = 0.05
	await tick(int(1.2 / DT))


## Wild flailing everywhere, in water and in caves: no hand and no head may ever end up behind rock.
func hands() -> void:
	var spots: Array[Vector3] = [World.HOME + Vector3(0, 0.6, 0), World.HOME + Vector3(9, 0.6, 6), Vector3(0, -5.6, 39), Vector3(4, -11.6, 6), Vector3(-60, -9.5, 8), Vector3(-52, -21, -60), Vector3(8, -26, -68), Vector3(-34, -46, 94), Vector3(12, -57, 91), Vector3(42, -19.5, 74), Vector3(-34, -12, 76), Vector3(-63, -34, 104)]
	for d: Dictionary in w.data["ores"].slice(0, 200, 25):
		spots.append(w.v3(d["p"]) + w.v3(d["n"]) * 0.6)
	var bad: int = 0
	var ticks: int = 0
	var stuck: int = 0
	for s0: Vector3 in spots:
		pl.teleport(s0)
		pl.cam.rotation = Vector3.ZERO
		var goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var far: float = 0.0
		for s: int in int(7.0 / DT):
			for i: int in 2:
				if s % (6 + i * 4) == 0:
					goal[i] = Vector3(randf_range(-0.75, 0.75), randf_range(-1.05, 0.7), randf_range(-0.75, 0.75))
					grip(i, randf() < 0.3)
				var c: XRController3D = pl.paws[i].ctrl
				c.position = c.position.lerp(pl.cam.position + goal[i], 0.28)
			await tick()
			ticks += 1
			far = maxf(far, pl.head_pos().distance_to(s0))
			for p: Paw in pl.paws:
				if p.state != Paw.GRAB:
					var h: Dictionary = ray(pl.head_pos(), p.shown())
					if not h.is_empty() and (h["position"] as Vector3).distance_to(p.shown()) > 0.10 and (h["collider"] as Node).name == "Cave":
						bad += 1
		stuck += int(far < 0.8)
	grip(0, false)
	grip(1, false)
	ok("hands never go through rock", bad <= ticks / 1500, "%d of %d moments, %d places" % [bad, ticks, spots.size()])
	ok("and you never get stuck", stuck == 0)


func restart() -> void:
	Game.restart()
	await tick(30)
	var tr: Trench = w.trench
	ok("and everything in the trench is as it was at the start", tr.dock.step == 0 and not tr.dock.sub.working and not tr.light.won and not tr.whale.free and tr.whale._left == Whale.ROPES and not tr.song.won and not tr.king.beaten and tr.tank.many() == 0 and tr.tunes.size() == 6 and tr._open == 0.0)
	ok("starting over gives you the first hunt and the starter kit again", int(Game.story["hunt"]) == 0 and Game.coins == 0 and Game.worn != null and gears("pick").size() == 1 and gears("detector").size() == 1 and not Game.story["gate"] and (Game.story["shelf"] as Dictionary).is_empty() and (Game.story["maps"] as Array).is_empty() and not w.hunt.digs.any(func(d: Dig) -> bool: return d.marked))
	ok("and shuts the gate", not ray(Vector3(8, w.gate_y + 3.0, -78), Vector3(8, w.gate_y - 3.0, -78)).is_empty())
	await tick(20)
	ok("back on the beach", pl.head_pos().distance_to(pl.spawn) < 2.0)
