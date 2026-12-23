extends Node3D
## Simulated hands rob the corner store: scare the clerk, take the money out of the till, put it in the bag, sell it.
## Then the cops: they come, they look for you, they lose you when you change clothes and hide, and if they catch you, you wake up in the cell.

var main: Node3D
var pl: Player
var w: City
var c: Crowd
var law: Law
var st: Store
var bad: int = 0
var last_why: int = -1
const DT: float = 1.0 / 90.0


func ok(yes: bool, what: String) -> void:
	print("PASS  " if yes else "FAIL  ", what)
	if not yes:
		bad += 1


func ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func press(h: Hand, what: String, on: bool) -> void:
	if what == "grip":
		h.grip_edge = on and not h.grip
		h.grip = on
	else:
		h.trigger_edge = on and not h.trigger
		h.trigger = on


func eye(x: float, y: float, z: float) -> Vector3:   # from your eyes, in your own metres
	return pl.head_pos() + Basis(Vector3.UP, pl.cam.global_rotation.y) * Vector3(x, y, -z) * Game.m


func aim_pose(p: Vector3, dir: Vector3, left: bool) -> Transform3D:
	var b: Basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, Gun.AIM).inverse()
	return Transform3D(b, p - b * (Vector3(0.028 if left else -0.028, -0.034, -0.008) * Game.m))


func rest() -> void:
	for i: int in 2:
		press(pl.hands[i], "grip", false)
		press(pl.hands[i], "trigger", false)
		pl.hands[i].ctrl.global_transform = Transform3D(Basis(Vector3.UP, pl.cam.global_rotation.y), eye(-0.24 if i == 0 else 0.24, -0.34, 0.25))


func put(p: Vector3, facing: Vector3) -> void:
	pl._put(p)
	pl.cam.look_at(pl.cam.global_position + facing)
	pl.yaw = pl.cam.global_rotation.y
	rest()
	await ticks(6)


func glide(h: Hand, to: Vector3, n: int = 14) -> void:
	var a: Vector3 = h.ctrl.global_position
	for i: int in n:
		h.ctrl.global_position = a.lerp(to, float(i + 1) / n)
		await get_tree().physics_frame


## A weapon in the right hand.
func arm(what: String) -> Gun:
	var g: Gun = Gear.make(what) as Gun
	g.player = pl
	w.add_child(g)
	g.freeze = true
	g.global_position = eye(0.18, -0.22, 0.42)
	pl.hands[1].ctrl.global_transform = aim_pose(eye(0.18, -0.22, 0.40), -pl.cam.global_basis.z, false)
	await ticks(8)
	press(pl.hands[1], "grip", true)
	await ticks(14)
	return g


func disarm() -> void:
	press(pl.hands[1], "grip", false)
	await ticks(3)
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if n is Gun and not n.has_meta("peg"):
			(n as Gun).leave()
			n.queue_free()
	await ticks(2)


func bag() -> Gear:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).kind == "bag":
			return n
	return null


## Takes something with the left hand and drops it over the shoulder into the bag on the back.
func steal(l: Loose) -> bool:
	var h: Hand = pl.hands[0]
	var had: int = bag().count()
	var back: Vector3 = (pl.head_pos() - l.global_position) * Vector3(1, 0, 1)
	back = back.normalized()
	await glide(h, h.ctrl.global_position + (l.global_position + back * 0.22 + Vector3.UP * 0.04 - h.palm()), 14)
	await glide(h, h.ctrl.global_position + (l.global_position + back * 0.05 + Vector3.UP * 0.02 - h.palm()), 10)
	await ticks(3)
	press(h, "grip", true)
	await ticks(3)
	var got: bool = h.held == l
	if OS.has_environment("DBG"):
		print("   ", l.id, " at ", l.global_position.snappedf(0.01), " palm ", h.palm().snappedf(0.01), " ", snappedf(h.palm().distance_to(l.global_position), 0.001), " state ", h.state, " holds ", h.held.id if h.held != null else "nothing", " gear ", h.gear, " worn ", Game.worn, " behind ", pl.is_behind(h.pos))
	await glide(h, eye(-0.24, 0.02, 0.15), 12)
	await glide(h, eye(-0.16, -0.06, -0.24), 14)
	await ticks(3)
	press(h, "grip", false)
	await ticks(4)
	await glide(h, eye(-0.24, 0.02, 0.15), 8)
	return got and bag().count() > had


## Runs along the street with both hands towards a point, for so many seconds. Gives back how far it got.
func run(goal: Vector3, secs: float) -> float:
	var from: Vector3 = pl.head_pos()
	press(pl.hands[0], "grip", false)
	for k: int in int(secs * 90.0):
		var to: Vector3 = goal - pl.head_pos()
		to.y = 0.0
		if to.length() < 0.8:
			break
		pl.cam.look_at(pl.cam.global_position + to)
		var t: float = k * DT * 2.1
		for h: int in 2:
			var u: float = fposmod(t + 0.5 * h, 1.0)
			var side: float = -0.20 if h == 0 else 0.20
			var a: Vector3 = Vector3(side, -0.80 - 0.06 * sin(u / 0.45 * PI), lerpf(0.42, -0.32, u / 0.45)) if u < 0.45 else Vector3(side, -0.80 + 0.34 * sin((u - 0.45) / 0.55 * PI), lerpf(-0.32, 0.42, smoothstep(0.0, 1.0, (u - 0.45) / 0.55)))
			pl.hands[h].ctrl.global_position = eye(a.x, a.y, a.z)
		await get_tree().physics_frame
	return Vector2(pl.head_pos().x - from.x, pl.head_pos().z - from.z).length()


func until(f: Callable, secs: float) -> float:
	for i: int in int(secs * 90.0):
		if f.call():
			return i * DT
		await get_tree().physics_frame
	return -1.0


func nobody() -> void:
	for p: Person in c.people.duplicate():
		if not p.fixed:
			c.remove(p)
	law.cops.clear()


func calm() -> void:
	law.forget()
	nobody()
	Game.health = 100.0
	await ticks(3)


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	Game.resize()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	c = w.crowd
	law = w.law
	st = w.rooms["corner"]
	c.on = false
	pl.scripted = true
	pl.moved.connect(func(why: int) -> void: last_why = why)
	pl.start_at(Vector3(-15.3, 0.62, -9.6), 0.0)
	while not c.ways.ready_yet():
		await get_tree().process_frame
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 6)
	nobody()
	await ticks(60)
	for step: String in OS.get_environment("ONLY").split(",") if OS.has_environment("ONLY") else ["weapons", "quiet", "robbery", "selling", "arrest", "breakout", "getaway", "disguise", "hideout", "lostbag", "died", "night"]:
		print("--- ", step)
		await call(step)
	print("RESULT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit()


## The board in the hideout.
func weapons() -> void:
	await put(Vector3(-110.9, 0.62, -15.55), Vector3(0, 0, -1))
	await ticks(40)
	var g: Gun = null
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if n.has_meta("peg") and (n as Gear).id == "pistol":
			g = n
	ok(g != null and get_tree().get_nodes_in_group("gear").filter(func(n: Node) -> bool: return n.has_meta("peg")).size() == 6, "six weapons hang on the board in the hideout")
	var h: Hand = pl.hands[1]
	await glide(h, h.ctrl.global_position + (g.global_position - h.palm()), 20)
	h.ctrl.global_position += g.global_position - h.palm()
	await ticks(4)
	press(h, "grip", true)
	await ticks(8)
	ok(h.gear == g and not g.has_meta("peg"), "you can take the pistol off its hook (it hangs %.2f of your metres high)" % ((g.global_position.y - 0.08) / Game.m))
	ok((Game.facts["taken"] as Array).has("pistol") and Game.to_dict()["gear"].size() == 2, "only what you took is yours")
	disarm()
	await ticks(4)


## Nobody sees it: nothing happens.
func quiet() -> void:
	await calm()
	await put(Vector3(-60, 0.62, -28.4), Vector3(1, 0, 0))
	var g: Gun = await arm("pistol")
	g.use_start()
	await ticks(90 * 8)
	ok(g.fired == 1 and Game.stars == 0, "a shot in an empty alley: no witness, no stars")
	for i: int in 4:
		c.add(Person.new(c, Looks.someone("street"), Vector3(-54 + i * 0.9, 0.08, -28.8 + 0.4 * i), PI * 0.5))
	await ticks(10)
	g.use_end()
	await ticks(4)
	g.use_start()
	var t: float = await until(func() -> bool: return Game.stars > 0, 60.0)
	ok(t > 2.0 and law.phase == Law.REPORTED, "somebody saw the next one, ran and phoned: %d hollow star(s) after %.0f seconds" % [Game.stars, t])
	await disarm()
	await calm()


func robbery() -> void:
	await calm()
	await put(Vector3(-15.3, 0.62, -13.0), Vector3(-1, 0, -0.4))
	await ticks(60)
	ok(st.near and st.clerk != null and st.clerk.act in ["behind", "wave"], "a clerk stands behind the counter (%s)" % (st.clerk.act if st.clerk != null else "nobody"))
	# a snack from the shelf, while the clerk watches
	var snack: Loose = null
	for l: Loose in st.items:
		if l.has_meta("shelf") and l.global_position.distance_to(Vector3(-15.1, 0.5, -14.0)) < 0.7 and l.global_position.x < -14.9:
			snack = l
	await put(Vector3(-15.45, 0.62, snack.global_position.z), Vector3(1, 0, 0))
	var what: String = snack.id
	ok(await steal(snack), "a hand takes %s off the shelf and drops it over the shoulder into the bag" % what)
	ok(st.stolen > 0 and Game.stars == 0, "nobody calls the police while you are still inside")
	# round the counter, pistol out
	await put(Vector3(-19.0, 0.62, -15.5), (st.clerk.chest() - pl.head_pos()) * Vector3(1, 0, 1))
	var g: Gun = await arm("pistol")
	var h: Hand = pl.hands[1]
	for i: int in 90 * 4:
		var at: Vector3 = eye(0.16, -0.16, 0.42)
		h.ctrl.global_transform = aim_pose(at, (st.clerk.chest() - at).normalized(), false)
		await get_tree().physics_frame
		if st.opened and i > 200:
			break
	ok(st.opened and st.clerk.state in [Person.HANDS, Person.COWER], "a pistol makes the clerk open the till (%s)" % st.clerk.act)
	ok(Game.stars == 0, "and nobody has been called yet")
	await ticks(30)
	var cash: Array[Loose] = []
	for l: Loose in st.items:
		if l.has_meta("till"):
			cash.append(l)
	ok(cash.size() == 6 and cash[0].visible, "six bundles and rolls in the drawer")
	await put(Vector3(-18.78, 0.62, -14.75), Vector3(1, 0, 0.45))
	h.ctrl.global_transform = aim_pose(eye(0.2, -0.3, 0.3), Vector3(0, 0, -1), false)
	await ticks(4)
	var n: int = 0
	for l: Loose in cash:
		if await steal(l):
			n += 1
	ok(n == 6, "all of it goes into the bag by hand (%d of 6), worth $%d" % [n, bag().worth()])
	var t: float = await until(func() -> bool: return st.ringing > 0.0, 12.0)
	ok(t >= 0.0, "the clerk ducks and hits the alarm when you look away")
	t = await until(func() -> bool: return Game.stars > 0, 8.0)
	ok(t >= 0.0 and Game.stars == 2 and law.phase == Law.REPORTED, "the alarm brings %d stars, hollow: they don't know who it was" % Game.stars)
	# out of the door and away
	await disarm()
	await put(Vector3(-15.3, 0.62, -13.2), Vector3(0, 0, 1))
	var far: float = await run(Vector3(-15.3, 0.6, -9.6), 4.0)
	ok(pl.head_pos().z > -11.0, "and you run out of the open door (%.1f m)" % far)


## What you stole becomes money in the hideout, but not with stars.
func selling() -> void:
	var worth: int = bag().worth()
	await put(Vector3(-114.45, 0.62, -14.85), Vector3(0, 0, -1))
	var b: Gear = bag()
	var h: Hand = pl.hands[1]
	Game.cash = 0
	# reach over the shoulder for it
	await glide(h, eye(0.12, -0.10, -0.26), 14)
	await ticks(3)
	press(h, "grip", true)
	await ticks(4)
	ok(h.gear == b, "a hand over the shoulder takes the bag off")
	var over: Vector3 = Vector3(-114.45, 0.92, -15.62)
	await glide(h, over, 24)
	Game.stars = maxi(Game.stars, 1)
	for i: int in 90 * 5:   # turn it over
		h.ctrl.global_position = over
		h.ctrl.global_basis = Basis(Vector3(0, 0, 1), minf(PI, i * 0.05)) * Basis(Vector3.UP, 0.0)
		await get_tree().physics_frame
	ok(b.count() == 0 and Game.cash == 0, "with stars the box pays nothing")
	law.forget()
	var t: float = await until(func() -> bool: return Game.cash >= worth, 6.0)
	ok(t >= 0.0 and Game.cash == worth, "without them you get $%d for it" % Game.cash)
	press(h, "grip", false)
	await ticks(5)
	b.leave()
	b.player = pl
	b.to_back()


func arrest() -> void:
	await calm()
	await put(Vector3(-15.3, 0.62, -13.6), Vector3(0, 0, 1))
	bag().put_in("cash", 3)
	Game.cash = 500
	var g: Gun = await arm("pistol")
	law.report("robbery", Vector3(-18.0, 0.6, -14.3), false)
	var t: float = await until(func() -> bool: return law.cops.size() >= 2, 14.0)
	ok(t >= 0.0, "officers come (%d after %.0f seconds), from where you can't see them: %.0f m away" % [law.cops.size(), t, law.cops[0].pos.distance_to(pl.head_pos()) if not law.cops.is_empty() else 0.0])
	last_why = -1
	t = await until(func() -> bool: return law.phase == Law.SEEN, 40.0)
	ok(t >= 0.0, "they find you in the store after %.0f seconds: white stars" % t)
	t = await until(func() -> bool: return last_why == Player.Why.CAUGHT, 30.0)
	ok(t >= 0.0, "you stand still and are arrested %.0f seconds later" % t)
	await ticks(60)
	var s: Station = w.rooms["police"]
	ok(pl.head_pos().distance_to(s.cell_at()) < 0.6 and Game.stars == 0, "you wake up in the cell, stars gone (%.2f m from the middle)" % pl.head_pos().distance_to(s.cell_at()))
	ok(bag().count() == 0, "what you carried is gone")
	ok(g.state == Gear.LOOSE and g.global_position.distance_to(Vector3(14.7, 0.8, -60)) < 2.0, "your pistol lies on the desk of the station")
	ok(s.jailed() and s.open < 0.05, "the door is locked")
	# out through the bars?
	await run(Vector3(3.65, 0.6, -66.4), 2.5)
	ok(pl.head_pos().z < -68.0, "you can't push through it (%.1f)" % pl.head_pos().z)
	var had: int = Game.cash
	s._pay.pressed.emit()
	await ticks(90)
	ok(Game.cash == had - 200 and not s.jailed() and s.open > 0.9, "$200 opens it")
	await put(Vector3(3.65, 0.62, -69.6), Vector3(0, 0, 1))
	await run(Vector3(3.65, 0.6, -66.4), 3.0)
	ok(pl.head_pos().z > -67.6 and Game.stars == 0, "and you walk out (%.1f), stars: %d" % [pl.head_pos().z, Game.stars])
	await disarm()


func breakout() -> void:
	await calm()
	Game.cash = 20
	law.caught()
	await ticks(60)
	var s: Station = w.rooms["police"]
	s._pay.pressed.emit()
	await ticks(5)
	ok(s.jailed(), "without money the button doesn't help")
	await put(Vector3(3.65, 0.62, -68.55), Vector3(0, 0, 1))
	var l: Hand = pl.hands[0]
	var r: Hand = pl.hands[1]
	var t: float = -1.0
	for i: int in 90 * 14:
		var k: float = sin(i * 0.30) * 0.10
		l.ctrl.global_position = Vector3(3.50, 0.72, -68.02 + k)
		r.ctrl.global_position = Vector3(3.80, 0.72, -68.02 + k)
		if i == 4:
			press(l, "grip", true)
			press(r, "grip", true)
		await get_tree().physics_frame
		if not s.jailed():
			t = i * DT
			break
	ok(t > 1.5, "shaking the bars with both hands opens the lock after %.1f seconds" % t)
	ok(Game.stars == 1, "but they notice: %d star" % Game.stars)
	rest()
	await calm()


## They see you, you run, they lose you.
func getaway() -> void:
	await calm()
	await put(Vector3(-46, 0.62, -9.9), Vector3(1, 0, 0))
	law.report("robbery", pl.head_pos(), false)
	await until(func() -> bool: return law.phase == Law.SEEN, 40.0)
	ok(law.phase == Law.SEEN, "they see you")
	var close: float = INF
	var n: int = 0
	for leg: Vector3 in [Vector3(-24, 0.6, -9.7), Vector3(-8.0, 0.6, -9.6), Vector3(-7.6, 0.6, -24.0), Vector3(-7.6, 0.6, -40.0)]:
		await run(leg, 9.0)
		for k: Cop in law.cops:
			close = minf(close, k.pos.distance_to(pl.head_pos()))
		n = maxi(n, law.watching())
	ok(last_why != Player.Why.CAUGHT or Game.stars > 0, "a runner who keeps going isn't caught at once (closest %.1f m, %d see you)" % [close, n])
	# now out of sight: behind a wall far away
	await put(Vector3(-90, 0.62, -60.5), Vector3(1, 0, 0))
	var t: float = await until(func() -> bool: return law.phase == Law.LOST, 6.0)
	ok(t >= 0.0, "out of sight for two seconds: flashing stars")
	var was: Vector3 = law.last
	var moved: float = 0.0
	var spread: float = 0.0
	for i: int in 90 * 12:
		await get_tree().physics_frame
		moved = maxf(moved, law.last.distance_to(was))
		if i == 90 * 11:
			for a: Cop in law.cops:
				for b: Cop in law.cops:
					spread = maxf(spread, a.pos.distance_to(b.pos))
	ok(moved < 0.01 and was.distance_to(pl.head_pos()) > 20.0, "they search where they last saw you, %.0f m from where you really are" % was.distance_to(pl.head_pos()))
	ok(spread > 4.0, "and split up (%.0f m apart)" % spread)
	t = await until(func() -> bool: return law.phase == Law.HOT, 90.0)
	ok(t >= 0.0, "after %.0f more seconds they give up: red stars, the area stays hot" % t)
	t = await until(func() -> bool: return Game.stars == 0, 40.0)
	ok(t >= 0.0 and law.phase == Law.CALM, "and then it is over")


## Other clothes: they walk past you.
func disguise() -> void:
	await calm()
	Game.facts["hoodie"] = 0
	await put(Vector3(-46, 0.62, -9.9), Vector3(1, 0, 0))
	law.on = true
	law.report("robbery", pl.head_pos(), false)
	law.see(pl.head_pos())
	await ticks(90 * 3)
	law.cops.clear()
	nobody()
	law._send_t = 999.0
	var seen: Array[bool] = []
	for hoodie: int in [0, 1]:
		Game.facts["hoodie"] = hoodie
		law._phase(Law.LOST)
		law.clothes = 0
		law.unseen = 0.0
		law._send_t = 999.0
		var k: Cop = law.enlist(Vector3(-41, 0.08, -9.9))
		k.yaw = PI * 0.5   # looks right at you, from five metres
		k.job = Cop.SEARCH
		k._wait = 99.0
		k.state = Person.WALK
		var t: float = await until(func() -> bool: return k.sees_you, 3.0)
		seen.append(t >= 0.0)
		c.remove(k)
		law.cops.clear()
	ok(seen[0], "an officer five metres away recognises your hoodie")
	ok(not seen[1], "in another one he looks right past you")
	law._phase(Law.LOST)
	law.clothes = 0
	Game.facts["hoodie"] = 0
	var long: float = law.patience(Vector3(-90, 0, -60))
	Game.facts["hoodie"] = 1
	ok(law.patience(Vector3(-90, 0, -60)) < long * 0.6, "and they give up twice as fast (%.0f instead of %.0f seconds)" % [law.patience(Vector3(-90, 0, -60)), long])
	Game.facts["hoodie"] = 0
	await calm()


## They saw you go in: they come in after you.
func hideout() -> void:
	await calm()
	await put(Vector3(-112.4, 0.62, -8.4), Vector3(1, 0, 0))
	law.report("robbery", pl.head_pos(), false)
	law.see(pl.head_pos())
	last_why = -1
	law._send_t = 0.0
	var t: float = await until(func() -> bool: return last_why == Player.Why.CAUGHT, 60.0)
	ok(t >= 0.0, "they saw you run into the hideout: they come in and get you (%.0f seconds)" % t)
	Game.facts["jail"] = false
	await calm()


## A bag you drop stays there, and the police take it along when they find it.
func lostbag() -> void:
	await calm()
	await put(Vector3(-46, 0.62, -9.9), Vector3(1, 0, 0))
	var b: Gear = bag()
	b.put_in("cash", 4)
	b.leave()
	b.state = Gear.LOOSE
	b._apply()
	b.global_position = Vector3(-44.5, 0.4, -9.9)
	b.linear_velocity = Vector3.ZERO
	await ticks(60)
	await put(Vector3(-90, 0.62, -60.5), Vector3(1, 0, 0))
	await ticks(90)
	ok(b.state == Gear.LOOSE and b.count() == 4 and b.global_position.distance_to(Vector3(-44.5, 0.2, -9.9)) < 0.6, "a bag you drop stays where it fell")
	law.report("robbery", Vector3(-43, 0.6, -9.9), false)
	var t: float = await until(func() -> bool: return b.count() == 0, 70.0)
	ok(t >= 0.0 and b.global_position.distance_to(Vector3(14.7, 0.8, -59.9)) < 2.0, "the cops find it and take it to the station after %.0f seconds, the loot is gone" % t)
	await calm()
	b.to_back()


## At night the store is locked and empty, but the alarm is on.
func night() -> void:
	await calm()
	await put(Vector3(-15.3, 0.62, -10.4), Vector3(0, 0, -1))
	Game.set_night(true)
	await ticks(60)
	ok(st.clerk == null and st.near, "at night nobody is in the store")
	var before: float = pl.head_pos().z
	await run(Vector3(-15.3, 0.6, -14.0), 2.5)
	ok(pl.head_pos().z > -11.9, "and the door is locked (you get to %.1f, the door is at -11.7)" % pl.head_pos().z)
	await put(Vector3(-15.3, 0.62, before), Vector3(0, 0, -1))
	var g: Gun = await arm("pistol")
	g.use_start()
	await ticks(20)
	ok(st.glasses.any(func(b: Breakable) -> bool: return not b.whole) and st.ringing > 0.0, "a shot breaks the glass and sets off the alarm")
	var t: float = await until(func() -> bool: return Game.stars > 0, 8.0)
	ok(t >= 0.0 and law.phase == Law.REPORTED and law.clothes == -1, "the police are on their way after %.0f seconds, and nobody knows what you look like" % t)
	await disarm()
	await run(Vector3(-15.3, 0.6, -13.6), 4.0)
	ok(pl.head_pos().z < -12.4, "you climb in through the broken door (%.1f)" % pl.head_pos().z)
	await put(Vector3(-17.0, 0.62, -14.35), Vector3(-1, 0, 0))
	st.till.shot_at(st.till.global_position, Vector3(-1, 0, 0), 50.0)
	await ticks(20)
	ok(st.opened, "and smash the till open")
	await calm()
	Game.set_night(false)
	await ticks(60)
	ok(st.clerk != null and not st.opened and st.glasses.all(func(b: Breakable) -> bool: return b.whole) and st.items.size() > 30, "the next day everything is back in place (%d things on the shelves)" % st.items.size())


func died() -> void:
	await calm()
	var top: Vector3 = Vector3.INF
	for q: Dictionary in w.data["parked"]:   # up on the roof of a car, where nobody can grab you
		var at: Vector3 = w.v3(q["p"])
		if absf(at.x + 30.0) < 30.0 and absf(at.z + 8.0) < 6.0:
			top = at
	var roof: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top + Vector3.UP * 3.0, top, 1))
	await put((roof["position"] as Vector3) + Vector3.UP * 0.60, Vector3(1, 0, 0))
	await ticks(40)
	Game.cash = 400
	bag().put_in("cash", 2)
	law.report("shot", pl.head_pos(), true)
	law.report("cop_shot", pl.head_pos(), true)
	ok(Game.stars == 3, "shooting at officers brings %d stars" % Game.stars)
	last_why = -1
	var shots: float = await until(func() -> bool: return Game.health < 100.0, 60.0)
	ok(shots >= 0.0, "with three stars they shoot at you up there (first hit after %.0f seconds, %.1f m high)" % [shots, pl.head_pos().y])
	Game.hurt(200.0)
	await ticks(30)
	ok(last_why == Player.Why.DIED and pl.head_pos().distance_to(City.HOME) < 0.5 and Game.cash == 300 and bag().count() == 0 and Game.stars == 0, "dead: you wake up in the hideout with $%d and an empty bag" % Game.cash)
