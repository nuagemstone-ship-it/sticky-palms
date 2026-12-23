extends SceneTree
## Turns the output of tools/citygen.py and tools/blender/build.py (in res://tools/raw) into resources the game loads:
## res://city/*.res and res://models/*.res.    ONLY=models or ONLY=city does just that half, ONLY=layout the city without its pictures.

const RAW := "res://tools/raw/"


func _init() -> void:
	var only: String = OS.get_environment("ONLY")
	if only == "ways":
		_ways()
		quit()
		return
	if only != "models":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://city"))
		if only != "layout":
			_looks()
		_maps()
		_city()
		_ways()
	if only != "city" and only != "layout":
		_models()
		_acts()
	quit()


## The sixteen materials (tools/matter.py) and the clouds (tools/sky.c).
func _looks() -> void:
	var by: PackedByteArray = FileAccess.get_file_as_bytes(RAW + "matter.rgba")
	for i: int in 16:
		var img: Image = Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, by.slice(i * 1048576, (i + 1) * 1048576))
		img.generate_mipmaps()
		img.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
		ResourceSaver.save(img, "res://city/matter_%d.res" % i, ResourceSaver.FLAG_COMPRESS)
	var sky: Image = Image.create_from_data(1536, 1536, false, Image.FORMAT_RGB8, FileAccess.get_file_as_bytes(RAW + "sky.rgb"))
	sky.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(sky), "res://city/sky.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(512, 512, true, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(RAW + "leaves.rgba"))), "res://city/leaves.res", ResourceSaver.FLAG_COMPRESS)


func _map(n: String, w: int, h: int, f: Image.Format, mips: bool) -> void:
	var img: Image = Image.create_from_data(w, h, false, f, FileAccess.get_file_as_bytes(RAW + "city/" + n + (".rg" if f == Image.FORMAT_RG8 else (".rgba" if f == Image.FORMAT_RGBA8 else ".rgb"))))
	if mips:
		img.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://city/%s.res" % n, ResourceSaver.FLAG_COMPRESS)


func _maps() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RAW + "city/city.json"))
	_map("wall_day", int(j["atlas"][0]), int(j["atlas"][1]), Image.FORMAT_RG8, false)
	_map("wall_night", int(j["atlas"][0]), int(j["atlas"][1]), Image.FORMAT_RGB8, false)
	_map("top_day", 2048, 2048, Image.FORMAT_RG8, true)
	_map("top_night", 1024, 1024, Image.FORMAT_RGB8, true)
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(512, 512, false, Image.FORMAT_RH, FileAccess.get_file_as_bytes(RAW + "city/shore.rh"))), "res://city/shore.res", ResourceSaver.FLAG_COMPRESS)
	_map("roofs", 512, 512, Image.FORMAT_RG8, false)
	_map("room_light", int(j["room_atlas"][0]), int(j["room_atlas"][1]), Image.FORMAT_RGBA8, false)
	_map("drain_light", int(j["drain_atlas"][0]), int(j["drain_atlas"][1]), Image.FORMAT_RGBA8, false)
	for a: Array in [["help", 1600, 900, Image.FORMAT_RGB8], ["move", 1500, 840, Image.FORMAT_RGB8], ["guns", 1500, 840, Image.FORMAT_RGB8], ["fps", 720, 420, Image.FORMAT_RGB8], ["bed", 720, 420, Image.FORMAT_RGB8], ["graffiti", 2048, 1024, Image.FORMAT_RGBA8], ["icons", 1024, 1024, Image.FORMAT_RGBA8], ["papermap", 2048, 1600, Image.FORMAT_RGB8], ["wallart", 2048, 1792, Image.FORMAT_RGB8]]:   # made by tools/screens.py
		var img: Image = Image.create_from_data(a[1], a[2], false, a[3], FileAccess.get_file_as_bytes(RAW + "screens/" + a[0] + (".rgba" if a[3] == Image.FORMAT_RGBA8 else ".rgb")))
		img.generate_mipmaps()
		if a[0] in ["papermap", "wallart"]:   # big ones stay small in memory
			img.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
			ResourceSaver.save(img, "res://city/%s.res" % a[0], ResourceSaver.FLAG_COMPRESS)
			continue
		ResourceSaver.save(ImageTexture.create_from_image(img), "res://city/screen_%s.res" % a[0], ResourceSaver.FLAG_COMPRESS)


func _city() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RAW + "city/city.json"))
	var f: FileAccess = FileAccess.open(RAW + "city/mesh.bin", FileAccess.READ)
	var root: Node3D = Node3D.new()
	root.name = "City"
	for h: Dictionary in j["heads"]:
		var n: int = int(h["v"])
		var w: int = int(h["w"])
		var d: PackedFloat32Array = f.get_buffer(n * w * 4).to_float32_array()
		var idx: PackedInt32Array = f.get_buffer(int(h["i"]) * 4).to_int32_array()
		var v: PackedVector3Array = PackedVector3Array()
		var nn: PackedVector3Array = PackedVector3Array()
		var c: PackedColorArray = PackedColorArray()
		var a: PackedVector2Array = PackedVector2Array()
		var b: PackedVector2Array = PackedVector2Array()
		var e: PackedFloat32Array = PackedFloat32Array()
		for q: PackedVector3Array in [v, nn]:
			q.resize(n)
		for i: int in n:
			var k: int = i * w
			v[i] = Vector3(d[k], d[k + 1], d[k + 2])
			nn[i] = Vector3(d[k + 3], d[k + 4], d[k + 5])
			c.append(Color(d[k + 6], d[k + 7], d[k + 8], d[k + 9]))
			a.append(Vector2(d[k + 10], d[k + 11]))
			b.append(Vector2(d[k + 12], d[k + 13]))
			if w > 14:
				# four bytes packed into two numbers: this renderer only passes on the first byte of an RGBA8 channel
				for q: int in 2:
					e.append(float(clampi(roundi(d[k + 14 + q * 2] * 255.0), 0, 255) + 256 * clampi(roundi(d[k + 15 + q * 2] * 255.0), 0, 255)))
		var kind: String = h["kind"]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = c
		var lines: bool = kind.ends_with("lines")
		if lines:
			idx = PackedInt32Array(range(n))
		else:
			arr[Mesh.ARRAY_NORMAL] = nn
		if not lines and kind != "ground" and kind != "beach":
			arr[Mesh.ARRAY_TEX_UV] = a
		if not lines and kind != "ground" and kind != "beach" and kind != "sea":
			arr[Mesh.ARRAY_TEX_UV2] = b
		arr[Mesh.ARRAY_INDEX] = idx
		var flags: int = 0
		if w > 14:
			arr[Mesh.ARRAY_CUSTOM0] = e
			flags = Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if kind != "drainwater" and not lines:
			flags |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES if lines else Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = m
		mi.name = "%s_%d_%d" % [kind, int(h["key"][0]), int(h["key"][1])]
		mi.set_meta("kind", kind)
		mi.set_meta("key", Vector2i(int(h["key"][0]), int(h["key"][1])))
		root.add_child(mi)
		mi.owner = root
	for part: String in ["beach"]:   # the sand you can stand on
		var body: StaticBody3D = StaticBody3D.new()
		body.name = part + "_solid"
		var pts: PackedVector3Array = PackedVector3Array()
		var fl: PackedFloat32Array = FileAccess.get_file_as_bytes(RAW + "city/%s_solid.bin" % part).to_float32_array()
		for i: int in fl.size() / 3:
			pts.append(Vector3(fl[i * 3], fl[i * 3 + 1], fl[i * 3 + 2]))
		root.add_child(body)
		body.owner = root
		var sh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(pts)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
		cs.owner = root
	var ps: PackedScene = PackedScene.new()
	ps.pack(root)
	print("saved city: ", ResourceSaver.save(ps, "res://city/city.scn", ResourceSaver.FLAG_COMPRESS), " ", root.get_child_count(), " parts")
	root.free()
	var box: Resource = Resource.new()   # boxes: middle, size and turn, area by area
	box.set_meta("boxes", FileAccess.get_file_as_bytes(RAW + "city/solids.bin").to_float32_array())
	box.set_meta("areas", j["solids"])
	ResourceSaver.save(box, "res://city/solids.res", ResourceSaver.FLAG_COMPRESS)
	j.erase("heads")
	j.erase("solids")
	var out: FileAccess = FileAccess.open("res://city/city.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(j))


## Free ground for people and cops (tools/ways.py): pavements and streets apart, because crossing a street costs more.
func _ways() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RAW + "city/ways.json"))
	var all: PackedVector3Array = PackedVector3Array()
	for a: Array in j["v"]:
		all.append(Vector3(float(a[0]), float(a[1]), float(a[2])))
	for k: String in ["walk", "road"]:
		var m: NavigationMesh = NavigationMesh.new()
		m.cell_size = 0.1
		m.cell_height = 0.1
		var v: PackedVector3Array = PackedVector3Array()
		var used: Dictionary = {}
		var polys: Array[PackedInt32Array] = []
		for p: Array in j[k]:
			var q: PackedInt32Array = PackedInt32Array()
			for i: Variant in p:
				if not used.has(int(i)):
					used[int(i)] = v.size()
					v.append(all[int(i)])
				q.append(used[int(i)])
			polys.append(q)
		m.vertices = v
		for q: PackedInt32Array in polys:
			m.add_polygon(q)
		ResourceSaver.save(m, "res://city/ways_%s.res" % k, ResourceSaver.FLAG_COMPRESS)
	var s: Resource = Resource.new()
	s.set_meta("at", FileAccess.get_file_as_bytes(RAW + "city/spots.bin").to_float32_array())
	ResourceSaver.save(s, "res://city/spots.res", ResourceSaver.FLAG_COMPRESS)
	print("saved ways")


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
		if n in ["hand", "sleeve"]:   # left, and mirrored for the right
			for right: bool in [false, true]:
				_mesh("%s_%s" % [n, "r" if right else "l"], part, -1, right)
		else:
			_mesh(n, part, -1, false)
	print("saved models: ", count, ", triangles: ", tris)


## How people move (tools/acts.py): one row of bones per frame.
func _acts() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RAW + "city/acts.json"))
	var by: PackedByteArray = FileAccess.get_file_as_bytes(RAW + "city/acts.bin")
	ResourceSaver.save(Image.create_from_data(int(j["w"]), int(j["h"]), false, Image.FORMAT_RGBAH, by), "res://models/acts.res", ResourceSaver.FLAG_COMPRESS)
	var out: FileAccess = FileAccess.open("res://models/acts.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(j))


func _mesh(n: String, d: Dictionary, bone: int, flip: bool) -> void:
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
		if bone >= 0 and (d["b"] as PackedInt32Array)[di[t * 3] * 4] != bone:
			continue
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
	if d.has("k"):   # people: two bones and the share of the first, moved by the graphics chip
		var dk: PackedFloat32Array = d["k"]
		var cu: PackedFloat32Array = PackedFloat32Array()
		cu.resize(v.size() * 2)
		for i: int in map.keys():
			cu[int(map[i]) * 2] = dk[i * 2]
			cu[int(map[i]) * 2 + 1] = dk[i * 2 + 1]
		arr[Mesh.ARRAY_CUSTOM0] = cu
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
	if v.is_empty():
		return
	var m: ArrayMesh = ArrayMesh.new()
	var flags: int = Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if d.has("k") else 0
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags | (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if v.size() > 300 and not d.has("w") else 0))
	ResourceSaver.save(m, "res://models/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
