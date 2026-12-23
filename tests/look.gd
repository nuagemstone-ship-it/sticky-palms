extends Node3D
## Pictures of single models: LOOK=name:x:y:z:turn:size[:tint],...  CAM=height,distance,tilt,fov
func _ready() -> void:
	Game.saving = false
	var w: World = World.new()
	add_child(w)
	var root: Vector3 = Vector3(2, -6.5, 2)
	for s: String in OS.get_environment("LOOK").split(","):
		var a: PackedStringArray = s.split(":")
		var mi: MeshInstance3D = Models.node(a[0], root + Vector3(float(a[1]), float(a[2]), float(a[3])), Vector3(0, float(a[4]), 0), Vector3.ONE * float(a[5]))
		if a.size() > 6:
			mi.material_override = Models.tinted(Color(a[6]).srgb_to_linear())
		add_child(mi)
	var v: PackedStringArray = OS.get_environment("CAM").split(",")
	var c: Camera3D = Camera3D.new()
	c.fov = float(v[3])
	c.near = 0.02
	c.far = 260.0
	add_child(c)
	c.position = root + Vector3(0, float(v[0]), float(v[1]))
	c.rotation.x = float(v[2])
	c.current = true
	for i: int in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/raw/look.png")
	get_tree().quit()
