class_name Models
extends RefCounted
## Everything modelled in Blender (tools/blender) lives in res://models. Get it here by name.

const HANDS: int = 2   ## visual layer of your hands and what they hold: the headlamp skips it
static var _cache: Dictionary = {}


static func get_mesh(n: String) -> ArrayMesh:
	if n.begins_with("loot_pic_"):
		n = "loot_scroll"
	if not _cache.has(n):
		var m: ArrayMesh = load("res://models/%s.res" % n)
		m.surface_set_material(0, MeshLib.material())
		_cache[n] = m
	return _cache[n]


## The same model without its outline, for copies that are too far away for the outline to show.
static func plain(n: String) -> ArrayMesh:
	var key: String = n + "/plain"
	if not _cache.has(key):
		var a: Array = get_mesh(n).surface_get_arrays(0)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep: PackedInt32Array = PackedInt32Array()
		for i: int in range(0, all.size(), 3):
			if uv[all[i]].x > -0.5:
				keep.append_array([all[i], all[i + 1], all[i + 2]])
		a[Mesh.ARRAY_INDEX] = keep
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, MeshLib.material())
		_cache[key] = m
	return _cache[key]


static func node(n: String, p: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_mesh(n)
	mi.transform = MeshLib.at(p, size, turn)
	return mi


static func json(n: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://models/%s.json" % n))
