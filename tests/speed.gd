extends Rig
## The game's own work without drawing: godot --headless ... res://tests/speed.tscn

func _ready() -> void:
	start()
	head(Vector3(0, 0.62, 7.0), 0, -4)
	await frames(10)
	main.yard.clear()
	main.yard.how = Dummy.WALK
	for i: int in 4:
		main.yard.spawn(1)
	await frames(120)
	print("SPEED 4 walking dummies: %.2f ms a picture" % await _wall(300))
	for what: Array in [["yard", main.yard], ["player", pl], ["machines", main.yard.machines], ["effects", Fx.me]]:
		var x: Node = what[1]
		x.process_mode = Node.PROCESS_MODE_DISABLED
		await frames(10)
		print("SPEED   without %s: %.2f ms" % [what[0], await _wall(200)])
		x.process_mode = Node.PROCESS_MODE_INHERIT
	for d: Dummy in Dummy.all:
		d.set_physics_process(false)
	print("SPEED   without dummy physics code: %.2f ms" % await _wall(200))
	for d: Dummy in Dummy.all:
		d.set_physics_process(true)
		d.set_process(false)
	print("SPEED   without dummy drawing code: %.2f ms" % await _wall(200))
	for d: Dummy in Dummy.all:
		d.set_process(true)
	for i: Item in Item.all:
		i.set_process(false)
		i.set_physics_process(false)
	print("SPEED   without item code: %.2f ms" % await _wall(200))
	for d: Dummy in Dummy.all.duplicate():
		var n: Vector3 = Vector3(0.3, 1, 0.1).normalized()
		var t: int = Time.get_ticks_usec()
		d.slice(Plane(n, n.dot(d.middle())), [1])
		print("SPEED one cut through the chest: %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	get_tree().quit()


func _wall(n: int) -> float:
	var t: int = Time.get_ticks_usec()
	for i: int in n:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / n
