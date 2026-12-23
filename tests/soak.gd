extends Rig
## Minutes of chaos: everything at once, at random. Looks for errors, leaks and slow pictures.

func _ready() -> void:
	start(72)
	seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1)
	await frames(20)
	var y: Yard = main.yard
	var m: Machines = y.machines
	var secs: int = int(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 120
	var worst: float = 0.0
	var slow: int = 0
	var nodes0: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	head(Vector3(0, 0.7, 6.0))
	var guns: Array[String] = ["pistol", "revolver", "smg", "shotgun", "rifle", "nailgun", "launcher"]
	var g: Item = null
	var acts: Dictionary = {}
	var cost: Dictionary = {}          # action -> the slowest picture right after it
	var last: int = -1
	for f: int in secs * 72:
		var t: int = Time.get_ticks_usec()
		await get_tree().process_frame
		var ms: float = (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		slow += int(ms > 10.0)
		if last >= 0 and f % 9 < 4:
			(cost.get_or_add(last, []) as Array).append(ms)
		if f % 9 != 0:
			continue
		var a: int = randi() % 26
		acts[a] = int(acts.get(a, 0)) + 1
		last = a
		var d: Dummy = Dummy.all[randi() % Dummy.all.size()] if not Dummy.all.is_empty() else null
		if d != null and (not is_instance_valid(d) or d.is_queued_for_deletion()):
			d = null
		match a:
			0, 1: y.spawn(1)
			2:
				if randf() < 0.1: y.respawn()
			3, 4, 5, 6:
				if d != null:
					var n: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
					var w: Array[int] = []
					for b: int in 9:
						if randf() < 0.4:
							w.append(b)
					d.slice(Plane(n, n.dot(d.middle() + n * randf_range(-0.08, 0.08))), w)
			7, 8, 9:
				if g != null and is_instance_valid(g):
					pl.paws[1].empty()
					if g is Gun and not g.stock:
						g.queue_free()
				if d != null and d.middle().distance_to(Vector3(0, 0, 6)) < 14.0:
					head(d.middle() + Vector3(0, 0.35, 1.5))
					hand(1, d.middle() + Vector3(0.1, 0.2, 1.0), Vector3(0, -0.15, -1))
					g = give(1, guns[randi() % guns.size()])
			10, 11, 12, 13:
				if g != null and is_instance_valid(g) and g.main != null:
					press(1, true, false)
					await get_tree().process_frame
					if is_instance_valid(g) and g is Gun:
						(g as Gun).chamber = true
						(g as Gun).spent = false
						(g as Gun).locked_back = false
						(g as Gun).mag = maxi((g as Gun).mag, 3)
					press(1, true, true)
			14:
				if d != null:
					for i: int in 2:
						var b: int = [5, 8, 2, 0, 4][randi() % 5]
						if d.parts[b] != null and d.holders.size() < 2 and pl.paws[0].hold == null:
							pl.paws[0].hold = Hold.make(d, b, d.parts[b].global_position, pl.paws[0].fist, pl.paws[0])
							press(0, true)
			15: press(0, false)
			16:
				var b: Gadget = Item.make(["grenade", "charge", "thruster", "balloon"][randi() % 4]) as Gadget
				y.add_child(b)
				b.global_position = (d.middle() if d != null else Vector3(0, 0.3, 3)) + Vector3(0.1, 0.1, 0.1)
				if b.d["type"] == "bomb":
					b.armed = true
					b.fuse = 0.5
				else:
					b.left_alone()
			17: Item.set_off(pl.paws[0])
			18: m._press_to = 1.0 - m._press_to
			19: m._rig_load()
			20: m.rig_lever.value = randf_range(-1, 1)
			21:
				m._cannon_load()
				m._cannon_fire()
			22: m._pull = randf()
			23:
				if not m._cart_on and m._cart_back <= 0.0:
					m._cart_load()
					m._cart_on = true
			24: Game.set_xray(not Game.xray)
			25: pl.set_slow(not pl.slow)
	if OS.get_environment("COST") != "":
		for a: int in cost:
			var l: Array = cost[a]
			l.sort()
			print("action %d: middle %.1f ms, 90%% %.1f, most %.1f" % [a, l[l.size() / 2], l[int(l.size() * 0.9)], l[-1]])
	Game.set_xray(false)
	pl.set_slow(false)
	pl.paws[0].empty()
	pl.paws[1].empty()
	y.clear()
	await frames(72 * 4)
	print("SOAK %d s: slowest picture %.1f ms, %d over 10 ms, nodes %d -> %d, orphans %d, dummies %d, items %d, bodies %d" % [secs, worst, slow, nodes0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), Dummy.all.size(), Item.all.size(), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))])
	get_tree().quit()
