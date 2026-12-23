extends Node3D
## Pictures of every place: SHOT=name,name  godot res://tests/shots.tscn
const VIEWS: Array = [
	["reef", Vector3(6, -8.5, 16), Vector3(-6, -10.5, -6)], ["reef2", Vector3(-10, -7.5, 11), Vector3(8, -11, -14)], ["arch", Vector3(12, -9, 3), Vector3(24, -10, 12)], ["up", Vector3(4, -11, 8), Vector3(9, -2, -2)], ["meadow", Vector3(-46, -6.5, 14), Vector3(-66, -9.5, 6)], ["kelp", Vector3(-40, -15, -52), Vector3(-58, -14, -66)],
	["wreck", Vector3(50, -17, -2), Vector3(68, -22, -14)], ["ruins", Vector3(8, -20, -52), Vector3(8, -27, -80)], ["mouth", Vector3(4, -12, 8), Vector3(0, -15, 34)], ["grotto", Vector3(-3, -15, 37), Vector3(5, -13, 55)], ["grotto2", Vector3(9, -18, 52), Vector3(-6, -13, 42)], ["crystal", Vector3(-36, -30, 64), Vector3(-44, -31, 75)], ["crystal2", Vector3(-46, -32, 78), Vector3(-32, -26, 62)],
	["glow", Vector3(28, -27, 62), Vector3(44, -31, 74)], ["glow2", Vector3(46, -31, 77), Vector3(32, -27, 63)], ["ember", Vector3(-15, -46, 80), Vector3(6, -53, 92)], ["ember2", Vector3(16, -48, 92), Vector3(-10, -52, 82)], ["vault", Vector3(-61, -36, 86), Vector3(-70, -40, 90)], ["heart", Vector3(8, -44, -72), Vector3(8, -54, -96)], ["heart2", Vector3(26, -52, -92), Vector3(-6, -48, -78)], ["air", Vector3(0, 1.2, 10), Vector3(0, 3, 70)], ["blue", Vector3(84, -14, -50), Vector3(112, -30, -80)],
]


func _ready() -> void:
	Game.saving = false
	var w: World = World.new()
	add_child(w)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 78.0
	cam.far = 260.0
	cam.near = 0.05
	add_child(cam)
	cam.current = true
	for i: int in 6:
		await get_tree().process_frame
	for v: Array in VIEWS:
		if OS.has_environment("SHOT") and not (v[0] as String) in OS.get_environment("SHOT").split(","):
			continue
		cam.look_at_from_position(v[1], v[2])
		w._first = true
		for i: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % v[0])
		print(v[0], " ", w.zone, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
