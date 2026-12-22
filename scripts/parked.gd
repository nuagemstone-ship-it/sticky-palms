class_name Parked
extends Node3D
## The cars that stand along the streets, in the car park and in the police yard. Drawn as copies of three models, each in its own colour.

const COATS: Array[String] = ["ff4438", "ffc02a", "20b5a5", "35a8f0", "ff8fc2", "fff6ea", "ff8a2c", "8fd63c", "9068ea"]
const BOXES: Dictionary = {   # what you can touch: middle and size
	0: [[Vector3(0, 0.43, 0), Vector3(1.30, 0.50, 2.74)], [Vector3(0, 0.82, -0.14), Vector3(1.06, 0.56, 1.30)]],
	1: [[Vector3(0, 0.46, 0), Vector3(1.34, 0.54, 3.02)], [Vector3(0, 0.98, -0.16), Vector3(1.24, 0.92, 2.50)]],
	2: [[Vector3(0, 0.43, 0), Vector3(1.32, 0.48, 3.02)], [Vector3(0, 0.80, -0.10), Vector3(1.06, 0.54, 1.24)]],
}
const LONG: Array[float] = [2.74, 3.02, 3.02]
var _shapes: Array[RID] = []
var _bodies: Array[StaticBody3D] = []


## near / far / ink: the city's lists of what is drawn where. paint: the material that takes a colour for every copy.
func build(cars: Array, cell: float, paint: ShaderMaterial, ink: ShaderMaterial, shade: ShaderMaterial, near: Callable, far: Callable, inked: Callable) -> void:
	var by: Dictionary = {}
	var ground: Dictionary = {}
	for c: Dictionary in cars:
		var at: Vector3 = Vector3(float(c["p"][0]), float(c["p"][1]), float(c["p"][2]))
		var key: Vector2i = Vector2i(floori(at.x / cell), floori(at.z / cell))
		var k: Array = [key, int(c["k"])]
		if not by.has(k):
			by[k] = []
		(by[k] as Array).append(c)
		if not ground.has(key):
			ground[key] = []
		(ground[key] as Array).append(c)
	for k: Array in by.keys():
		near.call(k[0], _copies("car_%d" % k[1], by[k], paint))
		far.call(k[0], _copies("car_far_%d" % k[1], by[k], paint))
		inked.call(k[0], _copies("car_%d" % k[1], by[k], ink))
	for key: Vector2i in ground.keys():
		near.call(key, _shadows(ground[key], shade))
		_solid(ground[key])


static func spot(c: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(c["r"])), Vector3(float(c["p"][0]), float(c["p"][1]), float(c["p"][2])))


func _copies(model: String, cars: Array, mat: Material) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Models.raw_mesh(model)
	mm.instance_count = cars.size()
	for i: int in cars.size():
		mm.set_instance_transform(i, spot(cars[i]))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color.WHITE if int(cars[i]["k"]) == 2 else Color(COATS[int(cars[i]["c"]) % COATS.size()]).srgb_to_linear())
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mi


## A soft shadow under every car, falling to the same side as all the other shadows.
func _shadows(cars: Array, mat: Material) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(3.4, 4.8)
	q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	mm.instance_count = cars.size()
	for i: int in cars.size():
		var t: Transform3D = spot(cars[i])
		t.origin.y += 0.012
		mm.set_instance_transform(i, t)
		var side: Vector3 = t.basis.inverse() * Vector3(-0.36, 0, -0.40)
		mm.set_instance_custom_data(i, Color(side.x, side.z, LONG[int(cars[i]["k"])] * 0.5, 0.66))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mi


func _solid(cars: Array) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	_bodies.append(body)
	for c: Dictionary in cars:
		for b: Array in BOXES[int(c["k"])]:
			var s: RID = PhysicsServer3D.box_shape_create()
			PhysicsServer3D.shape_set_data(s, (b[1] as Vector3) * 0.5)
			PhysicsServer3D.body_add_shape(body.get_rid(), s, spot(c) * Transform3D(Basis.IDENTITY, b[0]))
			_shapes.append(s)


func _exit_tree() -> void:
	for b: StaticBody3D in _bodies:
		PhysicsServer3D.body_clear_shapes(b.get_rid())
	for s: RID in _shapes:
		PhysicsServer3D.free_rid(s)
	_shapes.clear()
