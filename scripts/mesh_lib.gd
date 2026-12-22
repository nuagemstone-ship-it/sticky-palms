class_name MeshLib
extends RefCounted
## Small shapes built in code, text and splashes. The real models come from Blender, see models.gd.
## Colour alpha = how much it glows.

static var _mat: ShaderMaterial
var _v: PackedVector3Array = PackedVector3Array()
var _n: PackedVector3Array = PackedVector3Array()
var _c: PackedColorArray = PackedColorArray()
var _uv: PackedVector2Array = PackedVector2Array()
var _part: PackedInt32Array = PackedInt32Array()
var _part_id: int = 0
var shine: float = 0.0   ## 0 matte, 1 polished metal or crystal; applies to shapes added after you set it


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://scripts/prop.gdshader")
	return _mat


static func matte(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


static func glow(c: Color, amount: float = 0.7) -> Color:
	return Color(c.r, c.g, c.b, amount)


func tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, col: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		var s: Vector3 = b
		b = c
		c = s
		n = -n
	n = n.normalized()
	for p: Vector3 in [a, b, c]:
		_v.append(p)
		_n.append(n)
		_c.append(col)
		_uv.append(Vector2(shine, 0))
		_part.append(_part_id)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, col: Color) -> void:
	tri(a, b, c, inside, col)
	tri(a, c, d, inside, col)


func box(xf: Transform3D, size: Vector3, col: Color) -> MeshLib:
	_part_id += 1
	var h: Vector3 = size * 0.5
	var o: Vector3 = xf.origin
	for ax: int in 3:
		for s: float in [-1.0, 1.0]:
			var u: int = (ax + 1) % 3
			var w: int = (ax + 2) % 3
			var p: Array[Vector3] = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var l: Vector3 = Vector3.ZERO
				l[ax] = s * h[ax]
				l[u] = q.x * h[u]
				l[w] = q.y * h[w]
				p.append(xf * l)
			quad(p[0], p[1], p[2], p[3], o, col)
	return self


## Tapered tube from a to b. r1 = 0 makes a cone.
func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color) -> MeshLib:
	_part_id += 1
	var ax: Vector3 = (b - a).normalized()
	var u: Vector3 = ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w: Vector3 = ax.cross(u)
	var mid: Vector3 = (a + b) * 0.5
	for i: int in sides:
		var t0: float = TAU * i / sides
		var t1: float = TAU * (i + 1) / sides
		var d0: Vector3 = u * cos(t0) + w * sin(t0)
		var d1: Vector3 = u * cos(t1) + w * sin(t1)
		quad(a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1, mid, col)
		tri(a, a + d0 * r0, a + d1 * r0, mid, col)
		tri(b, b + d0 * r1, b + d1 * r1, mid, col)
	return self


func gloss(v: float) -> MeshLib:
	shine = v
	return self


func mesh() -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	var packed: PackedColorArray = PackedColorArray()
	for c: Color in _c:   # the shader squares colours again, which keeps dark tones smooth
		packed.append(Color(sqrt(maxf(c.r, 0.0)), sqrt(maxf(c.g, 0.0)), sqrt(maxf(c.b, 0.0)), c.a * 0.5))
	arr[Mesh.ARRAY_COLOR] = packed
	arr[Mesh.ARRAY_TEX_UV] = _uv
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material())
	return m


func node() -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh()
	return mi


static func at(p: Vector3, scale: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), p)


## Basis whose Y axis points along n.
static func up_basis(n: Vector3, spin: float = 0.0) -> Basis:
	var y: Vector3 = n.normalized()
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y)).rotated(y, spin)


## Words in the game's clean font.
static func text(s: String, size: float, col: Color = Color(1, 1, 1)) -> Label3D:
	return Fonts.label(s, size * 0.86, col, 700)


static var _bit_mats: Dictionary = {}


## A quick burst of little chunks.
static func burst(parent: Node, at: Vector3, dir: Vector3, n: int, col: Color, size: float, speed: float, fall: float = 8.0, life: float = 0.7) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.0, 0.8, 0.7) * size
	if not _bit_mats.has(col):
		var mt: StandardMaterial3D = StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = col
		_bit_mats[col] = mt
	bm.material = _bit_mats[col]
	p.mesh = bm
	p.amount = n
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = life
	p.direction = dir
	p.spread = 50.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.angular_velocity_max = 500.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.5
	p.gravity = Vector3(0, -fall, 0)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	parent.get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)
