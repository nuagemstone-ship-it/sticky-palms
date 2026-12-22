class_name Models
extends RefCounted
## Everything modelled in Blender (tools/blender) lives in res://models. Get it here by name.

static var _cache: Dictionary = {}
static var _tints: Dictionary = {}


## The mesh as it is, for things with their own material.
static func raw_mesh(n: String) -> ArrayMesh:
	return load("res://models/%s.res" % n)


static func get_mesh(n: String) -> ArrayMesh:
	if not _cache.has(n):
		var m: ArrayMesh = raw_mesh(n)
		m.surface_set_material(0, MeshLib.material())
		_cache[n] = m
	return _cache[n]


static func node(n: String, p: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_mesh(n)
	mi.transform = MeshLib.at(p, size, turn)
	return mi


## The usual material in another colour. Things of the same colour share one.
static func tinted(c: Color) -> ShaderMaterial:
	if not _tints.has(c):
		var m: ShaderMaterial = MeshLib.material().duplicate()
		m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		_tints[c] = m
	return _tints[c]


## Settings that change for everything at once, like day and night.
static func set_all(what: String, v: Variant) -> void:
	MeshLib.material().set_shader_parameter(what, v)
	for c: Color in _tints.keys():
		(_tints[c] as ShaderMaterial).set_shader_parameter(what, v)


static var _joints: Dictionary = {}


static func joints() -> Dictionary:
	if _joints.is_empty():
		_joints = json("hand_joints")
	return _joints


static func json(n: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://models/%s.json" % n))
