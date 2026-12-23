extends SceneTree
## Turns the .mdl files Blender wrote into models/*.res.  godot --headless -s tools/import_models.gd

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://models")
	var solids: Dictionary = {}
	if FileAccess.file_exists("res://models/solids.json"):
		solids = JSON.parse_string(FileAccess.get_file_as_string("res://models/solids.json"))
	var n: int = 0
	for f: String in DirAccess.get_files_at("res://.mdl"):
		if f.ends_with(".mdl"):
			var name: String = f.get_basename()
			var m: ArrayMesh = _load("res://.mdl/" + f, name, solids)
			ResourceSaver.save(m, "res://models/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
			n += 1
	if FileAccess.file_exists("res://.mdl/brush.png"):
		var im: Image = Image.load_from_file("res://.mdl/brush.png")
		im.convert(Image.FORMAT_RGB8)
		im.generate_mipmaps()
		ResourceSaver.save(ImageTexture.create_from_image(im), "res://models/brush.res", ResourceSaver.FLAG_COMPRESS)
	var j: FileAccess = FileAccess.open("res://models/solids.json", FileAccess.WRITE)
	j.store_string(JSON.stringify(solids, "", true))
	print(n, " models written")
	quit()


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	return f.get_buffer(n * 12).to_vector3_array()


func _load(path: String, name: String, solids: Dictionary) -> ArrayMesh:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	f.get_32()
	var n: int = f.get_32()
	var skin: bool = f.get_32() == 1
	var boxes: int = f.get_32()
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(f, n)
	a[Mesh.ARRAY_NORMAL] = _v3(f, n)
	var smooth: PackedVector3Array = _v3(f, n)
	a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
	a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
	a[Mesh.ARRAY_CUSTOM0] = smooth.to_byte_array().to_float32_array()     # the byte formats only arrive with one number on some drivers
	var fmt: int = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if skin:
		var w: PackedFloat32Array = f.get_buffer(n * 28).to_float32_array()
		var c1: PackedFloat32Array = PackedFloat32Array()
		var c2: PackedFloat32Array = PackedFloat32Array()
		for i: int in n:
			c1.append_array([w[i * 7], w[i * 7 + 1], w[i * 7 + 2], w[i * 7 + 3]])
			c2.append_array([w[i * 7 + 4], w[i * 7 + 5], w[i * 7 + 6]])
		a[Mesh.ARRAY_CUSTOM1] = c1
		a[Mesh.ARRAY_CUSTOM2] = c2
		fmt |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		fmt |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)
	m.resource_name = name
	if boxes > 0:
		var list: Array = []
		for i: int in boxes:
			var b: PackedFloat32Array = f.get_buffer(36).to_float32_array()
			list.append(Array(b).map(func(x: float) -> float: return snappedf(x, 0.0001)))
		solids[name] = list
	return m
