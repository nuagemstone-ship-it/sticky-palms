extends Node3D
## How long the scripts take in one picture: with people in the street, and with the police after you. Only useful to compare before and after a change.

func _ready() -> void:
	seed(3)
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	Game.resize()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: City = main.get("world")
	pl.scripted = true
	pl.start_at(Vector3(-28, 0.62, -9.7), -PI * 0.5)
	while not w.crowd.ways.ready_yet():
		await get_tree().process_frame
	for i: int in 300:
		await get_tree().process_frame
	await measure("22 people in the street", w)
	Game.stars = 3
	w.law.report("shot", pl.head_pos(), true)
	var was: int = 0
	for i: int in 900:
		w.law.grip = 0.0
		Game.health = 100.0
		var t: int = Time.get_ticks_usec()
		await get_tree().process_frame
		t = Time.get_ticks_usec() - t
		if t > 6000:
			print("      picture %d took %.1f ms, officers %d (%d before), acts %s" % [i, t / 1000.0, w.law.cops.size(), was, str(w.law.cops.map(func(c: Cop) -> String: return c.act))])
		was = w.law.cops.size()
	await measure("and %d officers after you" % w.law.cops.size(), w)
	await spikes("as it is", w, func() -> void: pass)
	await spikes("nobody else comes", w, func() -> void: w.law._send_t = 99.0)
	await spikes("no shooting", w, func() -> void:
		w.law._send_t = 99.0
		for c: Cop in w.law.cops:
			c.gun = false)
	get_tree().quit()


## The slowest pictures of four seconds.
func spikes(n: String, w: City, f: Callable) -> void:
	var l: Array[float] = []
	for i: int in 360:
		w.law.grip = 0.0
		Game.health = 100.0
		f.call()
		var t: int = Time.get_ticks_usec()
		await get_tree().process_frame
		l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort()
	print("PASS  ", n, ": middle %.1f ms, slowest %s" % [l[180], str(l.slice(-8).map(func(x: float) -> float: return snappedf(x, 0.1)))])


func measure(n: String, w: City) -> void:
	var a: float = 0.0
	var b: float = 0.0
	var worst: float = 0.0
	for i: int in 400:
		w.law.grip = 0.0
		Game.health = 100.0
		await get_tree().process_frame
		var p: float = Performance.get_monitor(Performance.TIME_PROCESS)
		a += p
		b += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		worst = maxf(worst, p)
	print("PASS  %s: %.2f ms a picture, %.2f ms physics, worst %.2f ms (%d people)" % [n, a / 400.0 * 1000.0, b / 400.0 * 1000.0, worst * 1000.0, w.crowd.people.size()])
	# what each part costs
	for what: Array in [["crowd", w.crowd, "_process"], ["law", w.law, "_physics_process"], ["city", w, "_process"], ["player", w.player, "_process"]]:
		if not (what[1] as Object).has_method(what[2]):
			continue
		var t: int = Time.get_ticks_usec()
		for i: int in 200:
			(what[1] as Object).call(what[2], 1.0 / 90.0)
		print("      ", what[0], " ", (Time.get_ticks_usec() - t) / 200, " us")
	var f: int = Time.get_ticks_usec()
	for i: int in 200:
		w.crowd.folk.draw(w.crowd.eye)
	print("      folk.draw ", (Time.get_ticks_usec() - f) / 200, " us")
