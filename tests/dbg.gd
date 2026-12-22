extends Node3D
func _ready() -> void:
	Game.saving = false
	Game.fresh()
	seed(3)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var c: Crowd = (main.get("world") as City).crowd
	pl.scripted = true
	pl.start_at(Vector3(-26, 0.66, -9.9), 0.0)
	c.on = false
	c._filled = true
	while not c.ways.ready_yet():
		await get_tree().process_frame
	for p: Person in c.people.duplicate():
		c.remove(p)
	var a: Person = c.add(Person.new(c, Looks.someone("street"), Vector3(-26, 0.08, -10.55), 0.0))
	a.stroll(Vector3(-10, 0.05, -10.4))
	for i: int in 200:
		await get_tree().physics_frame
		if i % 20 == 0:
			print(i, " ", a.state, " ", a.act, " pos ", a.pos, " way ", a.way.size(), " step ", a.step, " speed ", a.speed, " want ", a.want_speed, " asked ", a.asked, " stay ", a.stay)
	print(a.way)
	c.remove(a)
	a = c.add(Person.new(c, Looks.someone("street"), Vector3(-26, 0.08, -10.55), 0.0))
	a.state = Person.SPOT
	a.stay = 60
	a.play("idle", 0.0)
	for i: int in 20:
		await get_tree().physics_frame
	for b: int in 16:
		print(b, " joint ", c.folk.joint(a.id, b) - a.pos)
	var h: Hand = pl.hands[1]
	var arm: Vector3 = c.folk.joint(a.id, 7)
	h.ctrl.global_position = arm + Vector3(0, 0, 0.12)
	for i: int in 12:
		await get_tree().physics_frame
	print("people ", c.people.size(), " id ", a.id, " doll ", a.doll, " d2 ", a.pos.distance_squared_to(h.palm()))
	var at: Transform3D = c.folk.at[a.id]
	for k: int in Doll.PIECES.size():
		var b: Transform3D = at * c.folk.bone_at(a.id, int(Doll.PIECES[k][0]))
		print(k, " ", b * (Doll.PIECES[k][1] as Vector3) - a.pos, " dist ", (b * (Doll.PIECES[k][1] as Vector3)).distance_to(h.palm()))
	print("reach ", c.within_reach(h.palm(), 0.5))
	c.remove(a)
	c.on = true
	c._filled = false
	for i: int in 90 * 40:
		await get_tree().physics_frame
		if i % 600 == 100:
			print("--- ", i)
			for p: Person in c.people:
				print(p.id, " st ", p.state, " ", p.act, " way ", p.way.size(), "/", p.step, " stay %.1f" % p.stay, " asked ", p.asked, " pos ", p.pos, " v ", p.speed, "/", p.want_speed)
	get_tree().quit()
