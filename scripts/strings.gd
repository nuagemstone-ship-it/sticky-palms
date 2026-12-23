class_name Strings
extends MeshInstance3D
## Dark fibers between a limb and its socket. They follow the pull, snap one by one and shrink back.

static var _tubes: ArrayMesh
static var _shader: Shader

var dummy: Dummy
var joint: int
var mat: ShaderMaterial
var _cut: float = 0.0
var _snapped: bool = false
var _len: float = 0.0
var _tail: Vector3 = Vector3.ZERO
var _tail2: Vector3 = Vector3.ZERO
var _t: float = 0.0


static func make(d: Dummy, j: int, _gap: float) -> Strings:
	var s: Strings = Strings.new()
	s.dummy = d
	s.joint = j
	return s


static func _build() -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var ix: PackedInt32Array = PackedInt32Array()
	const SEG: int = 12
	const SIDE: int = 4
	for i: int in 16:
		var at: int = v.size()
		for k: int in SEG + 2:      # two separate halves that meet in the middle
			var t: float = float(k) / SEG if k <= SEG / 2 else float(k - 1) / SEG
			for a: int in SIDE:
				v.append(Vector3(TAU * a / SIDE, 0.4999 if k == SEG / 2 else t, float(i)))
		for k: int in SEG + 1:
			if k == SEG / 2:
				continue
			for a: int in SIDE:
				var b: int = (a + 1) % SIDE
				var p: int = at + k * SIDE
				ix.append_array([p + a, p + b, p + SIDE + a, p + b, p + SIDE + b, p + SIDE + a])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _ready() -> void:
	if _tubes == null:
		_tubes = _build()
		_shader = load("res://shaders/strings.gdshader")
	mesh = _tubes
	top_level = true
	global_transform = Transform3D.IDENTITY
	mat = ShaderMaterial.new()
	mat.shader = _shader
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_follow(0.0)


func snap() -> void:
	_snapped = true
	_t = 0.0


func _process(dt: float) -> void:
	_t += dt
	if _snapped:
		_cut = minf(1.0, 0.15 + 0.6 * (1.0 - exp(-_t * 6.0)) + _t * 0.012)
		if _t > 20.0:
			queue_free()
			return
	_follow(dt)


func _follow(_dt: float) -> void:
	if not is_instance_valid(dummy) or dummy.parts[joint] == null or dummy.parts[Dummy.PARENT[joint]] == null:
		queue_free()
		return
	var a: Vector3 = dummy.socket(joint)
	var b: Vector3 = dummy.root(joint)
	var l: float = a.distance_to(b)
	var s: float = dummy.size
	var mid: Vector3 = (a + b) * 0.5
	var ta: Vector3 = mid
	var tb: Vector3 = mid
	if _snapped:
		# each half hangs on its own end, swings down and gets shorter
		if _len <= 0.0:
			_len = maxf(l, 0.16 * s)
			_tail = (mid - a).normalized() if l > 0.01 else Vector3.DOWN
			_tail2 = (mid - b).normalized() if l > 0.01 else Vector3.DOWN
		var hang: float = 1.0 - exp(-_t * 5.0)
		var far: float = minf(_len, 0.26) * 0.5
		ta = a + _tail.lerp(Vector3.DOWN, hang * 0.85) * far
		tb = b + _tail2.lerp(Vector3.DOWN, hang * 0.85) * far
	else:
		_len = l
	custom_aabb = AABB(a.min(b) - Vector3.ONE * 0.6, (a - b).abs() + Vector3.ONE * 1.2)
	mat.set_shader_parameter("from", a)
	mat.set_shader_parameter("to", b)
	mat.set_shader_parameter("tip_a", ta)
	mat.set_shader_parameter("tip_b", tb)
	mat.set_shader_parameter("rad", (0.050 if joint > 2 else 0.092) * s)
	mat.set_shader_parameter("thick", 0.0062 * s / (1.0 + l * 0.6) if not _snapped else 0.0052 * s)
	mat.set_shader_parameter("strain", clampf(l / maxf(dummy.limit(joint), 0.01), 0.0, 1.0) if not _snapped else 1.0)
	mat.set_shader_parameter("sag", minf(l * 0.05, 0.03) if not _snapped else 0.0)
	mat.set_shader_parameter("cut", _cut)
	mat.set_shader_parameter("time_", _t)
