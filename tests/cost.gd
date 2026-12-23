extends Rig
## What a picture costs: draw calls and corners, and how long the game's own work takes.

func _ready() -> void:
	start()
	Engine.max_fps = 0
	pl.frozen = false
	head(Vector3(0, 0.62, 7.0), 0, -4)
	pl.cam.current = true
	await frames(10)
	main.yard.clear()
	for i: int in 4:
		main.yard.spawn(1)
	await _measure("4 dummies, unhurt")
	for d: Dummy in Dummy.all:
		for i: int in 5:
			d.shot(1, d.middle() + Vector3(0, 0, 0.1), Vector3(0, 0, -1), 2.0, 0.008, 0.5)
	await _measure("4 dummies, all opened")
	Game.set_xray(true)
	await _measure("4 dummies, x-ray")
	Game.set_xray(false)
	for d: Dummy in Dummy.all.duplicate():
		var n: Vector3 = Vector3(0.3, 1, 0.1).normalized()
		var t: int = Time.get_ticks_usec()
		d.slice(Plane(n, n.dot(d.middle())), [1])
		print("COST one cut: %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	await _measure("8 halves")
	head(Vector3(0, 1.5, 15.5), 0, -4)
	await _measure("the view at the start")
	get_tree().quit()


func _measure(what: String) -> void:
	await frames(20)
	var p: float = 0.0
	var f: float = 0.0
	var draws: int = 0
	var tris: int = 0
	for i: int in 60:
		await get_tree().process_frame
		p += Performance.get_monitor(Performance.TIME_PROCESS)
		f += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		tris = maxi(tris, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	print("COST %-26s draws %4d   corners %7d   scripts %.2f ms   physics %.2f ms" % [what, draws, tris, p / 60.0 * 1000.0, f / 60.0 * 1000.0])
