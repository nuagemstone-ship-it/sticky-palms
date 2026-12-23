extends Node3D
## Pictures of the models. NAMES=a,b,c OUT=file COLS=4 godot ... res://tests/gallery.tscn

func _ready() -> void:
	Game.saving = false
	add_child(Fx.new())
	var sky: MeshInstance3D = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	sky.mesh = s
	sky.material_override = Mat.fresh("sky")
	sky.custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
	add_child(sky)
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	cam.far = 400.0
	call(OS.get_environment("SHOT") if OS.get_environment("SHOT") != "" else "bodies", cam)
	for i: int in int(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 20:
		await get_tree().process_frame
	var im: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://tests/raw")
	im.save_png("res://tests/raw/%s.png" % (OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "gallery"))
	get_tree().quit()


func floor_() -> void:
	var b: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	b.add_child(cs)
	b.position.y = -0.5
	add_child(b)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	seed(4)
	for x: int in range(-14, 14):
		for z: int in range(-14, 14):
			for t: Array in [[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)], [Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]]:
				var k: float = randf_range(0.93, 1.07)
				st.set_color(Color(0.36 * k, 0.62 * k, 0.58 * k, 1.0))
				st.set_uv(Vector2(0, 1))
				st.set_normal(Vector3.UP)
				for q: Vector2 in t:
					st.add_vertex(Vector3(x + q.x, 0, z + q.y) * 1.3)
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Mat.ground()
	add_child(m)


func bodies(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(-0.3, 0.85, -2.7), Vector3(0.05, 0.36, 0))
	var a: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, Vector3(-0.95, 0.02, 0)), Dummy.STAND)
	add_child(a)
	var b: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.15, 0.02, 0.3)), Dummy.STAND)
	add_child(b)
	var c: Dummy = Dummy.make(Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(1.15, 0.3, 0.1)), Dummy.LIMP)
	add_child(c)
	await get_tree().physics_frame
	for i: int in 5:
		b.look.add_mark(Vector3([-0.05, 0.06, 0.02, -0.07, 0.05][i], [0.33, 0.29, 0.24, 0.23, 0.62][i], [-0.10, -0.10, -0.10, -0.10, -0.12][i]), Vector3([-0.05, 0.06, 0.02, -0.07, 0.05][i], [0.33, 0.29, 0.24, 0.23, 0.62][i], [-0.10, -0.10, -0.10, -0.10, -0.12][i]), 0.013, 0)
	b.look.add_mark(Vector3(-0.09, 0.37, -0.09), Vector3(0.09, 0.27, -0.10), 0.010, 1)


func pull(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(-0.25, 0.75, -1.9), Vector3(0.05, 0.42, 0))
	var d: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), Dummy.LIMP)
	add_child(d)
	await get_tree().physics_frame
	var an: Array[AnimatableBody3D] = []
	var hs: Array[Hold] = []
	for b: int in [5, 8]:
		var a: AnimatableBody3D = AnimatableBody3D.new()
		a.sync_to_physics = false
		a.collision_layer = 0
		a.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = SphereShape3D.new()
		(cs.shape as SphereShape3D).radius = 0.03
		a.add_child(cs)
		add_child(a)
		a.global_position = d.parts[b].global_position
		an.append(a)
	await get_tree().physics_frame
	hs.append(Hold.make(d, 5, d.parts[5].global_position, an[0], null))
	hs.append(Hold.make(d, 8, d.parts[8].global_position, an[1], null))
	var k: float = float(OS.get_environment("K")) if OS.get_environment("K") != "" else 0.45
	for i: int in 400:
		await get_tree().physics_frame
		if i < 40:
			for q: int in 2:
				an[q].global_position += Vector3(0, 0.014, 0)
		else:
			for q: int in 2:
				an[q].global_position += Vector3((-1.0 if q == 0 else 1.0) * k / 72.0, 0, 0)
		if i % 12 == 0:
			print(i, " gap ", snappedf(hs[0].gap().length(), 0.001), " ", snappedf(hs[1].gap().length(), 0.001), " state ", d.state, " stretch ", d.stretch, " y ", snappedf(d.parts[1].global_position.y, 0.01))


func gore(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(-0.1, 0.78, -2.25), Vector3(0.0, 0.30, 0))
	var d: Array[Dummy] = []
	for i: int in 4:
		var x: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, [0.25, 0.0, -0.1, -0.2][i]), Vector3(1.35 - i * 0.92, 0.02, 0.0)), Dummy.STAND)
		add_child(x)
		d.append(x)
	for i: int in 12:
		await get_tree().physics_frame
	# pistol holes, a shotgun up close
	var f: Vector3 = Vector3(0, 0, 1)
	for i: int in 5:
		_hit(d[0], 1 if i < 4 else 2, Vector3([-0.06, 0.05, 0.02, -0.03, 0.05][i], [0.34, 0.31, 0.26, 0.23, 0.63][i], 0), f, 4.0, 0.0075, 0.30)
	for i: int in 9:
		_hit(d[1], 1, Vector3(-0.045 + sin(i * 2.4) * 0.03, 0.30 + cos(i * 2.4) * 0.03, 0), f, 3.0, 0.006, 0.36)
	for i: int in 4:
		_hit(d[1], 2, Vector3(0.05 + sin(i * 2.4) * 0.012, 0.64 + cos(i * 2.4) * 0.012, 0), f, 3.0, 0.008, 0.45)
	d[2].slice(_plane(d[2], 1, Vector3(0, 0.29, 0), Vector3(0.55, 1, 0.15)), [1])
	d[3].slice(_plane(d[3], 2, Vector3(0, 0.60, 0), Vector3(-0.35, 1, 0.1)), [2])
	d[3].slice(_plane(d[3], 6, BodyMesh.on_arm(1, 0.15), Vector3(0.9, -0.4, 0)), [6])


func _hit(d: Dummy, b: int, rest: Vector3, dir: Vector3, kick: float, hole: float, hurt: float) -> void:
	var xf: Transform3D = d.parts[b].global_transform * Transform3D(Basis.IDENTITY, -d._rest[b])
	var a: Vector3 = xf * (rest + Vector3(0, 0, -0.6))
	var e: Vector3 = xf * (rest + Vector3(0, 0, 0.6))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, e, 2)
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		print("miss ", rest)
		return
	d.shot(b, h["position"], (e - a).normalized(), kick, hole, hurt)


func _plane(d: Dummy, b: int, rest: Vector3, n: Vector3) -> Plane:
	var xf: Transform3D = d.parts[b].global_transform * Transform3D(Basis.IDENTITY, -d._rest[b])
	var nn: Vector3 = (xf.basis * n).normalized()
	return Plane(nn, nn.dot(xf * rest))


func xrays(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(0.0, 0.60, -1.9), Vector3(0.0, 0.36, 0))
	for i: int in 2:
		add_child(Dummy.make(Transform3D(Basis(Vector3.UP, [0.2, 2.6][i]), Vector3(0.52 - i * 1.04, 0.02, 0.0)), Dummy.STAND))
	await get_tree().physics_frame
	Game.set_xray(true)


func face(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(0.0, 0.62, -1.25), Vector3(0.0, 0.42, 0))
	var a: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, Vector3(0.32, 0.02, 0.0)), Dummy.STAND)
	add_child(a)
	a.look.open_up()
	var b: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, Vector3(-0.32, 0.02, 0.0)), Dummy.STAND)
	add_child(b)
	b.look.wear(Flesh.build(b.skin_k), Flesh.build(b.bone_k))
	b.look.open_up()
	for i: int in 10:
		await get_tree().physics_frame
	for i: int in 9:
		_hit(a, 1, Vector3(-0.045 + sin(i * 2.4) * 0.03, 0.30 + cos(i * 2.4) * 0.03, 0), Vector3(0, 0, 1), 0.6, 0.006, 0.40)
	for i: int in 5:
		_hit(a, 2, Vector3(0.05 + sin(i * 2.4) * 0.012, 0.65 + cos(i * 2.4) * 0.012, 0), Vector3(0, 0, 1), 0.6, 0.008, 0.45)
	b.slice(_plane(b, 7, BodyMesh.on_arm(1, 0.38), Vector3(0.5, -0.8, 0.3)), [7])
	b.tear(3)
	var n: PackedVector3Array = Flesh.skin[2]["v"]
	for i: int in 0:
		print(n[i])


func put(n: String, at: Vector3, turn: Vector3 = Vector3.ZERO) -> Node3D:
	var m: MeshInstance3D = Mat.node(n)
	add_child(m)
	m.position = at
	m.rotation_degrees = turn
	return m


func guns(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(-0.05, 1.05, 0.0), Vector3(-0.05, 0.0, -0.001), Vector3(0, 0, -1))
	cam.fov = 52.0
	var l: Vector3 = Vector3(0, 90, 90)
	for a: Array in [["pistol", "pistol_slide", "mag_pistol", Vector3(-0.62, 0.05, -0.36), Vector3(0, -0.002, 0.012)], ["revolver", "", "", Vector3(-0.22, 0.05, -0.36), Vector3.ZERO], ["nailgun", "", "", Vector3(0.18, 0.05, -0.36), Vector3.ZERO], ["smg", "smg_slide", "mag_smg", Vector3(0.62, 0.05, -0.36), Vector3(0, -0.02, -0.094)],
			["rifle", "rifle_slide", "mag_rifle", Vector3(-0.42, 0.05, -0.06), Vector3(0, 0.02, -0.09)], ["shotgun", "shotgun_slide", "", Vector3(0.42, 0.05, -0.06), Vector3.ZERO],
			["launcher", "", "", Vector3(-0.55, 0.05, 0.24), Vector3.ZERO], ["force", "", "", Vector3(-0.05, 0.05, 0.24), Vector3.ZERO]]:
		var r: Node3D = Node3D.new()
		add_child(r)
		r.position = a[3]
		r.basis = Basis(Vector3(0, 0, -1), Vector3(0, 0, -1).cross(Vector3(0, 1, 0)) * 0 + Vector3(0, 0, -1), Vector3(1, 0, 0)) if false else Basis(Vector3.UP, 0) * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, PI / 2)
		for k: int in 3:
			if a[k] != "":
				var m: MeshInstance3D = Mat.node(a[k])
				r.add_child(m)
				if k == 2:
					m.position = a[4]
	for a: Array in [["grenade", 0.28], ["charge", 0.45], ["thruster", 0.66], ["mag_revolver", 0.84]]:
		put(a[0], Vector3(a[1], 0.06, 0.26), Vector3(-35, 20, 0))


func blades(cam: Camera3D) -> void:
	floor_()
	cam.look_at_from_position(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 0.0, -0.001), Vector3(0, 0, -1))
	cam.fov = 48.0
	var i: int = 0
	for n: String in ["knife", "machete", "sword", "axe", "bat", "hammer", "crowbar", "pan"]:
		var z: float = [-0.02, 0.08, 0.26, -0.04, 0.12, 0.02, 0.0, -0.05][i]
		put(n, Vector3(-0.84 + i * 0.24, 0.06, z), Vector3(0, 0, 90))
		i += 1
