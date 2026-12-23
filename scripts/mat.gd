class_name Mat
extends RefCounted
## Shared materials and models, so the headset draws as few different things as possible.

static var _solid: ShaderMaterial
static var _ground: ShaderMaterial
static var _ink: ShaderMaterial
static var _models: Dictionary = {}
static var _solids: Dictionary = {}
static var _font: Font


static var _brush: Texture2D


static func brush() -> Texture2D:
	if _brush == null:
		_brush = load("res://models/brush.res")
	return _brush


static var _shaders: Dictionary = {}


static func fresh(shader: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	if not _shaders.has(shader):
		_shaders[shader] = load("res://shaders/%s.gdshader" % shader)
	m.shader = _shaders[shader]
	m.set_shader_parameter("brush", brush())
	return m


static func ink() -> ShaderMaterial:
	if _ink == null:
		_ink = fresh("ink")
	return _ink


static func solid() -> ShaderMaterial:
	if _solid == null:
		_solid = fresh("solid")
		_solid.next_pass = ink()
	return _solid


static var _shade: ShaderMaterial
static var _plain: ShaderMaterial


## Without an outline, for small things.
static func plain() -> ShaderMaterial:
	if _plain == null:
		_plain = fresh("solid")
	return _plain


## For weapons you still have to earn: only a dark shape.
static func shade() -> ShaderMaterial:
	if _shade == null:
		_shade = fresh("solid")
		_shade.set_shader_parameter("dim", 0.16)
		_shade.next_pass = ink()
	return _shade


## An own copy, for things that change colour or glow.
static func solid_own() -> ShaderMaterial:
	var m: ShaderMaterial = fresh("solid")
	m.next_pass = ink()
	return m


static func ground() -> ShaderMaterial:
	if _ground == null:
		_ground = fresh("ground")
	return _ground


static func model(n: String) -> Mesh:
	if not _models.has(n):
		var p: String = "res://models/%s.res" % n
		_models[n] = load(p) if ResourceLoader.exists(p) else null
		if _models[n] == null:
			push_warning("no model " + n)
	return _models[n]


static func node(n: String, own: bool = false) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = model(n)
	m.material_override = solid_own() if own else solid()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## The boxes a model was built with, as collision shapes on body. Returns how many.
static func collide(body: CollisionObject3D, n: String, at: Transform3D = Transform3D.IDENTITY) -> int:
	if _solids.is_empty():
		_solids = JSON.parse_string(FileAccess.get_file_as_string("res://models/solids.json"))
	var list: Array = _solids.get(n, [])
	for b: Array in list:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var s: BoxShape3D = BoxShape3D.new()
		s.size = Vector3(b[3], b[4], b[5]) * 2.0
		cs.shape = s
		var e: Vector3 = Vector3(b[6], b[7], b[8])
		cs.transform = at * Transform3D(Basis(Vector3.BACK, e.z) * Basis(Vector3.UP, e.y) * Basis(Vector3.RIGHT, e.x), Vector3(b[0], b[1], b[2]))
		body.add_child(cs)
	return list.size()


static func text(s: String, height: float, color: Color = Color(0.98, 0.95, 0.88), outline: float = 0.22) -> Label3D:
	var l: Label3D = Label3D.new()
	if _font == null and ResourceLoader.exists("res://fonts/label.res"):
		_font = load("res://fonts/label.res")
	if _font != null:
		l.font = _font
	l.text = s
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.outline_size = int(64 * outline)
	l.modulate = color
	l.outline_modulate = Color(0.08, 0.06, 0.09)
	l.double_sided = false
	l.shaded = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


static var _merged: Dictionary = {}


## Several models at fixed places as one: one thing to draw instead of five.
static func merged(key: String, list: Array) -> ArrayMesh:
	if _merged.has(key):
		return _merged[key]
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var u: PackedVector2Array = PackedVector2Array()
	var o: PackedFloat32Array = PackedFloat32Array()
	for m: Array in list:
		var me: ArrayMesh = model(m[0])
		if me == null:
			continue
		var a: Array = me.surface_get_arrays(0)
		v.append_array(Transform3D(Basis.IDENTITY, m[1]) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		n.append_array(a[Mesh.ARRAY_NORMAL])
		c.append_array(a[Mesh.ARRAY_COLOR])
		u.append_array(a[Mesh.ARRAY_TEX_UV])
		o.append_array(a[Mesh.ARRAY_CUSTOM0])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_CUSTOM0] = o
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_merged[key] = mesh
	return mesh
