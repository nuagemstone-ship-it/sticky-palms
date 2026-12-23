class_name Watch
extends Node3D
## The screen of your smartwatch: stars, money and health, and an arrow to the place you picked on the map. Tap it to open the map (wrist_map.gd).

const DIM: Color = Color(0.20, 0.23, 0.28)
var _blink: float = 0.0
static var _full: ArrayMesh
static var _hollow: ArrayMesh
var _star: Array[MeshInstance3D] = []
var _cash: Label3D
var _bar: MeshInstance3D
var _arrow: MeshInstance3D
var _far: Label3D
var _w: float
var _h: float
static var _flat: Dictionary = {}


func _ready() -> void:
	var d: Dictionary = Models.json("watch")
	var at: Array = d["at"]
	var x: Vector3 = _v(d["right"])
	var z: Vector3 = _v(d["out"])
	transform = Transform3D(Basis(x, z.cross(x), z), _v(at) + z * 0.0006)
	_w = float(d["w"])
	_h = float(d["h"])
	for i: int in 6:
		var s: MeshInstance3D = MeshInstance3D.new()
		if _full == null:
			_full = _star_mesh(0.0022)
			_hollow = _star_mesh(0.0022, 0.62)
		s.mesh = _full
		s.position = Vector3((i - 2.5) * 0.0045, 0.0108, 0)
		_add(s)
		_star.append(s)
	_cash = Fonts.label("$0", 0.0088, Color(0.93, 0.97, 1.0), 700)
	_cash.position = Vector3(0, 0.0005, 0.0002)
	add_child(_cash)
	var back: MeshInstance3D = _quad(Vector2(0.0230, 0.0030), Color(0.13, 0.16, 0.20))
	back.position = Vector3(0, -0.0110, 0)
	_add(back)
	_bar = _quad(Vector2(1.0, 0.0030), Color(0.25, 0.90, 0.48))
	_bar.position = Vector3(0, -0.0110, 0.0002)
	_add(_bar)
	_arrow = MeshInstance3D.new()
	_arrow.mesh = _arrow_mesh(0.0042)
	_arrow.material_override = flat_mat(Color(1.0, 0.84, 0.16))
	_arrow.position = Vector3(-0.0078, -0.0048, 0.0003)
	_arrow.visible = false
	_add(_arrow)
	_far = Fonts.label("", 0.0062, Color(1.0, 0.84, 0.16), 700)
	_far.position = Vector3(0.0040, -0.0048, 0.0003)
	add_child(_far)
	Game.changed.connect(refresh)
	refresh()


static func _arrow_mesh(r: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(0, 1.0, 0), Vector3(0.75, -0.80, 0), Vector3(0, -0.40, 0), Vector3(0, 1.0, 0), Vector3(0, -0.40, 0), Vector3(-0.75, -0.80, 0)]:
		st.add_vertex(p * r)
	return st.commit()


## Points the small arrow: to = the direction in the world, far = metres still to go. Nothing to point at: to = zero.
func point(to: Vector3, far: float) -> void:
	_arrow.visible = to != Vector3.ZERO
	_far.visible = _arrow.visible
	_cash.position.y = 0.0040 if _arrow.visible else 0.0005
	if not _arrow.visible:
		return
	var right: Vector3 = global_basis.x * Vector3(1, 0, 1)
	if right.length() < 0.2:
		right = global_basis.y.cross(Vector3.UP) * Vector3(1, 0, 1)
	right = right.normalized()
	var ahead: Vector3 = Vector3.UP.cross(right)
	_arrow.rotation.z = atan2(-to.dot(right), to.dot(ahead))
	var say: String = "%d m" % (roundi(far / 5.0) * 5)
	if _far.text != say:
		_far.text = say


func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _add(m: MeshInstance3D) -> void:
	add_child(m)


static func flat_mat(c: Color) -> StandardMaterial3D:
	if not _flat.has(c):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		m.disable_fog = true
		_flat[c] = m
	return _flat[c]


static func _quad(size: Vector2, c: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = flat_mat(c)
	return mi


## hole: 0 = a full star, above that only its rim.
static func _star_mesh(r: float, hole: float = 0.0) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 10:
		var a: float = PI * 0.5 - TAU * i / 10.0
		var b: float = PI * 0.5 - TAU * (i + 1) / 10.0
		var p: Vector3 = Vector3(cos(a), sin(a), 0) * (r if i % 2 == 0 else r * 0.46)
		var q: Vector3 = Vector3(cos(b), sin(b), 0) * (r if i % 2 == 1 else r * 0.46)
		for v: Vector3 in ([p * hole, p, q, p * hole, q, q * hole] if hole > 0.0 else [Vector3.ZERO, p, q]):
			st.add_vertex(v)
	return st.commit()


## Hollow: reported, they don't know it's you. White: they see you. Flashing: they lost you and search. Red: you got away, the area is still hot.
func _stars() -> void:
	var c: Color = {Law.REPORTED: Color(0.93, 0.97, 1.0), Law.SEEN: Color(1, 1, 1), Law.LOST: Color(1, 1, 1), Law.HOT: Color(1.0, 0.26, 0.22)}.get(Game.phase, Color(1, 1, 1))
	var off: bool = Game.phase == Law.LOST and fmod(_blink, 0.7) > 0.35
	for i: int in 6:
		_star[i].mesh = _hollow if Game.phase == Law.REPORTED and i < Game.stars else _full
		_star[i].material_override = flat_mat(c if i < Game.stars and not off else DIM)


func _process(dt: float) -> void:
	if Game.stars > 0 and Game.phase == Law.LOST:
		_blink += dt
		_stars()


func refresh() -> void:
	_cash.text = "$" + Fonts.number(Game.cash)
	_stars()
	var k: float = clampf(Game.health / 100.0, 0.0, 1.0)
	_bar.scale.x = maxf(0.0002, 0.0230 * k)
	_bar.position.x = -0.0115 * (1.0 - k)
	_bar.material_override = flat_mat(Color(0.25, 0.90, 0.48) if k > 0.35 else Color(1.0, 0.32, 0.28))
