extends Node3D
## How long the new things take per picture (on this computer): shoals, particles, everything.

func _ready() -> void:
	Game.saving = false
	Game.fresh()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: World = main.get("world")
	pl.flat = false
	pl.frozen = true
	pl.scripted = true
	while not w.ready_to_play:
		await get_tree().process_frame
	for q: Array in [["beach", Vector3(0, 1.6, 61)], ["reef", Vector3(6, -8.5, 6)], ["meadow", Vector3(-60, -8, 8)], ["ruins", Vector3(8, -22, -70)], ["star", w.trench.path[0]], ["bones", w.trench.path[8]], ["light", w.trench.path[21]], ["dock", w.trench.path[42]], ["hollow", Vector3(4, -103, 8)], ["abyss", w.trench.path[30]]]:
		pl.cam.global_position = q[1]
		for i: int in 40:
			await get_tree().process_frame
		var seen: int = 0
		for s: Shoals.Shoal in w.shoals.all:
			seen += int(s.node.visible)
		var a: Array[float] = []
		for n: Node in [w.shoals, w.motes, w, w.hunt]:
			var t: int = Time.get_ticks_usec()
			for i: int in 200:
				n._process(0.011)
			a.append((Time.get_ticks_usec() - t) / 200.0)
		var tr: String = ""
		for n: Node in [w.trench, w.trench.dock, w.trench.dock.sub, w.trench.light, w.trench.whale, w.trench.song, w.trench.king, w.trench.tank, w.trench.shells, pl]:
			var t: int = Time.get_ticks_usec()
			for i: int in 200:
				n._process(0.011)
			tr += "%s %.0f  " % [(n.get_script() as Script).get_global_name(), (Time.get_ticks_usec() - t) / 200.0]
		var all: float = 0.0
		for i: int in 60:
			await get_tree().process_frame
			all += Performance.get_monitor(Performance.TIME_PROCESS) * 1e6 / 60.0
		print("draws   ", tr, " whole frame %.0f" % all)
		print("draws ", q[0], "  shoals seen ", seen, "  usec: shoals %.0f  motes %.0f  world %.0f  hunt %.0f" % a)
	get_tree().quit()
