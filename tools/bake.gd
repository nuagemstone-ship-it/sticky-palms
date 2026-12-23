extends SceneTree
## Turns what tools/worldgen.py, tools/textures.py and tools/blender/build.py wrote (tools/raw) into things the game loads: res://world and res://models.   ONLY=world or ONLY=models does half.
const RAW := "res://tools/raw/"


func _init() -> void:
	var only: String = OS.get_environment("ONLY")
	if only != "models":
		_world()
	if only != "world":
		_models()
	quit()


func _pic(n: String, w: int, h: int, f: Image.Format, file: String) -> void:
	var img: Image = Image.create_from_data(w, h, false, f, FileAccess.get_file_as_bytes(RAW + file))
	img.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://world/%s.res" % n, ResourceSaver.FLAG_COMPRESS)


func _world() -> void:
	_pic("caustic", 512, 512, Image.FORMAT_R8, "world/caustic.r8")
	_pic("ground", 512, 512, Image.FORMAT_RGBA8, "world/ground.rgba")
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/world.json"))
	var lr: Resource = Resource.new()   # the 3D picture itself is put together when the game starts
	lr.set_meta("bytes", FileAccess.get_file_as_bytes(RAW + "world/light.rgba"))
	ResourceSaver.save(lr, "res://world/light.res", ResourceSaver.FLAG_COMPRESS)
	var by: PackedByteArray
	by = FileAccess.get_file_as_bytes(RAW + "world/sea.bin")
	var root: Node3D = Node3D.new()
	root.name = "Sea"
	var p: int = 0
	var i: int = 0
	for c: Array in j["chunks"]:
		var v: int = int(c[0])
		var k: int = int(c[1])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v3(by.slice(p, p + v * 12).to_float32_array())
		p += v * 12
		arr[Mesh.ARRAY_NORMAL] = _v3(by.slice(p, p + v * 12).to_float32_array())
		p += v * 12
		var col: PackedColorArray = PackedColorArray()
		col.resize(v)
		for q: int in v:
			col[q] = Color8(by[p + q * 4], by[p + q * 4 + 1], by[p + q * 4 + 2], by[p + q * 4 + 3])
		arr[Mesh.ARRAY_COLOR] = col
		p += v * 4
		arr[Mesh.ARRAY_CUSTOM0] = by.slice(p, p + v * 4)
		p += v * 4
		arr[Mesh.ARRAY_INDEX] = by.slice(p, p + k * 12).to_int32_array()
		p += k * 12
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = m
		mi.name = "c%d" % i
		root.add_child(mi)
		mi.owner = root
		var b: StaticBody3D = StaticBody3D.new()
		var s: CollisionShape3D = CollisionShape3D.new()
		s.shape = m.create_trimesh_shape()
		mi.add_child(b)
		b.owner = root
		b.add_child(s)
		s.owner = root
		i += 1
	var ps: PackedScene = PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://world/sea.scn", ResourceSaver.FLAG_COMPRESS)
	var r: Resource = Resource.new()
	r.set_meta("at", FileAccess.get_file_as_bytes(RAW + "world/flora.bin").to_float32_array())
	ResourceSaver.save(r, "res://world/flora.res", ResourceSaver.FLAG_COMPRESS)
	print("saved sea: ", i, " parts")


func _v3(f: PackedFloat32Array) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	o.resize(f.size() / 3)
	for i: int in o.size():
		o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o


func _models() -> void:
	var count: int = 0
	var tris: int = 0
	for f: String in DirAccess.get_files_at(RAW + "models"):
		if f.ends_with(".json"):
			FileAccess.open("res://models/" + f, FileAccess.WRITE).store_string(FileAccess.get_file_as_string(RAW + "models/" + f))
		if not f.ends_with(".bin"):
			continue
		var by: PackedByteArray = FileAccess.get_file_as_bytes(RAW + "models/" + f)
		var hl: int = by.decode_s32(0)
		var head: Dictionary = JSON.parse_string(by.slice(4, 4 + hl).get_string_from_utf8())
		var p: int = 4 + hl + posmod(-hl, 4)
		var d: Dictionary = {}
		for k: String in head.keys():
			var len_b: int = int(head[k]) * 4
			d[k] = by.slice(p, p + len_b).to_int32_array() if k in ["i", "b"] else by.slice(p, p + len_b).to_float32_array()
			p += len_b
		var v: PackedFloat32Array = d["v"]
		var n: PackedFloat32Array = d["n"]
		var c: PackedFloat32Array = d["c"]
		var u: PackedFloat32Array = d["uv"]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		var vv: PackedVector3Array = PackedVector3Array()
		var nn: PackedVector3Array = PackedVector3Array()
		var cc: PackedColorArray = PackedColorArray()
		var uu: PackedVector2Array = PackedVector2Array()
		for q: int in v.size() / 3:
			vv.append(Vector3(v[q * 3], v[q * 3 + 1], v[q * 3 + 2]))
			nn.append(Vector3(n[q * 3], n[q * 3 + 1], n[q * 3 + 2]))
			cc.append(Color(c[q * 4], c[q * 4 + 1], c[q * 4 + 2], minf(c[q * 4 + 3] * 0.5, 1.0)))
			uu.append(Vector2(u[q * 2], u[q * 2 + 1]))
		arr[Mesh.ARRAY_VERTEX] = vv
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_COLOR] = cc
		arr[Mesh.ARRAY_TEX_UV] = uu
		arr[Mesh.ARRAY_INDEX] = d["i"]
		tris += (d["i"] as PackedInt32Array).size() / 3
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		ResourceSaver.save(m, "res://models/%s.res" % f.get_basename(), ResourceSaver.FLAG_COMPRESS)
		count += 1
	print("saved models: ", count, ", triangles: ", tris)
