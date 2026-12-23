extends Rig
## Plays the game with simulated hands. HZ=72|90|120. Prints PASS / FAIL and ALL PASSED at the end.

var bad: int = 0
var good: int = 0
var hz: int = 72
var dt: float = 1.0 / 72.0


func check(what: String, ok: bool, more: String = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
	print(("PASS " if ok else "FAIL ") + what + ("   " + more if more != "" else ""))


func _ready() -> void:
	hz = int(OS.get_environment("HZ")) if OS.get_environment("HZ") != "" else 72
	dt = 1.0 / hz
	start(hz)
	await frames(10)
	var only: String = OS.get_environment("ONLY")
	for n: String in ["moving", "climbing", "dummies", "pistol", "loading", "ripping", "cutting", "reactions", "xray", "yard", "machines", "saving"]:
		if (only == "" or only.split(",").has(n)) and has_method("t_" + n):
			print("== ", n, " at ", hz, " Hz")
			await call("t_" + n)
	print("RESULT %d good, %d bad at %d Hz" % [good, bad, hz])
	print("ALL PASSED" if bad == 0 else "NOT PASSED")
	get_tree().quit(0 if bad == 0 else 1)


## Puts your head in the room at p (the play space moves, your real head stays where it is).
func place(p: Vector3, yaw: float = 0.0) -> void:
	pl.origin.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3.ZERO)
	pl.cam.position = Vector3(0, 0.62, 0)
	pl.cam.rotation = Vector3.ZERO
	pl.teleport(p)
	pl.yaw = deg_to_rad(yaw)
	real(0, Vector3(-0.28, 0.40, -0.10))
	real(1, Vector3(0.28, 0.40, -0.10))
	for w: Paw in pl.paws:
		w.reset()


## Your real hand in your real room (relative to where you stand).
func real(i: int, at: Vector3, dir: Vector3 = Vector3.FORWARD, up: Vector3 = Vector3.UP) -> void:
	var b: Basis = Basis.looking_at(dir, up)
	pl.paws[i].point.transform = Transform3D(b, at)
	pl.paws[i].ctrl.transform = Transform3D(Basis(b.x, b.z, -b.y), at)


func feet() -> float:
	return pl.body.global_position.y - 0.56


## Moves both hands along a path of points in secs.
func stroke(path: Array, secs: float, which: Array = [0, 1]) -> void:
	var n: int = maxi(2, roundi(secs * hz))
	for k: int in n:
		var t: float = float(k + 1) / n * (path.size() - 1)
		var i: int = mini(int(t), path.size() - 2)
		var p: Vector3 = (path[i] as Vector3).lerp(path[i + 1], t - i)
		for w: int in which:
			real(w, Vector3(absf(p.x) * (-1.0 if w == 0 else 1.0), p.y, p.z))
		await get_tree().process_frame


func t_moving() -> void:
	place(Vector3(0, 1.2, 14.5))
	await frames(hz)
	check("you land on the plate", absf(feet()) < 0.06, "%.3f m" % feet())
	var a: Vector3 = pl.body.global_position
	await frames(hz * 2)
	check("standing still is really still", pl.body.global_position.distance_to(a) < 0.0005, "%.5f m" % pl.body.global_position.distance_to(a))
	# one push straight down
	var top: float = 0.0
	real(0, Vector3(-0.25, 0.30, -0.15))
	real(1, Vector3(0.25, 0.30, -0.15))
	await frames(6)
	await stroke([Vector3(0.25, 0.30, -0.15), Vector3(0.25, -0.18, -0.15)], 0.16)
	await stroke([Vector3(0.25, -0.18, -0.15), Vector3(0.25, 0.0, -0.15)], 0.10)
	for i: int in hz:
		top = maxf(top, feet())
		await get_tree().process_frame
	check("a push down launches you", top > 0.7 and top < 3.6, "%.2f m high" % top)
	await frames(hz)
	# running: quick strokes backwards add speed
	place(Vector3(0, 0.6, 14.5))
	await frames(hz / 2)
	var speeds: Array[float] = []
	var most: float = 0.0
	for k: int in 6:
		await stroke([Vector3(0.24, 0.20, -0.42), Vector3(0.24, -0.02, -0.30), Vector3(0.24, -0.04, 0.05), Vector3(0.24, 0.16, 0.22)], 0.20)
		var v: float = Vector2(pl.velocity.x, pl.velocity.z).length()
		speeds.append(snappedf(v, 0.1))
		most = maxf(most, v)
		await stroke([Vector3(0.24, 0.16, 0.22), Vector3(0.24, 0.34, -0.10), Vector3(0.24, 0.20, -0.42)], 0.16)
	check("running builds up speed", most > 3.0 and most <= 10.5, str(speeds))
	check("it goes forward", pl.body.global_position.z < 11.5, "%.1f m" % (14.5 - pl.body.global_position.z))
	real(0, Vector3(-0.28, 0.40, -0.10))
	real(1, Vector3(0.28, 0.40, -0.10))
	await frames(hz * 2)
	a = pl.body.global_position
	await frames(hz)
	check("you stop again", pl.body.global_position.distance_to(a) < 0.001)
	# hands never go into the ground
	var worst: float = 9.0
	place(Vector3(0, 0.6, 14.5))
	for k: int in 4:
		await stroke([Vector3(0.3, 0.3, -0.2), Vector3(0.3, -0.5, -0.2)], 0.05)
		for w: Paw in pl.paws:
			worst = minf(worst, w.pos.y)
		await stroke([Vector3(0.3, -0.5, -0.2), Vector3(0.3, 0.3, -0.2)], 0.05)
		for w: Paw in pl.paws:
			worst = minf(worst, w.pos.y)
	check("hands stay above the ground", worst > 0.055, "%.3f m" % worst)
	# a resting hand does not shake
	place(Vector3(0, 0.6, 14.5))
	await frames(hz / 2)
	real(0, Vector3(-0.28, -0.05, -0.2))
	await frames(hz / 2)
	var lo: Vector3 = pl.paws[0].shown()
	var hi: Vector3 = lo
	var b0: Vector3 = pl.body.global_position
	var bm: float = 0.0
	for i: int in hz:
		await get_tree().process_frame
		lo = lo.min(pl.paws[0].shown())
		hi = hi.max(pl.paws[0].shown())
		bm = maxf(bm, pl.body.global_position.distance_to(b0))
	check("a hand resting on the ground does not jitter", (hi - lo).length() < 0.002 and bm < 0.002, "%.5f / %.5f" % [(hi - lo).length(), bm])
	# the stick walks slowly
	real(0, Vector3(-0.28, 0.40, -0.10))
	place(Vector3(0, 0.6, 14.5))
	await frames(hz / 2)
	a = pl.body.global_position
	pl.stick = Vector2(0, 1)
	await frames(hz)
	pl.stick = Vector2.ZERO
	var w1: float = a.z - pl.body.global_position.z
	check("the left stick walks slowly", w1 > 1.0 and w1 < 2.4, "%.2f m/s" % w1)
	await frames(hz / 2)
	a = pl.body.global_position
	await frames(hz / 2)
	check("letting go of the stick stops you", pl.body.global_position.distance_to(a) < 0.002)


func t_climbing() -> void:
	# up the front of the building, hand over hand
	place(Vector3(3.6, 0.62, -21.45))
	await frames(hz / 3)
	var start_y: float = pl.body.global_position.y
	var y: float = 0.25
	for k: int in 14:
		var i: int = k % 2
		var x: float = -0.18 if i == 0 else 0.18
		# look where the wall is, then reach there round the ledges, as you would
		var eye_: Vector3 = pl.cam.global_position + Vector3(x, 0.30, 0)
		var h: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye_, eye_ + Vector3(0, 0, -2), 1))
		var far: float = eye_.distance_to(h["position"]) if not h.is_empty() else 0.6
		for q: Vector3 in [Vector3(x, 0.45, -0.22), Vector3(x, 0.92, -0.22), Vector3(x, 0.92, -far + 0.02)]:
			real(i, q)
			await frames(3)
		press(i, true)
		await frames(3)
		if k > 0:
			press(1 - i, false)
		var n: int = roundi(0.22 * hz)
		for j: int in n:
			var t: float = float(j + 1) / n
			real(i, Vector3(x, lerpf(0.92, 0.42, t), lerpf(-far + 0.02, -minf(far, 0.55), t)))
			await get_tree().process_frame
	var up: float = pl.body.global_position.y - start_y
	check("you can climb the building", up > 4.0, "%.2f m in 14 grips (%s %s)" % [up, pl.paws[0].state, pl.paws[1].state])
	var hang: Vector3 = pl.body.global_position
	await frames(hz)
	check("holding on keeps you there", pl.body.global_position.distance_to(hang) < 0.03, "%.4f" % pl.body.global_position.distance_to(hang))
	press(0, false)
	press(1, false)
	real(0, Vector3(-0.28, 0.40, 0.10))
	real(1, Vector3(0.28, 0.40, 0.10))
	await frames(hz * 2)
	check("letting go drops you", pl.body.global_position.y < hang.y - 2.0)
	# not the floor you stand on
	place(Vector3(0, 0.6, 14.5))
	await frames(hz / 2)
	real(1, Vector3(0.25, -0.02, -0.2))
	await frames(4)
	press(1, true)
	await frames(6)
	check("the ground cannot be grabbed", pl.paws[1].state != Paw.GRAB)
	press(1, false)
	# through walls?
	place(Vector3(3.6, 0.62, -21.45))
	await frames(hz / 3)
	var deepest: float = 99.0
	for k: int in 6:
		real(1, Vector3(0.2, 0.5, -0.2))
		await frames(3)
		real(1, Vector3(0.2, 0.5, -1.1))
		for j: int in 6:
			await get_tree().process_frame
			deepest = minf(deepest, pl.paws[1].pos.z)
	check("hands never go through a wall", deepest > -22.0 + 0.05, "%.3f" % deepest)
	real(1, Vector3(0.28, 0.40, -0.10))


## A dummy at a place, after it has settled.
func dummy(at: Vector3, mode: int = Dummy.STAND) -> Dummy:
	main.yard.clear()
	await frames(2)
	var d: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.03), mode)
	main.yard.add_child(d)
	await frames(hz / 2)
	return d


func t_dummies() -> void:
	var d: Dummy = await dummy(Vector3(0, 0, 12), Dummy.STAND)
	await frames(hz * 2)
	var up: float = d.parts[1].global_basis.y.y
	check("a standing dummy sits upright", up > 0.95 and d.middle().y > 0.25, "%.2f, chest at %.2f m" % [up, d.middle().y])
	var a: Vector3 = d.middle()
	await frames(hz * 2)
	check("and stays where it is", d.middle().distance_to(a) < 0.05, "%.3f" % d.middle().distance_to(a))
	d.mode = Dummy.LIMP
	await frames(hz * 2)
	check("limp means it falls over or slumps", d.parts[1].global_basis.y.y < 0.9 or d.parts[2].global_position.y < 0.5, "%.2f" % d.parts[1].global_basis.y.y)
	var gap: float = 0.0
	for j: int in range(1, 9):
		gap = maxf(gap, d.socket(j).distance_to(d.root(j)))
	check("the joints hold together", gap < 0.012, "%.4f m" % gap)
	d = await dummy(Vector3(0, 6.0, 12), Dummy.LIMP)
	await frames(hz * 3)
	gap = 0.0
	for j: int in range(1, 9):
		gap = maxf(gap, d.socket(j).distance_to(d.root(j)))
	check("a fall does not break the physics", gap < 0.02 and d.middle().y > 0.05 and d.middle().y < 0.6, "%.4f m, y %.2f" % [gap, d.middle().y])
	d = await dummy(Vector3(0, 0, 8), Dummy.WALK)
	a = d.middle()
	var far: float = 0.0
	for i: int in hz * 6:
		await get_tree().physics_frame
		far = maxf(far, d.middle().distance_to(a))
	check("a walking dummy gets somewhere", far > 1.2, "%.2f m" % far)
	# picking one up
	place(Vector3(0, 0.6, 14.5))
	d = await dummy(Vector3(0.28, 0, 14.0), Dummy.LIMP)
	await frames(hz)
	var at: Vector3 = d.parts[1].global_position
	real(1, pl.origin.to_local(at + Vector3(0.05, 0.12, 0.0)), Vector3(0, -0.6, -1))
	await frames(4)
	press(1, true)
	await frames(3)
	check("grip takes hold of a body", pl.paws[1].hold != null)
	for i: int in hz:
		real(1, pl.origin.to_local(at + Vector3(0.05, 0.12, 0.0)).lerp(Vector3(0.25, 0.65, -0.5), float(i) / hz), Vector3(0, -0.6, -1))
		await get_tree().process_frame
	check("and lifts it", d.middle().y > 0.38, "%.2f m" % d.middle().y)
	if pl.paws[1].hold != null:
		check("the body stays in the hand", pl.paws[1].hold.gap().length() < 0.05, "%.3f" % pl.paws[1].hold.gap().length())
	# and throw it
	await stroke([Vector3(0.25, 0.65, -0.2), Vector3(0.25, 0.75, -0.75)], 0.10, [1])
	press(1, false)
	await frames(2)
	var v: float = d.parts[1].linear_velocity.length()
	check("letting go while swinging throws it", v > 2.0, "%.1f m/s" % v)
	real(1, Vector3(0.28, 0.40, -0.10))


func aim_at(i: int, at: Vector3, from: Vector3) -> void:
	real(i, from, (at - (pl.origin.global_transform * from + Vector3(0, 0.07, 0))).normalized())


func t_pistol() -> void:
	place(Vector3(0, 0.6, 14.5))
	var g: Gun = item("pistol") as Gun
	# take it from the ground
	var at: Vector3 = g.visual.global_position
	place(at + Vector3(-0.1, 0.55, 0.45))
	await frames(hz / 3)
	real(1, pl.origin.to_local(at + Vector3(0, 0.03, 0)), Vector3(0, -0.4, -1))
	await frames(4)
	press(1, true)
	await frames(6)
	check("the pistol comes off the ground", g.main == pl.paws[1] and g.state == Item.HELD)
	var d: Dummy = await dummy(pl.body.global_position + Vector3(0.2, -0.56, -3.0))
	aim_at(1, d.parts[1].global_position, Vector3(0.12, 0.52, -0.40))
	await frames(12)
	var off: float = g.visual.global_position.distance_to(pl.paws[1].shown())
	check("it lies exactly in the hand", off < 0.004, "%.4f m" % off)
	var before: Vector3 = d.middle()
	Sfx.log_.clear()
	press(1, true, true)
	await get_tree().process_frame
	var up: float = 0.0
	for i: int in 8:
		await get_tree().process_frame
		up = maxf(up, g.kick.y)
	press(1, true, false)
	check("it fires", Sfx.log_.has("shot_pistol"), str(Sfx.log_.keys()))
	check("it kicks", up > 0.05, "%.2f rad" % up)
	check("the bullet leaves a hole", d.look.marks > 0)
	check("a round is gone", g.mag == 12 and g.chamber, "%d" % g.mag)
	await frames(hz)
	check("and the recoil settles", g.kick.length() < 0.01, "%.4f" % g.kick.length())
	for i: int in 3:
		aim_at(1, d.parts[2].global_position, Vector3(0.12, 0.52, -0.40))
		await frames(8)
		press(1, true, true)
		await frames(3)
		press(1, true, false)
		await frames(roundi(hz * 0.2))
	check("shots push it", d.middle().distance_to(before) > 0.02 or d.ko > 0.0)
	check("points come in", Game.points > 0, str(Game.points))
	press(1, false)
	await frames(hz / 2)
	check("letting go drops it", g.state == Item.LOOSE)


func t_loading() -> void:
	place(Vector3(0, 0.6, 14.5))
	main.yard.clear()
	await frames(4)
	aim_at(1, Vector3(0, 0.3, 0), Vector3(0.12, 0.42, -0.35))
	await frames(3)
	var g: Gun = give(1, "pistol") as Gun
	await frames(6)
	for i: int in 16:
		press(1, true, true)
		await frames(2)
		press(1, true, false)
		await frames(ceili(hz * 0.16))
	check("14 rounds, then the slide stays open", g.locked_back and g.mag == 0 and not g.chamber, "%d %s" % [g.mag, g.chamber])
	pl.press("ax_button", 1)
	await frames(4)
	check("A drops the magazine", g.mag == -1)
	# a new one from the belly
	real(0, Vector3(-0.05, 0.62 - 0.46, -0.12))
	await frames(4)
	press(0, true)
	await frames(3)
	check("the hand at your belly gets a magazine", pl.paws[0].item is Ammo)
	var well: Vector3 = pl.origin.to_local(g.visual.global_transform * Vector3(0, -0.05, 0.02))
	for i: int in hz / 3:
		real(0, Vector3(-0.05, 0.16, -0.12).lerp(well, float(i) / (hz / 3 - 1)), pl.paws[1].point.transform.basis * Vector3.FORWARD)
		await get_tree().process_frame
	await frames(4)
	check("it clicks into the gun", g.mag == 14 and pl.paws[0].item == null, str(g.mag))
	press(0, false)
	pl.press("ax_button", 1)
	await frames(6)
	check("A closes the slide and loads", g.chamber and g.mag == 13 and not g.locked_back)
	# racking by hand
	var rack: Vector3 = pl.origin.to_local(g.visual.global_transform * (g.d["rack"] as Vector3))
	real(0, rack + Vector3(0, 0.02, 0.0))
	await frames(4)
	press(0, true)
	await frames(3)
	check("the other hand can take the slide", g.second == pl.paws[0] and g.second_how == "rack", g.second_how)
	for i: int in 10:
		real(0, rack + Vector3(0, 0.02, 0.006 * (i + 1)))
		await get_tree().process_frame
	check("and pull it back", g.slide > 0.9, "%.2f" % g.slide)
	press(0, false)
	await frames(hz / 4)
	check("a round flies out, the next one goes in", g.mag == 12 and g.chamber, "%d %s" % [g.mag, g.chamber])
	press(1, false)
	await frames(2)
	g.queue_free()
	# the shotgun: pump
	aim_at(1, Vector3(0, 0.3, 0), Vector3(0.14, 0.40, -0.25))
	await frames(3)
	var s: Gun = give(1, "shotgun") as Gun
	await frames(6)
	press(1, true, true)
	await frames(3)
	press(1, true, false)
	check("the shotgun has to be pumped", s.spent and not s.ready_to_fire())
	await frames(hz / 3)
	var fore: Vector3 = pl.origin.to_local(s.visual.global_transform * (s.d["fore"] as Vector3))
	real(0, fore)
	await frames(4)
	press(0, true)
	await frames(4)
	check("the pump can be held", s.second == pl.paws[0] and s.second_how == "fore", s.second_how)
	for i: int in 24:
		var k: float = sin(PI * float(i + 1) / 24.0)
		real(0, fore + Vector3(0, 0, 0.10 * k))
		await get_tree().process_frame
	await frames(4)
	check("pumping loads the next shell", s.ready_to_fire() and s.mag == 4, "mag %d chamber %s spent %s" % [s.mag, s.chamber, s.spent])
	press(0, false)
	press(1, false)
	await frames(2)
	s.queue_free()
	real(0, Vector3(-0.28, 0.40, -0.10))
	real(1, Vector3(0.28, 0.40, -0.10))
