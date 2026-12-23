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
	for n: String in ["moving", "climbing", "steps", "dummies", "pistol", "loading", "ripping", "cutting", "reactions", "organs", "pace", "warm", "xray", "yard", "machines", "saving"]:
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
	for i: int in hz * 5:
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


## Grabs part b of a dummy with hand i where it is.
func grab_part(i: int, d: Dummy, b: int) -> void:
	var at: Vector3 = d.parts[b].global_position
	var side: float = -1.0 if i == 0 else 1.0
	real(i, pl.origin.to_local(at + Vector3(0.03 * side, 0.03, 0.05)), (Vector3(-0.2 * side, -0.5, -1)).normalized())
	await frames(3)
	press(i, true)
	await frames(3)


func t_ripping() -> void:
	place(Vector3(0, 0.6, 14.5))
	for what: Array in [[5, 1, 5, "a hand"], [4, 1, 4, "a forearm"], [2, 1, 2, "the head"], [0, 1, 1, "the body at the waist"]]:
		var d: Dummy = await dummy(Vector3(0.0, 0, 13.95), Dummy.LIMP)
		await frames(hz / 2)
		var a: Hold = null
		for i: int in 2:
			var b: int = what[i]
			pl.paws[i].hold = Hold.make(d, b, d.parts[b].global_position, pl.paws[i].fist, pl.paws[i])
			real(i, pl.origin.to_local(d.parts[b].global_position))
			press(i, true)
			await frames(1)
			pl.paws[i].hold.at = Vector3.ZERO
			pl.paws[i].hold.repin()
		await frames(4)
		# lift it up in front of you, then pull apart
		var p0: Vector3 = pl.paws[0].ctrl.position
		var p1: Vector3 = pl.paws[1].ctrl.position
		var m0: Vector3 = Vector3(-0.12, 0.45, -0.45)
		var m1: Vector3 = Vector3(0.12, 0.45, -0.45)
		for i: int in hz / 2:
			real(0, p0.lerp(m0, float(i) / (hz / 2)))
			real(1, p1.lerp(m1, float(i) / (hz / 2)))
			await get_tree().process_frame
		var pulled: float = 0.0
		var was: int = d.state[what[2]]
		Sfx.log_.clear()
		for i: int in hz * 2:
			var k: float = float(i) / hz * 0.45
			real(0, m0 + Vector3(-k, 0, 0))
			real(1, m1 + Vector3(k, 0, 0))
			await get_tree().process_frame
			pulled = maxf(pulled, d.stretch[what[2]])
			if d.state[what[2]] == Dummy.OFF:
				break
		var loose: String = ""
		for j: int in range(1, 9):
			if d.state[j] == Dummy.OFF:
				loose += Dummy.NAMES[j] + " "
		check("two hands rip off %s" % what[3], loose != "", "%s stretched %.2f m, cracks %d" % [loose, pulled, int(Sfx.log_.get("crack", 0))])
		press(0, false)
		press(1, false)
		await frames(6)
		check("  and the rest stays calm", d.middle().length() < 40.0 and d.parts[1].linear_velocity.length() < 12.0, "%.1f m/s" % d.parts[1].linear_velocity.length())
	# pulled only a little it goes back together
	var e: Dummy = await dummy(Vector3(0.0, 0, 13.95), Dummy.LIMP)
	e.give(4)
	e.parts[4].apply_central_impulse(Vector3(-1.5, 1, 0))
	await frames(hz)
	check("pulled only a little, it slips back", e.state[4] == Dummy.ON, str(e.state[4]))
	real(0, Vector3(-0.28, 0.40, -0.10))
	real(1, Vector3(0.28, 0.40, -0.10))


## Swings what hand 1 holds through a point: the edge first, at v m/s.
func swing(it: Item, at: Vector3, way: Vector3, blade: Vector3, v: float, reach_: float) -> void:
	# the hand is reach_ behind the point, along the blade
	var g: Basis
	var z: Vector3 = -blade.normalized()              # blade runs along -z of the grip pose
	var y: Vector3 = -way.normalized()                # the edge looks along -y
	g = Basis(y.cross(z), y, z).orthonormalized()
	var h: Vector3 = at - blade.normalized() * reach_
	var n: int = maxi(6, roundi(0.9 / v * hz))
	pl.paws[1].ctrl.global_transform = Transform3D(g, h - way.normalized() * 0.45)
	pl.paws[1].point.global_transform = pl.paws[1].ctrl.global_transform
	await frames(8)
	for i: int in n:
		pl.paws[1].ctrl.global_transform = Transform3D(g, h + way.normalized() * (0.9 * float(i + 1) / n - 0.45))
		pl.paws[1].point.global_transform = pl.paws[1].ctrl.global_transform
		await get_tree().process_frame
		if it is Blade and (it as Blade).stuck_in != null:
			break


func t_cutting() -> void:
	place(Vector3(0, 0.6, 14.5))
	var s: Blade = give(1, "sword") as Blade
	await frames(6)
	# fast and sideways through the chest, tilted
	var d: Dummy = await dummy(Vector3(0.0, 0, 13.65))
	var before: int = Dummy.all.size()
	await swing(s, d.parts[1].global_position + Vector3(0, 0.02, 0), Vector3(-1, -0.25, 0), Vector3(0, 0.0, -1), 9.0, 0.45)
	await frames(4)
	check("a fast swing goes through the body", Dummy.all.size() > before, "%d pieces" % Dummy.all.size())
	var other: Dummy = null
	for x: Dummy in Dummy.all:
		if x != d and x.piece and (other == null or x.has(1)):
			other = x
	if other != null:
		check("both halves have parts and bones", d.count() >= 1 and other.count() >= 1 and d.look.opened and other.look.opened, "%d + %d parts" % [d.count(), other.count()])
		var v0: int = (d.skin_k[1]["v"] as PackedVector3Array).size() if d.skin_k[1] != null else 0
		var v1: int = (other.skin_k[1]["v"] as PackedVector3Array).size() if other.skin_k[1] != null else 0
		check("the cut goes through the chest itself", v0 > 150 and v1 > 150 and v0 + v1 > 924, "%d / %d corners" % [v0, v1])
		await frames(hz)
		check("the halves lie apart", d.middle().distance_to(other.middle()) > 0.12, "%.2f m" % d.middle().distance_to(other.middle()))
		# cut a half again
		var big: Dummy = d if d.count() > other.count() else other
		var n: int = Dummy.all.size()
		var b: int = 4 if big.has(4) else big.core()
		var plane: Plane = Plane(big.parts[b].global_basis * BodyMesh.dir(-1), (big.parts[b].global_basis * BodyMesh.dir(-1)).dot(big.parts[b].global_position))
		big.slice(plane, [b])
		await frames(4)
		check("a half can be cut again", Dummy.all.size() > n, "%d pieces" % Dummy.all.size())
	# medium: stuck
	d = await dummy(Vector3(0.0, 0, 13.65))
	before = Dummy.all.size()
	await swing(s, d.parts[1].global_position + Vector3(0, 0.02, 0), Vector3(-1, -0.1, 0), Vector3(0, 0.0, -1), 3.4, 0.45)
	check("medium speed gets stuck", s.stuck_in == d and Dummy.all.size() == before, "stuck %s" % [s.stuck_in != null])
	var was: bool = s.stuck_in != null
	real(1, Vector3(0.45, 0.85, 0.1))
	await frames(hz / 2)
	check("and comes out when you pull", s.stuck_in == null and was)
	# slow: only a line
	d = await dummy(Vector3(0.0, 0, 13.65))
	before = Dummy.all.size()
	await swing(s, d.parts[1].global_position + Vector3(0, 0.02, 0.0), Vector3(-1, 0.0, 0), Vector3(0, 0.0, -1), 1.0, 0.72)
	check("slow only leaves a cut", s.stuck_in == null and d.look.marks > 0 and Dummy.all.size() == before, "%d marks, stuck %s, %d -> %d" % [d.look.marks, s.stuck_in != null, before, Dummy.all.size()])
	press(1, false)
	await frames(2)
	s.queue_free()
	# a stab with the knife
	var k: Blade = give(1, "knife") as Blade
	d = await dummy(Vector3(0.0, 0, 13.75))
	var c: Vector3 = d.parts[1].global_position
	pl.paws[1].ctrl.global_transform = Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.60))
	pl.paws[1].point.global_transform = pl.paws[1].ctrl.global_transform
	await frames(10)
	for i: int in 10:
		pl.paws[1].ctrl.global_position = c + Vector3(0, 0, 0.60 - 0.042 * (i + 1))
		await get_tree().process_frame
		if k.stuck_in != null:
			break
	check("a stab goes in and stays", k.stuck_in == d, "%s" % [k.stuck_in])
	press(1, false)
	await frames(hz / 2)
	check("let go, it stays in the body", k.stuck_in == d and k.state == Item.LOOSE and k.global_position.distance_to(d.middle()) < 0.5, "%.2f m" % k.global_position.distance_to(d.middle()))
	k.queue_free()
	real(1, Vector3(0.28, 0.40, -0.10))


func t_reactions() -> void:
	place(Vector3(0, 0.6, 14.5))
	var d: Dummy = await dummy(Vector3(0, 0, 12.0))
	await frames(hz)
	var a: Vector3 = d.middle()
	d.shot(1, a + Vector3(0, 0, 0.1), Vector3(0, 0, -1), 9.0, 0.008, 0.3)
	await frames(roundi(hz * 0.4))
	check("a body shot makes it stagger, not drop", d.ko <= 0.0 and d.parts[1].global_basis.y.y > 0.6 and d.middle().distance_to(a) > 0.03, "moved %.2f m, upright %.2f" % [d.middle().distance_to(a), d.parts[1].global_basis.y.y])
	for i: int in 5:
		d.shot(1, d.middle() + Vector3(0, 0, 0.1), Vector3(0, 0, -1), 9.0, 0.008, 0.3)
		await frames(5)
	check("more of them bring it down", d.ko > 0.0)
	d = await dummy(Vector3(0, 0, 12.0))
	d.hurt_bone(3, 2.0, d.root(3))
	await frames(hz)
	check("a broken arm hangs loose", not d._usable(3) and d.bone[3] <= 0.0 and d.state[3] == Dummy.ON)
	check("a broken bone is marked for the x-ray", d.look.joints[3].z == 1.0)
	# a free hand goes to the wound
	var near: Array[float] = []
	for x: Array in [[1, Vector3(-0.05, 0.02, -0.1)], [1, Vector3(0.06, -0.05, -0.1)], [3, Vector3(0, 0, -0.05)], [2, Vector3(0.05, 0.05, -0.13)]]:
		d = await dummy(Vector3(0, 0, 12.0))
		await frames(hz)
		var spot: Vector3 = d.parts[x[0]].global_transform * (x[1] as Vector3)
		d.shot(x[0], spot, Vector3(0, 0, 1), 1.2, 0.006, 0.12)
		var r: Vector3 = d.rest_point(x[0], spot)
		var best: float = 9.0
		for i: int in hz * 2:
			await frames(1)
			var hand: int = 5 if d._sore_side < 0 else 8
			var palm: Vector3 = d.parts[hand].global_transform * (BodyMesh.on_arm(d._sore_side, BodyMesh.PALM) - Dummy.rest_centre(hand))
			best = minf(best, palm.distance_to(d.parts[x[0]].global_transform * (r - Dummy.rest_centre(x[0]))))
		near.append(snappedf(best, 0.001))
	check("a hand is pressed on the wound", near.max() < 0.20, "%s m away" % [near])
	# a strong gun goes on into the next one
	main.yard.clear()
	await frames(2)
	var line: Array[Dummy] = []
	for i: int in 2:
		var x: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 12.6 - i * 0.8)), Dummy.STAND)
		main.yard.add_child(x)
		line.append(x)
	await frames(hz / 2)
	var g: Gun = give(1, "rifle") as Gun
	await frames(4)
	aim_at(1, line[0].parts[1].global_position, Vector3(0.05, 0.30, -0.35))
	await frames(8)
	press(1, true, true)
	await frames(2)
	press(1, true, false)
	await frames(2)
	check("a rifle goes through into the next one", line[0].look.marks > 0 and line[1].look.marks > 0, "%d / %d marks" % [line[0].look.marks, line[1].look.marks])
	var out: bool = false
	for i: int in 10:
		out = out or line[0].look.marks_b[i].w == 3.0
	check("the way out is a torn hole", out)
	press(1, false)
	await frames(2)
	g.queue_free()
	# shotgun near and far
	var hurt: Array[float] = []
	for far: float in [1.2, 11.0]:
		d = await dummy(Vector3(0, 0, 13.6 - far))
		g = give(1, "shotgun") as Gun
		await frames(4)
		aim_at(1, d.parts[1].global_position, Vector3(0.05, 0.30, -0.35))
		await frames(8)
		press(1, true, true)
		await frames(2)
		press(1, true, false)
		hurt.append(1.0 - d.life)
		check("shotgun at %d m opens the body: %s" % [roundi(far), "yes" if d.look.opened else "no"], d.look.opened == (far < 5.0))
		press(1, false)
		await frames(2)
		g.queue_free()
	check("the shotgun hurts far more up close", hurt[0] > hurt[1] * 3.0, "%.2f / %.2f" % [hurt[0], hurt[1]])
	real(1, Vector3(0.28, 0.40, -0.10))


func t_xray() -> void:
	place(Vector3(0, 0.6, 14.5))
	var d: Dummy = await dummy(Vector3(0, 0, 12.0))
	check("an unhurt body draws no bones", d.look.bones == null and not d.look.opened)
	# the button on the left wrist, pushed with the right hand
	real(0, Vector3(-0.12, 0.42, -0.35), Vector3(0.5, 0, -1), Vector3(0, 1, 0.2))
	real(1, Vector3(0.3, 0.42, -0.2))
	await frames(8)
	var av: Avatar = null
	for n: Node in pl.get_children():
		if n is Avatar:
			av = n
	var at: Vector3 = av._btn.global_position
	var from: Vector3 = at + av._btn.global_basis.y.normalized() * 0.25
	for i: int in 16:
		var p: Vector3 = from.lerp(at + av._btn.global_basis.y.normalized() * 0.02, float(i) / 15.0)
		var dir: Vector3 = (at - from).normalized()
		pl.paws[1].point.global_transform = Transform3D(Basis.looking_at(dir, Vector3.RIGHT), p - dir * 0.085)
		pl.paws[1].ctrl.global_transform = Transform3D(pl.paws[1].point.global_basis, p - dir * 0.085)
		await get_tree().process_frame
	check("a finger on the wrist button switches the x-ray on", Game.xray, "%.3f m" % (pl.paws[1].shown() - pl.paws[1].aim().z * 0.085).distance_to(at))
	check("now you see its bones", d.look.bones != null and d.look.bones.visible)
	real(1, Vector3(0.3, 0.42, -0.2))
	await frames(6)
	Game.set_xray(false)
	await frames(3)
	check("off again: the bones are gone", d.look.bones == null)
	real(0, Vector3(-0.28, 0.40, -0.10))
	real(1, Vector3(0.28, 0.40, -0.10))


func t_yard() -> void:
	main.yard.clear()
	await frames(3)
	place(Vector3(0, 0.62, 4.0))
	await frames(6)
	# push the first button on the desk
	var b: Push = null
	for x: Push in Push.all:
		if x.label != null and x.label.text == "+1":
			b = x
	var up: Vector3 = b.global_basis.y.normalized()
	for i: int in 14:
		var p: Vector3 = b.global_position + up * lerpf(0.30, 0.03, float(i) / 13.0)
		pl.paws[1].ctrl.global_position = p
		pl.paws[1].point.global_position = p
		await get_tree().process_frame
	await frames(3)
	check("the button makes a dummy", main.yard.whole_ones() == 1, str(main.yard.whole_ones()))
	real(1, Vector3(0.28, 0.40, -0.10))
	for i: int in 9:
		main.yard.spawn(1)
	check("never more than %d at once" % Yard.MOST, main.yard.whole_ones() <= Yard.MOST, str(main.yard.whole_ones()))
	var d: Dummy = null
	for x: Dummy in Dummy.all:
		d = x
	for i: int in 14:
		d.slice(Plane(Vector3.UP.rotated(Vector3.RIGHT, i * 0.7), 0.1 + d.middle().y * 0.0 + (Vector3.UP.rotated(Vector3.RIGHT, i * 0.7)).dot(d.middle())), [0, 1, 2, 3, 4, 5, 6, 7, 8])
		for x: Dummy in Dummy.all.duplicate():
			if x.piece and x.count() > 1:
				x.slice(Plane(Vector3.RIGHT, x.middle().x + 0.01), [x.core()])
		await frames(2)
	await frames(hz)
	var pieces: int = 0
	for x: Dummy in Dummy.all:
		pieces += int(x.piece)
	check("old pieces are cleaned up", pieces <= Yard.PIECES, str(pieces))
	# lift
	main.yard.clear()
	place(Vector3(-7.4, 0.95, -25.0))
	await frames(hz / 2)
	main.yard.lift.call_to(true)
	var worst: float = 0.0
	for i: int in hz * 9:
		await get_tree().process_frame
		worst = maxf(worst, absf(pl.body.global_position.y - 0.56 - main.yard.lift.position.y))
	check("the lift takes you to the roof", main.yard.lift.position.y > 24.1 and pl.body.global_position.y > 24.5, "%.2f / %.2f" % [main.yard.lift.position.y, pl.body.global_position.y])
	check("and you stand on it all the way", worst < 0.20, "%.3f m" % worst)
	# push one off the roof
	main.yard.roof_dummy()
	await frames(hz / 2)
	for x: Dummy in Dummy.all:
		if x.roof:
			d = x
	Game.best.erase("drop")
	d.fling(1, Vector3(0, 1.5, 6.5))
	await frames(hz * 4)
	check("a push over the edge is a long way down", float(Game.best.get("drop", 0.0)) > 18.0 and d.middle().y < 1.0, "%.1f m" % float(Game.best.get("drop", 0.0)))
	check("and it breaks things", d.life <= 0.0)
	place(Vector3(0, 0.6, 14.5))


func t_machines() -> void:
	main.yard.clear()
	place(Vector3(0, 0.6, 14.5))
	var m: Machines = main.yard.machines
	Game.stats.clear()
	var d: Dummy = m._dummy(Vector3(19.0, 0.42, -8.0), Dummy.LIMP)
	await frames(hz)
	m._press_to = 1.0
	await frames(hz * 2)
	check("the press crushes", int(Game.stats.get("crushed", 0)) > 0 and d.bone[1] <= 0.0)
	m._press_to = 0.0
	await frames(hz * 3)
	check("and goes up again", m.head.position.y > 3.4)
	main.yard.clear()
	await m._rig_load()
	await frames(hz)
	check("the rig holds a dummy by its hands", m._rig.size() == 2 and m._rig_dummy.middle().y > 0.6, "%.2f m" % (m._rig_dummy.middle().y if is_instance_valid(m._rig_dummy) else -1.0))
	m.rig_lever.by = pl.paws[0]
	for i: int in hz * 5:
		m.rig_lever.value = 1.0
		m.rig_lever.by = null
		await get_tree().process_frame
		if int(Game.stats.get("rigged", 0)) > 0:
			break
	m.rig_lever.value = 0.0
	check("and pulls it apart", int(Game.stats.get("rigged", 0)) > 0, "span %.2f" % m._span)
	main.yard.clear()
	for i: int in 3:
		m._dummy(Vector3(21.2 + i * 0.95, 0.05, -24.6), Dummy.STAND, PI)
	await frames(hz / 2)
	m._pull = 1.0
	await frames(hz * 4)
	var high: float = m.ball.global_position.y
	m._pull = 0.0
	await frames(hz * 3)
	check("the wrecking ball swings and hits", high > 4.0 and int(Game.stats.get("wrecked", 0)) > 0, "drawn up to %.1f m" % high)
	main.yard.clear()
	m._cannon_load()
	await frames(hz / 2)
	Game.best.erase("throw")
	m._cannon_fire()
	await frames(hz * 5)
	check("the cannon shoots one far", float(Game.best.get("throw", 0.0)) > 20.0, "%.1f m" % float(Game.best.get("throw", 0.0)))
	main.yard.clear()
	m._cart_load()
	await frames(hz / 2)
	m._cart_on = true
	m._cart_v = 1.0
	await frames(hz * 5)
	check("the cart crashes with one on it", int(Game.stats.get("crash", 0)) > 0)
	await frames(hz * 5)
	check("and comes back", m.cart.position.z > 12.2, "%.1f" % m.cart.position.z)
	main.yard.clear()
	m.range_on = true
	place(Vector3(28.5, 0.6, 14.6))
	await frames(hz)
	var on: int = 0
	for t: Dummy in m._targets:
		on += int(t != null)
	check("targets ride on the range", on == 3, str(on))
	m.range_on = false
	for i: int in 3:
		m._drop_target(i)
	# bombs
	main.yard.clear()
	place(Vector3(0, 0.6, 14.5))
	d = await dummy(Vector3(0.3, 0, 8.0))
	var g: Gadget = Item.make("grenade") as Gadget
	main.yard.add_child(g)
	g.global_position = Vector3(0.0, 0.1, 8.3)
	g.armed = true
	g.fuse = 0.2
	await frames(hz)
	check("a grenade tears one apart", d.life <= 0.0 and not is_instance_valid(g))
	d = await dummy(Vector3(0.3, 0, 8.0))
	var c: Gadget = Item.make("charge") as Gadget
	main.yard.add_child(c)
	c.global_position = d.middle() + Vector3(0, 0, 0.17)
	c.left_alone()
	await frames(4)
	check("a charge sticks to a body", c._on != null)
	Item.set_off(pl.paws[0])
	await frames(hz)
	check("and goes off by hand", not is_instance_valid(c) and d.life <= 0.0)
	# nails
	main.yard.clear()
	await frames(2)
	d = Dummy.make(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.16, 12.2)), Dummy.LIMP)      # lying on its back
	main.yard.add_child(d)
	await frames(hz)
	place(Vector3(0, 0.6, 12.75))
	var n: Gun = give(1, "nailgun") as Gun
	await frames(4)
	aim_at(1, d.parts[1].global_position, Vector3(0.05, 0.80, -0.62))
	await frames(8)
	press(1, true, true)
	await frames(3)
	press(1, true, false)
	check("a nail pins a body to the ground", d.holders.size() == 1, "%s %d holds, %d marks, gun %s dummy %s dir %s" % [str(Sfx.log_.get("nail_body", 0)), d.holders.size(), d.look.marks, n.visual.global_position, d.parts[1].global_position, -n.visual.global_basis.z])
	press(1, false)
	await frames(2)
	n.queue_free()
	place(Vector3(0, 0.6, 14.5))
	# force tool
	d = await dummy(Vector3(0.0, 0, 10.0), Dummy.LIMP)
	var f: Force = give(1, "force") as Force
	await frames(4)
	aim_at(1, d.parts[1].global_position, Vector3(0.12, 0.45, -0.35))
	await frames(6)
	press(1, true, true)
	await frames(hz * 2)
	check("the force tool pulls one in", d.middle().distance_to(pl.head_pos()) < 2.6, "%.2f m" % d.middle().distance_to(pl.head_pos()))
	f.button(pl.paws[1])
	await frames(6)
	check("and shoots it away", d.parts[1].linear_velocity.length() > 8.0, "%.1f m/s" % d.parts[1].linear_velocity.length())
	press(1, false)
	await frames(2)
	f.queue_free()
	real(1, Vector3(0.28, 0.40, -0.10))


func t_saving() -> void:
	Game.saving = true
	Game.points = 345
	Game.unlocked = {"revolver": true}
	Game.nudge("jump", 1)
	Game.save_game()
	Game.points = 0
	Game.unlocked = {}
	Game.step["jump"] = 2
	Game.load_game()
	check("it saves and loads by itself", Game.points == 345 and Game.has("revolver") and int(Game.step["jump"]) == 3 and is_equal_approx(Game.t("jump"), 1.35))
	Game.nudge("jump", -1)
	Game.saving = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE))
	Game.free_all = false
	Game.unlocked = {}
	Game.points = 100
	var r: Item = item("revolver")
	check("a weapon has to be earned", r.locked() and not r._buy(pl.paws[1]))
	Game.points = 300
	check("with enough points you get it", r._buy(pl.paws[1]) and not r.locked() and Game.points == 50)
	Game.free_all = true
	# jobs
	var j: Jobs = main.yard.jobs
	j.now[0] = 0
	j.count[0] = 0
	var p0: int = Game.points
	for i: int in 3:
		Game.tell("shot", {"part": 2})
	check("a job brings points and makes room for a new one", Game.points >= p0 + 60 and j.now[0] != 0 and j.now.size() == 3)


## The board: every step really changes how you move, in the right direction, and nothing breaks at the ends.
func t_steps() -> void:
	var high: Dictionary = {}
	for k: String in ["jump", "gravity", "speed"]:
		for s: int in [0, 4]:
			Game.nudge(k, s - int(Game.step[k]))
			place(Vector3(0, 0.6, 14.5))
			real(0, Vector3(-0.25, 0.30, -0.15))
			real(1, Vector3(0.25, 0.30, -0.15))
			await frames(hz / 2)
			var top: float = 0.0
			if k == "speed":
				for i: int in 7:
					await stroke([Vector3(0.24, 0.20, -0.42), Vector3(0.24, -0.02, -0.30), Vector3(0.24, -0.04, 0.05), Vector3(0.24, 0.16, 0.22)], 0.16)
					top = maxf(top, Vector2(pl.velocity.x, pl.velocity.z).length())
					await stroke([Vector3(0.24, 0.16, 0.22), Vector3(0.24, 0.34, -0.10), Vector3(0.24, 0.20, -0.42)], 0.14)
			else:
				await stroke([Vector3(0.25, 0.30, -0.15), Vector3(0.25, -0.18, -0.15)], 0.16)
				await stroke([Vector3(0.25, -0.18, -0.15), Vector3(0.25, 0.0, -0.15)], 0.10)
				for i: int in hz * 2:
					top = maxf(top, feet())
					await get_tree().process_frame
			high[k + str(s)] = snappedf(top, 0.01)
		Game.nudge(k, 2 - int(Game.step[k]))
	check("jump: the highest step jumps higher than the lowest", high["jump4"] > high["jump0"] * 1.3, "%.2f / %.2f m" % [high["jump0"], high["jump4"]])
	check("gravity: the lowest step floats higher", high["gravity0"] > high["gravity4"] * 1.2, "%.2f / %.2f m" % [high["gravity0"], high["gravity4"]])
	check("speed: the highest step runs faster", high["speed4"] > high["speed0"] + 1.0 and high["speed4"] < 15.5, "%.1f / %.1f m/s" % [high["speed0"], high["speed4"]])
	check("and back in the middle it is his number again", is_equal_approx(Game.t("jump"), 1.15) and is_equal_approx(Game.t("gravity"), 8.5) and is_equal_approx(Game.t("max_speed"), 10.0))
	real(0, Vector3(-0.28, 0.40, -0.10))
	real(1, Vector3(0.28, 0.40, -0.10))


## If the headset cannot keep up, small things are given up, one step at a time.
func t_warm() -> void:
	var p0: int = Game.points
	var j0: Array[int] = main.yard.jobs.count.duplicate()
	var s0: int = int(Game.stats.get("tear", 0))
	var w: Warm = Warm.new()
	w.player = pl
	main.add_child(w)
	await frames(30)
	check("getting everything ready counts for nothing", Game.points == p0 and main.yard.jobs.count == j0 and int(Game.stats.get("tear", 0)) == s0 and not Game.asleep and not Sfx.quiet and not is_instance_valid(w))


func t_pace() -> void:
	var p: Pace = Pace.new()
	add_child(p)
	p.set_process(false)
	for i: int in hz * 20:
		p.feed(1.0 / hz)
	check("a steady picture rate changes nothing", Pace.cut == 0 and absf(Pace.now - hz) < 1.0, "%.1f" % Pace.now)
	for i: int in hz * 3:
		p.feed(1.0 / (hz * 0.8))
	check("a slow headset gives up small things first", Pace.cut == 1 and Pace.bits < 1.0 and Pace.low < hz * 0.9, "lowest %.1f" % Pace.low)
	for i: int in hz * 30:
		p.feed(1.0 / hz)
	check("and then leaves it alone", Pace.cut == 1)
	p.free()
	Pace.cut = 0
	Pace.bits = 1.0
	Pace.spare = 0


func t_organs() -> void:
	place(Vector3(0, 0.6, 14.5))
	var d: Dummy = await dummy(Vector3(0, 0, 12.0))
	var n0: int = Item.all.size()
	for i: int in 12:
		d.shot(1, d.parts[1].global_transform * Vector3(-0.02, 0.0, 0.09), d.parts[1].global_basis * Vector3(0, 0, 1) * -1.0, 1.0, 0.008, 0.5)
	await frames(6)
	check("enough holes in the chest let organs out", Item.all.size() > n0, "%d out, inside %s" % [Item.all.size() - n0, d.organs])
	d = await dummy(Vector3(0, 0, 12.0))
	n0 = Item.all.size()
	var up: Vector3 = d.parts[2].global_basis.y
	d.slice(Plane(up, up.dot(d.parts[2].global_position + up * 0.05)), [2])
	await frames(hz)
	var brain: Item = null
	for i: Item in Item.all:
		if i.id == "organ_brain":
			brain = i
	check("a cut through the skull frees the brain", brain != null)
	if brain != null:
		check("it lies on the ground", brain.global_position.y > 0.02 and brain.global_position.y < 0.4, "%.2f m" % brain.global_position.y)
		place(brain.global_position + Vector3(0, 0.6, 0.35))
		await frames(6)
		real(1, pl.origin.to_local(brain.global_position + Vector3(0, 0.03, 0)), Vector3(0, -0.5, -1))
		await frames(4)
		press(1, true)
		await frames(6)
		check("and can be picked up", brain.main == pl.paws[1])
		press(1, false)
	d = await dummy(Vector3(0, 0, 12.0))
	var n: Vector3 = Vector3(0.05, 1, 0).normalized()
	var made: Array[Dummy] = d.slice(Plane(n, n.dot(d.parts[1].global_position + Vector3(0, -0.03, 0))), [1])
	var left: int = 0
	for x: Dummy in [d] + made:
		for i: int in 5:
			left += int(x.organs[i])
	check("a cut chest shares its organs out", left >= 3 and left <= 5, "%d still inside" % left)
	real(1, Vector3(0.28, 0.40, -0.10))
