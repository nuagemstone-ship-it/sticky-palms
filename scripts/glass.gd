class_name Glass
extends RefCounted
## Panes of glass for shop windows, doors and cases.

static var _solid: ShaderMaterial
static var _clear: ShaderMaterial


## A closed pane you can't look through (closed = true), or clear glass. goods: things for sale in the window.
static func pane(size: Vector3, closed: bool, goods: bool = false) -> ArrayMesh:
	var b: MeshLib = MeshLib.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			st.set_normal(Vector3(0, 0, side))
			st.set_uv(Vector2((70.0 if goods and size.x > 1.0 else 3.0) + c.x * 0.999, c.y))
			st.set_color(Color(0.4, 0.7, 0.8, 0.25))
			st.add_vertex(Vector3((c.x - 0.5) * size.x * side, c.y * size.y, side * 0.012))
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, _closed_mat() if closed else _clear_mat())
	b.box(MeshLib.at(Vector3(0, 0.03, 0)), Vector3(size.x, 0.06, 0.05), Color(0.80, 0.84, 0.88)).box(MeshLib.at(Vector3(0, size.y - 0.03, 0)), Vector3(size.x, 0.06, 0.05), Color(0.80, 0.84, 0.88))
	for s: float in [-1.0, 1.0]:
		b.box(MeshLib.at(Vector3(s * (size.x * 0.5 - 0.03), size.y * 0.5, 0)), Vector3(0.06, size.y, 0.05), Color(0.80, 0.84, 0.88))
	var f: ArrayMesh = b.mesh()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f.surface_get_arrays(0))
	m.surface_set_material(1, MeshLib.material())
	return m


static func _closed_mat() -> ShaderMaterial:
	if _solid == null:
		_solid = ShaderMaterial.new()
		_solid.shader = load("res://scripts/pane.gdshader")
	return _solid


static func _clear_mat() -> ShaderMaterial:
	if _clear == null:
		_clear = ShaderMaterial.new()
		_clear.shader = load("res://scripts/clear.gdshader")
	return _clear


## Clear glass in a slim dark frame, split into a few tall panes. Stands on the ground, middle at x = 0.
static func window(size: Vector3, parts: int) -> ArrayMesh:
	var dark: Color = Color(0.030, 0.034, 0.040)
	var b: MeshLib = MeshLib.new().gloss(0.5)
	for y: float in [0.02, size.y - 0.02]:
		b.box(MeshLib.at(Vector3(0, y, 0)), Vector3(size.x, 0.04, 0.05), dark)
	for i: int in parts + 1:
		b.box(MeshLib.at(Vector3(lerpf(-size.x * 0.5 + 0.02, size.x * 0.5 - 0.02, float(i) / parts), size.y * 0.5, 0)), Vector3(0.04 if i in [0, parts] else 0.026, size.y - 0.08, 0.05), dark)
	var m: ArrayMesh = b.mesh()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(c.x * size.x, c.y * size.y))
		st.add_vertex(Vector3((c.x - 0.5) * size.x, c.y * size.y, 0))
	st.commit(m)
	m.surface_set_material(1, _clear_mat())
	return m


static func set_clouds(t: Texture2D) -> void:
	_closed_mat().set_shader_parameter("clouds", t)
	_clear_mat().set_shader_parameter("clouds", t)


static func set_night(k: float) -> void:
	_closed_mat().set_shader_parameter("night", k)
	_clear_mat().set_shader_parameter("night", k)
