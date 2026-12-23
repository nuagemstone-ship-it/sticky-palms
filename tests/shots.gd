extends Node3D
## Takes a picture in each area. Run: godot res://tests/shots.tscn   (SHOT=name,name picks some, NIGHT=1 takes them at night)

const VIEWS: Array = [
	["start", Vector3(-107.2, 0.65, -8.5), Vector3(-90, 1.2, -6)], ["lines", Vector3(-99.2, 0.65, -46), Vector3(-97.4, 2.0, -70)], ["tree", Vector3(-55.4, 0.65, -40), Vector3(-60, 1.8, -28)], ["hideout", Vector3(-109.6, 0.68, -10.6), Vector3(-116.4, 0.95, -6.2)], ["hideout2", Vector3(-114.4, 0.72, -6.2), Vector3(-114.0, 1.05, -14)], ["hideout3", Vector3(-116.2, 0.72, -11.3), Vector3(-109.6, 0.85, -4.6)], ["garage", Vector3(-109.6, 0.72, -13.4), Vector3(-115.8, 0.8, -15.2)], ["screens", Vector3(-114.6, 0.95, -10.9), Vector3(-114.6, 1.2, -12.4)],
	["coral", Vector3(-30, 0.65, -5.0), Vector3(-10, 1.5, -7)], ["corner", Vector3(-14, 0.65, -4.4), Vector3(-15.4, 1.3, -12)], ["flamingo", Vector3(-52, 0.65, 45.4), Vector3(-20, 3.0, 36)], ["flamingo2", Vector3(44, 0.65, 45), Vector3(66, 5, 34)],
	["plaza", Vector3(22, 0.65, -14), Vector3(34, 4, -32)], ["bank", Vector3(10.5, 0.65, -7), Vector3(10.7, 2.2, -14)], ["down", Vector3(44, 0.65, 2), Vector3(52, 9, -30)], ["police", Vector3(8, 0.65, -49.5), Vector3(11, 2.2, -58)],
	["park", Vector3(-44, 0.65, -73), Vector3(-28, 1.2, -70)], ["court", Vector3(-22.4, 0.65, -76), Vector3(-14, 1.0, -84)], ["houses", Vector3(-79, 0.65, -91), Vector3(-90, 1.5, -80)], ["motel", Vector3(-72, 0.65, 34), Vector3(-90, 1.6, 22)], ["gas", Vector3(-76.4, 0.65, -4.6), Vector3(-90, 1.6, 5)],
	["alley", Vector3(-22, 0.65, -28), Vector3(-44, 1.6, -28)], ["beach", Vector3(-60, -1.1, 62), Vector3(-30, -1.2, 70)], ["pier", Vector3(44, 0.7, 60), Vector3(47, 3.5, 100)], ["pier2", Vector3(24, -1.6, 74), Vector3(50, 4, 100)], ["harbor", Vector3(-112, 0.7, 2), Vector3(-122, -1.5, 12)],
	["marina", Vector3(106, 0.7, -20), Vector3(118, -1.6, 0)], ["light", Vector3(100, 0.7, -90), Vector3(105, 7, -102)], ["quay", Vector3(-20, 0.7, -97.6), Vector3(8, 4, -104)],
	["store", Vector3(-15.0, 0.86, -12.3), Vector3(-18.4, 0.75, -15.6)], ["store2", Vector3(-11.3, 0.86, -17.8), Vector3(-17.6, 0.6, -13.4)], ["store3", Vector3(-19.3, 0.86, -16.9), Vector3(-17.4, 0.72, -13.4)], ["store4", Vector3(-11.6, 0.86, -19.6), Vector3(-19.5, 0.5, -21.4)], ["till", Vector3(-18.72, 0.86, -14.2), Vector3(-18.1, 0.66, -14.45)],
	["lobby", Vector3(6.4, 0.86, -57.6), Vector3(10.4, 0.7, -64.0)], ["cells", Vector3(8.2, 0.86, -66.3), Vector3(3.4, 0.7, -69.8)], ["cell", Vector3(3.4, 0.86, -70.9), Vector3(4.6, 0.72, -68.6)], ["guns", Vector3(-111.6, 0.86, -14.2), Vector3(-110.3, 0.84, -16.2)], ["sell", Vector3(-113.2, 0.86, -14.0), Vector3(-114.4, 0.6, -16.2)], ["wardrobe", Vector3(-115.4, 0.86, -14.6), Vector3(-116.3, 0.95, -12.7)],
	["map", Vector3(-30, 0.65, -5.0), Vector3(-24, 0.2, -5.6)], ["map2", Vector3(-62, 0.65, 45.6), Vector3(-56, 0.15, 46.4)], ["roof", Vector3(57, 26.4, -13), Vector3(20, 4, 30)], ["roof2", Vector3(-15, 12.6, -36), Vector3(10, 6, -10)], ["roof3", Vector3(31, 22.8, -32), Vector3(-60, 0, -10)], ["high", Vector3(-60, 60, 105), Vector3(10, 0, -10)], ["high2", Vector3(120, 46, 60), Vector3(0, 0, -20)],
	["drain", Vector3(-20.6, -1.72, -6.8), Vector3(-4, -1.8, -5.6)], ["drain2", Vector3(-7.0, -1.68, -8.9), Vector3(-1.4, -2.2, -3)], ["drain3", Vector3(-41.0, -1.7, -5.2), Vector3(-52, -1.6, -6.6)], ["drain4", Vector3(-30.6, -1.72, -13), Vector3(-30.0, -1.2, -28)], ["outlet", Vector3(-4, -1.8, 47), Vector3(-4, -2.0, 60)], ["hole", Vector3(-28.4, 0.65, -26.4), Vector3(-30.2, -0.6, -28.2)],
]


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	Game.resize()
	Game.cash = 640
	Game.night = OS.has_environment("NIGHT")
	Game.gear_saved = [{"k": "duffel", "s": "back"}]
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: City = main.get("world")
	pl.frozen = true
	pl.scripted = true
	for i: int in 10:
		await get_tree().process_frame
	var only: String = OS.get_environment("SHOT")
	for v: Array in VIEWS:
		if only != "" and not (v[0] as String) in only.split(","):
			continue
		pl.cam.look_at_from_position(v[1], v[2])
		w._cull_t = 0.0
		for n: String in w.rooms.keys():
			(w.rooms[n] as Room)._t = 0.0
		for i: int in 2:
			var p: Hand = pl.hands[i]
			p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), Vector3(-0.22 if i == 0 else 0.22, -0.17, -0.40) * Game.m)
			p.pos = p.ctrl.global_position
			p.state = Hand.FREE
			p.visible = not (v[0] as String).begins_with("high")
		var holo: WristMap = main.get("map")
		holo.open = (v[0] as String).begins_with("map")
		if holo.open:   # left wrist up in front of you, watch towards your eyes
			var h: Hand = pl.hands[0]
			h.ctrl.global_transform = pl.cam.global_transform * WristMap.reading_pose(Vector3(-0.02, -0.17, -0.36))
			h.pos = h.ctrl.global_position
			Game.zones = [{"at": Vector3(10, 0, -20), "r": 26.0}] as Array[Dictionary]
			Game.spotted = [Vector3(22, 0, -6), Vector3(4, 0, -30)] as Array[Vector3]
			holo.goal = Vector3(-92.3, 0, 6.65)
			holo._from = Vector3.INF
			holo._guide()
		pl._fade_a = 0.0
		if w.crowd != null:   # a fresh crowd around every picture
			for p: Person in w.crowd.people.duplicate():
				w.crowd.remove(p)
			for n: String in w.rooms.keys():   # the clerk and the officer at the desk come back
				var r: Room = w.rooms[n]
				if r.near:
					r.come_and_go(false)
					r.come_and_go(true)
			w.crowd._filled = false
			w.crowd._new_t = 0.0
			while not w.crowd.ways.ready_yet():
				await get_tree().process_frame
			for i: int in 60:
				await get_tree().process_frame
		for i: int in 30 if holo.open else 5:
			await get_tree().process_frame
		w._cull_t = 0.0
		for i: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s%s.png" % [v[0], "_n" if Game.night else ""])
		print(v[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
