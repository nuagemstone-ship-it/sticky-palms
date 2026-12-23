extends SceneTree
## Turns the output of tools/seagen.py and tools/blender/build.py (in res://tools/raw) into resources the game loads:
## res://cave/cave.scn, the water, the brush texture and res://models/*.res

const RAW := "res://tools/raw/"
const SEA := "res://tools/raw/world/"


func _init() -> void:
	var only: String = OS.get_environment("ONLY")
	if only != "models" and only != "trench":
		_cave()
		_water()
	if only != "models":
		_rock("trench")
		_rock("cave")
	if only != "cave" and only != "trench":
		_models()
	quit()


func _floats(path: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes(path).to_float32_array()


func _cave() -> void:
	var img: Image = Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, FileAccess.get_file_as_bytes(SEA + "paint.rgb"))
	img.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://cave/paint.res", ResourceSaver.FLAG_COMPRESS)
	var sh: Image = Image.create_from_data(384, 384, false, Image.FORMAT_RG8, FileAccess.get_file_as_bytes(SEA + "shore.rg"))
	ResourceSaver.save(ImageTexture.create_from_image(sh), "res://cave/shore.res", ResourceSaver.FLAG_COMPRESS)
	var ca: Image = Image.create_from_data(512, 512, false, Image.FORMAT_R8, FileAccess.get_file_as_bytes(SEA + "caustic.r8"))
	ca.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(ca), "res://cave/caustic.res", ResourceSaver.FLAG_COMPRESS)
	var bodies: Resource = Resource.new()
	bodies.set_meta("bytes", FileAccess.get_file_as_bytes(SEA + "bodies.bin"))
	ResourceSaver.save(bodies, "res://cave/bodies.res", ResourceSaver.FLAG_COMPRESS)


## The rock itself: cave = the sea, the island and its caves, trench = the world below.
func _rock(what: String) -> void:
	var heads: Array = JSON.parse_string(FileAccess.get_file_as_string(SEA + what + "_chunks.json"))
	var d: PackedFloat32Array = _floats(SEA + what + ".bin")
	var root: StaticBody3D = StaticBody3D.new()
	root.name = "Cave"
	var o: int = 0
	for h: Array in heads:
		var n: int = int(h[0])
		var v: PackedVector3Array = PackedVector3Array()
		var nn: PackedVector3Array = PackedVector3Array()
		var c: PackedColorArray = PackedColorArray()
		var a: PackedVector2Array = PackedVector2Array()
		var b: PackedVector2Array = PackedVector2Array()
		for i: int in n:
			var j: int = i - i % 3 + [0, 2, 1][i % 3]
			var k: int = o + j * 14
			v.append(Vector3(d[k], d[k + 1], d[k + 2]))
			nn.append(Vector3(d[k + 3], d[k + 4], d[k + 5]))
			c.append(Color(d[k + 6], d[k + 7], d[k + 8], d[k + 9]))
			a.append(Vector2(d[k + 10], d[k + 11]))
			b.append(Vector2(d[k + 12], d[k + 13]))
		o += n * 14
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = a
		arr[Mesh.ARRAY_TEX_UV2] = b
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = m
		mi.name = "chunk"
		mi.set_meta("corner", Vector3(h[1], h[2], h[3]))
		mi.set_meta("rooms", h[4])
		root.add_child(mi, true)
		mi.owner = root
		var solid: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		solid.backface_collision = true
		solid.set_faces(v)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = solid
		root.add_child(cs, true)
		cs.owner = root
	var ps: PackedScene = PackedScene.new()
	ps.pack(root)
	print("saved ", what, ": ", ResourceSaver.save(ps, "res://cave/%s.scn" % what, ResourceSaver.FLAG_COMPRESS))
	root.free()


func _water() -> void:
	var w: PackedFloat32Array = _floats(SEA + "water.bin")
	var props: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cave/props.json"))
	var o: int = 0
	for i: int in (props["water"] as Array).size():
		var n: int = int(props["water"][i]["n"])
		var v: PackedVector3Array = PackedVector3Array()
		var nn: PackedVector3Array = PackedVector3Array()
		var uv: PackedVector2Array = PackedVector2Array()
		for j: int in n:
			v.append(Vector3(w[o], w[o + 1], w[o + 2]))
			nn.append(Vector3.UP)
			uv.append(Vector2(w[o + 3], w[o + 4]))
			o += 5
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_TEX_UV] = uv
		var st: SurfaceTool = SurfaceTool.new()
		st.create_from_arrays(arr)
		st.index()
		ResourceSaver.save(st.commit(), "res://cave/water%d.res" % i, ResourceSaver.FLAG_COMPRESS)
	print("saved water: ", (props["water"] as Array).size())


func _models() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models"))
	var count: int = 0
	var tris: int = 0
	for f: String in DirAccess.get_files_at(RAW + "models"):
		if f.ends_with(".json"):
			var out: FileAccess = FileAccess.open("res://models/" + f, FileAccess.WRITE)
			out.store_string(FileAccess.get_file_as_string(RAW + "models/" + f))
			continue
		if not f.ends_with(".bin"):
			continue
		var by: PackedByteArray = FileAccess.get_file_as_bytes(RAW + "models/" + f)
		var hl: int = by.decode_s32(0)
		var head: Dictionary = JSON.parse_string(by.slice(4, 4 + hl).get_string_from_utf8())
		var p: int = 4 + hl + posmod(-hl, 4)
		var part: Dictionary = {}
		for k: String in head.keys():
			var len_b: int = int(head[k]) * 4
			part[k] = by.slice(p, p + len_b).to_int32_array() if k in ["i", "b"] else by.slice(p, p + len_b).to_float32_array()
			p += len_b
		var n: String = f.get_basename()
		tris += (part["i"] as PackedInt32Array).size() / 3
		count += 1
		if part.has("b"):   # your hand: left, and mirrored for the right
			for right: bool in [false, true]:
				_mesh("%s_%s" % [n, "r" if right else "l"], part, right)
		else:
			_mesh(n, part, false)
	print("saved models: ", count, ", triangles with outlines: ", tris)


func _mesh(n: String, d: Dictionary, flip: bool) -> void:
	var dv: PackedFloat32Array = d["v"]
	var dn: PackedFloat32Array = d["n"]
	var dc: PackedFloat32Array = d["c"]
	var du: PackedFloat32Array = d["uv"]
	var dt: PackedFloat32Array = d["t"]
	var di: PackedInt32Array = d["i"]
	var v: PackedVector3Array = PackedVector3Array()
	var nn: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var map: Dictionary = {}
	var s: float = -1.0 if flip else 1.0
	for t: int in di.size() / 3:
		for q: int in [0, 2, 1] if flip else [0, 1, 2]:
			var i: int = di[t * 3 + q]
			if not map.has(i):
				map[i] = v.size()
				v.append(Vector3(dv[i * 3] * s, dv[i * 3 + 1], dv[i * 3 + 2]))
				nn.append(Vector3(dn[i * 3] * s, dn[i * 3 + 1], dn[i * 3 + 2]))
				c.append(Color(dc[i * 4], dc[i * 4 + 1], dc[i * 4 + 2], minf(dc[i * 4 + 3], 2.0) * 0.5))
				uv.append(Vector2(du[i * 2], du[i * 2 + 1]))
				uv2.append(Vector2(dt[i * 2], dt[i * 2 + 1]))
			idx.append(map[i])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	if d.has("w"):   # skin that follows bones
		var bo: PackedInt32Array = PackedInt32Array()
		var we: PackedFloat32Array = PackedFloat32Array()
		bo.resize(v.size() * 4)
		we.resize(v.size() * 4)
		for i: int in map.keys():
			for q: int in 4:
				bo[int(map[i]) * 4 + q] = (d["b"] as PackedInt32Array)[i * 4 + q]
				we[int(map[i]) * 4 + q] = (d["w"] as PackedFloat32Array)[i * 4 + q]
		arr[Mesh.ARRAY_BONES] = bo
		arr[Mesh.ARRAY_WEIGHTS] = we
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	ResourceSaver.save(m, "res://models/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
