extends Node3D
## Simulated hands with every weapon: taking it, aiming, shooting, kick, empty magazines, reloading by hand, pumping, and what bullets do.

var main: Node3D
var pl: Player
var w: City
var c: Crowd
var bad: int = 0
const DT: float = 1.0 / 90.0


func ok(yes: bool, what: String) -> void:
	print("PASS  " if yes else "FAIL  ", what)
	if not yes:
		bad += 1


func ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Where a controller has to be, so that a gun in that hand points along dir with its handle at p.
func aim_pose(p: Vector3, dir: Vector3, left: bool) -> Transform3D:
	var b: Basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, Gun.AIM).inverse()
	return Transform3D(b, p - b * (Vector3(0.028 if left else -0.028, -0.034, -0.008) * Game.m))


func eye(x: float, y: float, z: float) -> Vector3:   # from your eyes, in your own metres
	return pl.head_pos() + Basis(Vector3.UP, pl.cam.global_rotation.y) * Vector3(x, y, -z) * Game.m


func press(h: Hand, what: String, on: bool) -> void:
	if what == "grip":
		h.grip_edge = on and not h.grip
		h.grip = on
	else:
		h.trigger_edge = on and not h.trigger
		h.trigger = on


func glide(h: Hand, to: Vector3, n: int = 14) -> void:
	var a: Vector3 = h.ctrl.global_position
	for i: int in n:
		h.ctrl.global_position = a.lerp(to, float(i + 1) / n)
		await get_tree().physics_frame


## A gun in the right hand, held out in front.
func take(what: String) -> Gun:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if n is Gun:
			(n as Gun).leave()
			n.queue_free()
	for h: Hand in pl.hands:
		press(h, "grip", false)
		press(h, "trigger", false)
	await ticks(2)
	var g: Gun = Gear.make(what) as Gun
	g.player = pl
	w.add_child(g)
	g.freeze = true
	g.global_position = eye(0.18, -0.25, 0.45)
	var h: Hand = pl.hands[1]
	pl.hands[0].ctrl.global_transform = Transform3D(Basis.IDENTITY, eye(-0.35, -0.5, 0.1))
	h.ctrl.global_transform = aim_pose(eye(0.18, -0.25, 0.42), Vector3(1, 0, 0), false)
	await ticks(8)
	press(h, "grip", true)
	await ticks(24)
	return g


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	Game.resize()
	Game.gear_saved = [{"k": "duffel", "s": "back"}]
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	c = w.crowd
	c.on = false
	c._filled = true
	pl.scripted = true
	pl.start_at(Vector3(-46, 0.66, -9.9), -PI * 0.5)   # looking east along the pavement
	while not c.ways.ready_yet():
		await get_tree().process_frame
	for p: Person in c.people.duplicate():
		c.remove(p)
	await ticks(60)
	seed(2)
	var r: Hand = pl.hands[1]
	var l: Hand = pl.hands[0]
	# --- the pistol
	var g: Gun = await take("pistol")
	ok(r.gear == g and (-g.global_basis.z).angle_to(Vector3(1, 0, 0)) < 0.03, "a grabbed pistol points where your hand points (%.1f degrees off)" % rad_to_deg((-g.global_basis.z).angle_to(Vector3(1, 0, 0))))
	press(r, "trigger", true)
	var top: float = 0.0
	var slid: float = 0.0
	for i: int in 45:
		await get_tree().physics_frame
		top = maxf(top, -g.global_basis.z.y)
		slid = maxf(slid, g.back)
	ok(g.fired == 1 and g.rounds == 11, "one pull, one shot, also when you keep the trigger down")
	ok(top > 0.15 and top < 0.45 and absf(g.global_basis.z.y) < 0.03, "it kicks up %.0f degrees and comes back down" % rad_to_deg(asin(top)))
	ok(slid > 0.6 and g.back < 0.05, "the slide jumps back and forward")
	# two hands steady it
	await glide(l, l.ctrl.global_position + (r.palm() + Vector3(0.0, -0.02, -0.03) - l.palm()))
	press(l, "grip", true)
	await ticks(4)
	press(r, "trigger", false)
	await ticks(2)
	press(r, "trigger", true)
	var top2: float = 0.0
	for i: int in 40:
		await get_tree().physics_frame
		top2 = maxf(top2, -g.global_basis.z.y)
	ok(g.fore == l and top2 < top * 0.65, "with the second hand around it, it kicks up only %.0f" % rad_to_deg(asin(top2)))
	press(l, "grip", false)
	# until it is empty
	for i: int in 14:
		press(r, "trigger", false)
		await ticks(3)
		press(r, "trigger", true)
		await ticks(14)
	press(r, "trigger", false)
	await ticks(4)
	ok(g.fired == 13 and g.open and g.back > 0.95 and not g.loaded, "13 shots (12 and one in the barrel), then the slide stays open")
	r.release()
	await ticks(3)
	var mags: int = 0
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if (n as Loose).id == "mag_pistol" and (n as Loose).rounds == 0:
			mags += 1
	ok(not g.has_mag and mags == 1, "B drops the empty magazine")
	await glide(l, l.ctrl.global_position + (g.pouch_at() - l.palm()))
	press(l, "grip", true)
	await ticks(3)
	ok(l.held != null and l.held.id == "mag_pistol" and l.held.rounds == 12, "the pouch on your belt gives you a full one")
	await glide(l, l.ctrl.global_position + (g.spot(Gun.v3(g.parts["mag"])) - l.palm()), 25)
	await ticks(3)
	ok(g.has_mag and g.rounds == 12 and l.held == null, "it clicks into the handle")
	press(l, "grip", false)
	await ticks(3)
	await glide(l, l.ctrl.global_position + (g.spot(Gun.v3(g.parts["rack"]) + Vector3(0, 0, g.back * 0.04)) - l.palm()))
	press(l, "grip", true)
	await ticks(3)
	var pulls: bool = g.rack == l
	await glide(l, l.ctrl.global_position + Vector3(-0.05, 0, 0) * Game.m, 8)
	press(l, "grip", false)
	await ticks(10)
	ok(pulls and g.loaded and not g.open and g.rounds == 11 and g.back < 0.05, "pull the slide back and let go: loaded again")
	# --- bullets go where the sights point
	var worst: float = 0.0
	for i: int in 12:
		r.ctrl.global_transform = aim_pose(eye(0.05, -0.12, 0.5), Vector3(1, randf_range(-0.1, 0.2), randf_range(-0.3, 0.3)).normalized(), false)
		await ticks(20)
		var eyes: Vector3 = g.spot(Vector3(0, 0.0955, 0.0))
		var goal: Vector3 = eyes - g.global_basis.z.normalized() * 16.0
		var from: Vector3 = g.spot(Gun.v3(g.parts["muzzle"]))
		worst = maxf(worst, Geometry3D.get_closest_point_to_segment_uncapped(goal, from, from + g.aim()).distance_to(goal))
	ok(worst < 0.03, "bullets hit where the sights point: %.0f mm off at 16 m" % (worst * 1000.0))
	var p: Person = _somebody(Vector3(-36, 0.08, -9.9))
	await ticks(20)
	var gz: Vector3 = eye(0.05, -0.12, 0.5)
	r.ctrl.global_transform = aim_pose(gz, (p.chest() - gz).normalized(), false)
	await ticks(25)
	ok(p.state == Person.HANDS or p.state == Person.FLEE or p.pos.distance_to(pl.head_pos()) > 9.0, "somebody you aim at puts their hands up or runs (%s)" % p.act)
	r.ctrl.global_transform = aim_pose(gz, (p.chest() - gz).normalized(), false)
	await ticks(14)
	press(r, "trigger", true)
	await ticks(4)
	ok(p.health < 70.0 and p.doll != null, "a hit knocks them over (health %.0f)" % p.health)
	press(r, "trigger", false)
	c.remove(p)
	# --- everybody hears it
	var crowd: Array[Person] = []
	for i: int in 6:
		crowd.append(_somebody(Vector3(-40 + i * 2.0, 0.08, -9.4)))
	await ticks(10)
	r.ctrl.global_transform = aim_pose(gz, Vector3(0.7, 0.7, 0), false)
	await ticks(12)
	press(r, "trigger", true)
	await ticks(60)
	var scared: int = 0
	for q: Person in crowd:
		if q.state in [Person.FLEE, Person.COWER, Person.FILM, Person.HANDS, Person.CALL]:
			scared += 1
	ok(scared == 6, "a shot scares everybody around (%d of 6)" % scared)
	for q: Person in crowd:
		c.remove(q)
	# --- the SMG
	g = await take("smg")
	press(r, "trigger", true)
	await ticks(45)
	press(r, "trigger", false)
	var burst: int = g.fired
	await ticks(20)
	ok(burst >= 6 and burst <= 8 and g.fired == burst, "the SMG keeps firing while you hold the trigger: %d in half a second" % burst)
	# --- the rifle, along the line between both hands
	g = await take("rifle")
	await glide(l, l.ctrl.global_position + (g.spot(Gun.v3(g.parts["fore"])) - l.palm()))
	press(l, "grip", true)
	await ticks(3)
	await glide(l, l.ctrl.global_position + Vector3(0, 0.10, -0.05), 20)
	await ticks(30)
	var line: Vector3 = (g._fist(l) - g.global_position).normalized()
	var on_gun: Vector3 = (g.spot(Gun.v3(g.parts["fore"])) - g.global_position).normalized()
	ok(g.fore == l and line.angle_to(on_gun) < 0.02 and -g.global_basis.z.y > 0.15, "a rifle points along the line between your hands (%.1f degrees off)" % rad_to_deg(line.angle_to(on_gun)))
	press(r, "trigger", true)
	await ticks(30)
	press(r, "trigger", false)
	ok(g.fired >= 3, "and fires: %d" % g.fired)
	press(l, "grip", false)
	# --- the shotgun
	g = await take("shotgun")
	press(r, "trigger", true)
	await ticks(6)
	press(r, "trigger", false)
	await ticks(20)
	press(r, "trigger", true)
	await ticks(6)
	press(r, "trigger", false)
	ok(g.fired == 1 and not g.loaded, "the shotgun needs a pump after every shot")
	await glide(l, l.ctrl.global_position + (g.spot(Gun.v3(g.parts["fore"])) - l.palm()))
	press(l, "grip", true)
	await ticks(3)
	var way: Vector3 = Vector3(0.10, 0, 0) * Game.m
	await glide(l, l.ctrl.global_position - way, 12)
	await glide(l, l.ctrl.global_position + way, 12)
	await ticks(3)
	ok(g.loaded and g.rounds == 5, "pump back and forward: loaded (%d left)" % g.rounds)
	press(r, "trigger", true)
	await ticks(6)
	press(r, "trigger", false)
	press(l, "grip", false)
	await ticks(20)
	await glide(l, l.ctrl.global_position + (g.pouch_at() - l.palm()))
	press(l, "grip", true)
	await ticks(3)
	await glide(l, l.ctrl.global_position + (g.spot(Gun.v3(g.parts["mag"])) - l.palm()), 25)
	await ticks(3)
	ok(g.fired == 2 and g.rounds == 6, "a shell from the pouch goes in from below (%d)" % g.rounds)
	press(l, "grip", false)
	# --- the taser
	g = await take("taser")
	p = _somebody(Vector3(-43.4, 0.08, -9.9))
	gz = eye(0.05, -0.12, 0.5)
	r.ctrl.global_transform = aim_pose(gz, (p.chest() - gz).normalized(), false)
	await ticks(20)
	r.ctrl.global_transform = aim_pose(gz, (p.chest() - gz).normalized(), false)
	await ticks(10)
	press(r, "trigger", true)
	await ticks(8)
	press(r, "trigger", false)
	ok(p.doll != null and p.doll.limp > 1.0 and p.health > 99.0, "the taser drops somebody close by without hurting them")
	c.remove(p)
	# --- the bat
	g = await take("bat")
	p = _somebody(Vector3(-45.3, 0.08, -9.9))
	await ticks(5)
	for i: int in 40:   # draw it back first
		r.ctrl.global_transform = aim_pose(eye(0.1, -0.15, 0.40), Vector3(1, 0, 0).rotated(Vector3.UP, 1.3 * minf(1.0, i / 25.0)), false)
		await get_tree().physics_frame
	for i: int in 16:
		var a: float = lerpf(-1.3, 1.1, i / 15.0)
		r.ctrl.global_transform = aim_pose(eye(0.1, -0.15, 0.40), Vector3(cos(a), 0.0, sin(a)), false)
		await get_tree().physics_frame
	await ticks(3)
	ok(p.doll != null and p.health < 90.0, "a swing with the bat knocks somebody over (health %.0f)" % p.health)
	print("RESULT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit()


func _somebody(at: Vector3) -> Person:
	var p: Person = c.add(Person.new(c, Looks.someone("street"), at, PI * 0.5))
	p.state = Person.SPOT
	p.stay = 60.0
	p.brave = 0.3
	p.play("idle", 0.0)
	return p
