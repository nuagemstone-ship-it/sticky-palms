extends Node3D
## Simulated hands among people: do they walk about, sit and chat, fall over when shoved, get up, run away, and can you drag and throw them?

var main: Node3D
var pl: Player
var w: City
var c: Crowd
var bad: int = 0
var dt: float = 1.0 / 90.0


func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		bad += 1


func ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func hands_at(l: Vector3, r: Vector3) -> void:
	pl.hands[0].ctrl.global_position = l
	pl.hands[1].ctrl.global_position = r


func rest_hands() -> void:
	var b: Basis = Basis(Vector3.UP, pl.yaw)
	hands_at(pl.head_pos() + b * Vector3(-0.22, -0.30, -0.2), pl.head_pos() + b * Vector3(0.22, -0.30, -0.2))


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.tune = Game.MOLEHAUL.duplicate()   # measured in the city's own metres; tests/size.gd tries the other sizes
	Game.resize()
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 3)
	Game.gear_saved = [{"k": "duffel", "s": "back"}]
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	c = w.crowd
	pl.scripted = true
	pl.start_at(Vector3(-26, 0.66, -9.9), 0.0)
	rest_hands()
	var t0: int = Time.get_ticks_msec()
	while (not c.ways.ready_yet() or c.people.size() < 15) and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	check(c.people.size() >= 15, "people show up: %d" % c.people.size())
	# --- a minute in the city
	var walked: Dictionary = {}
	var jump: float = 0.0
	var deep: int = 0
	var seen: Dictionary = {}
	var last: Dictionary = {}
	var begin: Dictionary = {}
	var busy: float = 0.0
	for i: int in 90 * 60:
		await get_tree().physics_frame
		if i % 9 != 0:
			continue
		busy = maxf(busy, Performance.get_monitor(Performance.TIME_PROCESS))
		for p: Person in c.people:
			seen[p.act] = int(seen.get(p.act, 0)) + 1
			if last.has(p) and p.doll == null and p.seat < 0 and p.gone_t == 0.0:
				jump = maxf(jump, (last[p] as Vector3).distance_to(p.pos))
			last[p] = p.pos
			if not begin.has(p):
				begin[p] = p.pos
			walked[p] = maxf(float(walked.get(p, 0.0)), (begin[p] as Vector3).distance_to(p.pos))
			if i % 45 == 0 and p.doll == null and p.seat < 0 and w.inside_solid(p.pos + Vector3.UP * 0.6):
				deep += 1
				print("      inside something: ", p.pos.snappedf(0.01), " ", p.act, " state ", p.state, " fixed ", p.fixed, " speed ", snappedf(p.speed, 0.01), " way ", p.way.size(), "/", p.step)
	var far: int = 0
	for p: Person in walked.keys():
		if float(walked[p]) > 8.0:
			far += 1
	print("      seen: ", seen)
	check(far >= 6, "%d people walked more than 8 metres" % far)
	check(jump < 0.55, "nobody jumps about (most in a tenth of a second: %.2f m)" % jump)
	check(deep < 6, "nobody walks through walls (%d times inside something)" % deep)
	# --- shove somebody over
	c.on = false
	for p: Person in c.people.duplicate():
		c.remove(p)
	c._filled = true
	var a: Person = _somebody(Vector3(-26, 0.08, -10.7))
	await ticks(20)
	await _swing(1, a.chest() + Vector3(0, 0.05, 0.55), a.chest() + Vector3(0, 0.05, -0.1), 6.0)
	await ticks(3)
	check(a.doll != null, "a hard shove knocks somebody over")
	rest_hands()
	var most: float = 0.0
	var up: int = -1
	for i: int in 90 * 14:
		await get_tree().physics_frame
		if a.doll != null:
			most = maxf(most, _gap(a.doll))
		elif up < 0:
			up = i
		if up > 0 and a.state == Person.FLEE:
			break
	check(most < 0.09, "the body stays together (widest gap in a joint %.3f m)" % most)
	check(up > 0, "and they get up again after %.1f seconds" % (up / 90.0))
	await ticks(220)
	check(a.id < 0 or a.pos.distance_to(pl.head_pos()) > 2.5 or a.state in [Person.ANGRY, Person.FIGHT, Person.COWER, Person.CALL], "then they run, or get angry (%s, %.1f m away)" % [a.act, a.pos.distance_to(pl.head_pos())])
	# --- grab, drag and throw
	for p: Person in c.people.duplicate():
		c.remove(p)
	a = _somebody(Vector3(-26, 0.08, -10.55))
	await ticks(20)
	var h: Hand = pl.hands[1]
	var arm: Vector3 = c.folk.joint(a.id, 7)
	await _glide(1, arm + Vector3(0.05, 0.02, 0.24), 0.9)
	await _glide(1, arm + Vector3(0.05, 0.0, 0.10), 0.3)
	h.grip = true
	h.grip_edge = true
	await ticks(2)
	check(h.doll != null and a.doll != null, "grip next to an arm holds on to it")
	var pull: Vector3 = h.ctrl.global_position
	for i: int in 90:
		h.ctrl.global_position = pull.lerp(pl.head_pos() + Vector3(0.45, -0.15, 0.25), i / 89.0)
		await get_tree().physics_frame
	check(h.doll != null and a.doll != null and a.doll.nearest(h.palm())[1] < 0.10, "you can drag them along (hand %.2f m from them)" % (a.doll.nearest(h.palm())[1] if a.doll != null else 9.0))
	var start: Vector3 = a.pos
	for i: int in 14:
		h.ctrl.global_position += Vector3(0.0, 0.035, -0.085)
		await get_tree().physics_frame
	h.grip = false
	await ticks(3)
	rest_hands()
	await ticks(110)
	check(h.doll == null and a.pos.distance_to(start) > 1.0, "and throw them (%.1f m)" % a.pos.distance_to(start))
	# --- something thrown at somebody
	for p: Person in c.people.duplicate():
		c.remove(p)
	a = _somebody(Vector3(-26, 0.08, -13.0) if false else Vector3(-23.6, 0.08, -9.9))
	await ticks(10)
	var bag: Gear = Game.worn
	bag.leave()
	bag.state = Gear.LOOSE
	bag._apply()
	bag.global_position = Vector3(-25.2, 0.75, -9.9)
	bag.linear_velocity = Vector3(8.0, 0.8, 0)
	await ticks(40)
	check(a.doll != null, "a thrown bag knocks somebody over")
	# --- eight at once, all come to rest
	for p: Person in c.people.duplicate():
		c.remove(p)
	var many: Array[Person] = []
	for i: int in 8:
		many.append(_somebody(Vector3(-29 + i * 0.7, 0.08, -10.4 + 0.5 * (i % 2))))
	await ticks(5)
	for p: Person in many:
		p.brave = 0.0
		c.knock(p, Vector3(randf_range(-4, 4), 3.0, randf_range(-3, 3)), 1.0, "hit")
	var t1: int = Time.get_ticks_usec()
	var high: float = 0.0
	for i: int in 90:
		await get_tree().physics_frame
		for p: Person in many:
			if p.doll != null:
				high = maxf(high, p.doll.middle().y)
	print("      a second with eight floppy bodies takes %.0f ms here" % ((Time.get_ticks_usec() - t1) / 1000.0))
	await ticks(90 * 9)
	check(high < 3.0, "nobody is catapulted into the sky (highest %.1f m)" % high)
	var still: int = 0
	var lost: int = 0
	for p: Person in many:
		if p.id < 0 or p.pos.y < -0.5:
			print("      lost: ", p.id, " ", p.state, " ", p.pos)
		if p.id >= 0 and p.doll != null:
			still += 1
		if p.id < 0 or p.pos.y < -0.5:
			lost += 1
	check(still <= 1 and lost == 0, "eight people down at once: all get up again (%d still down, %d lost)" % [still, lost])
	print("RESULT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit()


func _somebody(at: Vector3) -> Person:
	var p: Person = c.add(Person.new(c, Looks.someone("street"), at, 0.0))
	p.state = Person.SPOT
	p.stay = 60.0
	p.brave = 0.3
	p.play("idle", 0.0)
	return p


## Moves a hand gently, like reaching for something.
func _glide(k: int, to: Vector3, v: float) -> void:
	var h: Hand = pl.hands[k]
	var a: Vector3 = h.ctrl.global_position
	var n: int = maxi(2, int(a.distance_to(to) / (v * dt)))
	for i: int in n:
		h.ctrl.global_position = a.lerp(to, float(i + 1) / n)
		await get_tree().physics_frame


func _swing(k: int, a: Vector3, b: Vector3, v: float) -> void:
	var h: Hand = pl.hands[k]
	await _glide(k, a, 1.2)
	await ticks(6)
	var n: int = maxi(2, int(a.distance_to(b) / (v * dt)))
	for i: int in n:
		h.ctrl.global_position = a.lerp(b, float(i + 1) / n)
		await get_tree().physics_frame


## Widest opening in any joint of a floppy body.
func _gap(d: Doll) -> float:
	var g: float = 0.0
	for i: int in Doll.PIECES.size():
		var to: int = Doll.PIECES[i][5]
		if to >= 0:
			var j: Vector3 = c.folk.joints[int(Doll.PIECES[i][0])]
			g = maxf(g, (d.parts[i].global_transform * (j - d.mids[i])).distance_to(d.parts[to].global_transform * (j - d.mids[to])))
	return g
