class_name BodyMesh
extends MeshInstance3D
## Draws one black and white body from 15 bone poses. Dummies set them from physics, you from your headset and hands.

const BONES: int = 15
const PARENT: Array[int] = [-1, 0, 1, 1, 3, 4, 1, 6, 7]
const D_L: Vector3 = Vector3(-0.60, -0.80, 0.0)     ## which way the arms point in the rest pose
const D_R: Vector3 = Vector3(0.60, -0.80, 0.0)
const SHOULDER: Vector3 = Vector3(0.128, 0.352, 0.0)
const UPPER: float = 0.27
const LOWER: float = 0.26
const PALM: float = 0.592                           ## middle of the palm, measured down the arm

static var _sh: Dictionary = {}

var coat: ShaderMaterial
var flesh: MeshInstance3D            ## the dark inside, only drawn once you can see into the body
var bones: MeshInstance3D            ## the skeleton, same
var guts: MeshInstance3D             ## the organs that are still inside
var opened: bool = false
var _mats: Array[ShaderMaterial] = []
var _all: Array[ShaderMaterial] = []
var _xray: bool = false
var ink: ShaderMaterial
var rows: PackedVector4Array = PackedVector4Array()
var joints: PackedVector4Array = PackedVector4Array()
var marks_a: PackedVector4Array = PackedVector4Array()
var marks_b: PackedVector4Array = PackedVector4Array()
var marks: int = 0
var _mark_next: int = 0


static func dir(side: int) -> Vector3:
	return D_L if side < 0 else D_R


static func shoulder(side: int) -> Vector3:
	return Vector3(SHOULDER.x * side, SHOULDER.y, 0.0)


## A spot on the arm in the rest pose.
static func on_arm(side: int, down: float) -> Vector3:
	return shoulder(side) + dir(side) * down


## Where every joint sits in the rest pose. Index = the child bone.
static func joint_at(b: int) -> Vector3:
	match b:
		1: return Vector3(0, 0.185, 0)
		2: return Vector3(0, 0.410, 0)
		3: return on_arm(-1, 0.0)
		4: return on_arm(-1, UPPER)
		5: return on_arm(-1, UPPER + LOWER)
		6: return on_arm(1, 0.0)
		7: return on_arm(1, UPPER)
		8: return on_arm(1, UPPER + LOWER)
	return Vector3.ZERO


static func _shader(n: String) -> Shader:
	if not _sh.has(n):
		_sh[n] = load("res://shaders/%s.gdshader" % n)
	return _sh[n]


static func _mat(n: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader(n)
	m.set_shader_parameter("brush", Mat.brush())
	return m


func _init() -> void:
	Flesh.prepare()
	mesh = Flesh.skin_mesh
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coat = _mat("body")
	ink = _mat("body_ink")
	coat.next_pass = ink
	material_override = coat
	_mats = [coat, ink]
	_all = [coat, ink]
	rows.resize(BONES * 3)
	joints.resize(BONES)
	marks_a.resize(24)
	marks_b.resize(24)
	for i: int in BONES:
		set_bone(i, Transform3D.IDENTITY)
		joints[i] = Vector4(1, 0, 0, 0)


## From now on you can see what is under the skin.
func open_up() -> void:
	if opened:
		return
	opened = true
	_inner()


func _inner() -> void:
	if flesh != null:
		return
	coat.shader = _shader("body_open")
	flesh = MeshInstance3D.new()
	flesh.mesh = mesh
	flesh.material_override = _mat("flesh")
	bones = MeshInstance3D.new()
	bones.mesh = Flesh.bone_mesh if _own_bones == null else _own_bones
	bones.material_override = _mat("skeleton")
	for m: MeshInstance3D in [flesh, bones]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = custom_aabb
		add_child(m)
		_mats.append(m.material_override)
	_send_marks()
	show_pose()


## The x-ray view needs the skeleton even in a body without a scratch.
func set_xray(on: bool) -> void:
	if on == _xray:
		return
	_xray = on
	if on:
		_inner()
	elif not opened and flesh != null:
		flesh.queue_free()
		bones.queue_free()
		flesh = null
		bones = null
		_mats = [coat, ink]
		coat.shader = _shader("body")


## Bodies made in advance, so a cut does not have to wait for them.
static var spares: Array[BodyMesh] = []


static func take_spare() -> BodyMesh:
	if spares.is_empty():
		return BodyMesh.new()
	return spares.pop_back()


static func keep_spares() -> void:
	if spares.size() < 6:
		var b: BodyMesh = BodyMesh.new()
		b.open_up()
		spares.append(b)


var _own_bones: ArrayMesh = null


## After a cut a body has its own meshes.
func wear(skin_: ArrayMesh, bones_: ArrayMesh) -> void:
	mesh = skin_
	if flesh != null:
		flesh.mesh = skin_
	if bones_ != null:
		wear_bones(bones_)


## Which organs are still inside. null = none.
func wear_guts(m: ArrayMesh) -> void:
	if guts == null:
		if m == null:
			return
		guts = MeshInstance3D.new()
		var mat: ShaderMaterial = _mat("skeleton")
		mat.set_shader_parameter("soft", 1.0)
		guts.material_override = mat
		guts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		guts.custom_aabb = custom_aabb
		add_child(guts)
		_mats.append(mat)
		_send_marks()
		show_pose()
	guts.mesh = m
	guts.visible = m != null


func wear_bones(bones_: ArrayMesh) -> void:
	_own_bones = bones_
	if bones != null:
		bones.mesh = bones_


func set_bone(i: int, t: Transform3D) -> void:
	var b: Basis = t.basis
	rows[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, t.origin.x)
	rows[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, t.origin.y)
	rows[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, t.origin.z)


func get_bone(i: int) -> Transform3D:
	var a: Vector4 = rows[i * 3]
	var b: Vector4 = rows[i * 3 + 1]
	var c: Vector4 = rows[i * 3 + 2]
	return Transform3D(Basis(Vector3(a.x, b.x, c.x), Vector3(a.y, b.y, c.y), Vector3(a.z, b.z, c.z)), Vector3(a.w, b.w, c.w))


## Fingers bend towards the palm. hand = pose of the hand bone, curl 0 open .. 1 fist.
func set_fingers(side: int, hand: Transform3D, curl: Array) -> void:
	var f: int = 9 if side < 0 else 12
	var d: Vector3 = dir(side)
	var axis: Vector3 = Vector3(0, 0, 1)                      # fingers hinge around the line across the palm
	var base: Array[Vector3] = [on_arm(side, 0.605) + Vector3(0, 0, -0.027), on_arm(side, 0.605) + Vector3(0, 0, 0.027), on_arm(side, 0.545) + Vector3(0, 0, -0.036)]
	for k: int in 3:
		var ang: float = float(curl[k]) * (1.75 if k < 2 else 1.0) * -side
		var ax: Vector3 = axis if k < 2 else (d + Vector3(0, 0, -0.2)).normalized()
		var r: Basis = Basis(ax, ang)
		set_bone(f + k, hand * Transform3D(r, base[k] - r * base[k]))


## kind 0 hole, 1 cut, 2 soot, 3 torn open, 4 a socket something was ripped out of. Points are in the rest pose.
## Openings keep the first ten places, so a hail of bullets never closes them again. Returns the place.
func add_mark(a: Vector3, b: Vector3, radius: float, kind: int, place: int = -1) -> int:
	var i: int = place
	if i < 0:
		if kind >= 3:
			i = _open_next
			_open_next = (_open_next + 1) % 10
		else:
			i = 10 + _mark_next
			_mark_next = (_mark_next + 1) % 14
	marks_a[i] = Vector4(a.x, a.y, a.z, radius)
	marks_b[i] = Vector4(b.x, b.y, b.z, float(kind))
	marks = maxi(marks, i + 1)
	if kind >= 3:
		open_up()
	_send_marks()
	return i


var _open_next: int = 0


func _send_marks() -> void:
	for m: ShaderMaterial in _mats:
		if m != ink:
			m.set_shader_parameter("marks_a", marks_a)
			m.set_shader_parameter("marks_b", marks_b)
			m.set_shader_parameter("marks", marks)


func copy_marks(from: BodyMesh) -> void:
	marks_a = from.marks_a.duplicate()
	marks_b = from.marks_b.duplicate()
	marks = from.marks
	_mark_next = from._mark_next
	_open_next = from._open_next
	_send_marks()


## Sends the poses to the graphics chip.
func show_pose() -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bones", rows)
		m.set_shader_parameter("joints", joints)


func fit(lo: Vector3, hi: Vector3) -> void:
	custom_aabb = AABB(lo, hi - lo)
	if flesh != null:
		flesh.custom_aabb = custom_aabb
		bones.custom_aabb = custom_aabb
		if guts != null:
			guts.custom_aabb = custom_aabb
