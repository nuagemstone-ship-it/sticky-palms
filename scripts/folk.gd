class_name Folk
extends Node3D
## Draws everybody in the city with a handful of draw calls: three meshes (near, middle, far), a thin outline and shadows.
## It knows nothing about what people think; crowd.gd tells it where they are and which movement they are in.

const MAX: int = 64             ## people at once
const WIDE: int = 16            ## numbers per person, times four
const NEAR: float = 11.0
const MID: float = 30.0
const FAR: float = 95.0

var acts: Dictionary = {}       ## name of a movement -> where it starts, how long it is, how fast it walks
var joints: Array[Vector3] = []
var free: Array[int] = []
var data: PackedFloat32Array = PackedFloat32Array()        ## what the graphics chip reads about everybody
var bones: PackedFloat32Array = PackedFloat32Array()       ## bones of people lying about, moved by physics
var at: Array[Transform3D] = []
var on: PackedByteArray = PackedByteArray()
var low: PackedByteArray = PackedByteArray()               ## no shadow like a standing person: lying down or in the air
var _raw: PackedFloat32Array = PackedFloat32Array()        # every movement once more, for working out where a hand is
var _who: ImageTexture
var _live: ImageTexture
var _mats: Array[ShaderMaterial] = []
var _sets: Array[MultiMesh] = []                           # near, middle, far, outline
var _shade: MultiMesh
var _live_dirty: bool = true
const BONES: int = 16
const LIVE: int = 24            ## how many can be moved by physics at once


func _ready() -> void:
	var j: Dictionary = Models.json("acts")
	acts = j["acts"]
	for a: Array in j["joints"]:
		joints.append(Vector3(float(a[0]), float(a[1]), float(a[2])))
	var img: Image = load("res://models/acts.res")
	var full: Image = img.duplicate()
	full.convert(Image.FORMAT_RGBAF)
	_raw = full.get_data().to_float32_array()
	data.resize(MAX * WIDE * 4)
	bones.resize(LIVE * BONES * 12)
	on.resize(MAX)
	low.resize(MAX)
	for i: int in MAX:
		at.append(Transform3D.IDENTITY)
		free.append(MAX - 1 - i)
	_who = ImageTexture.create_from_image(Image.create_from_data(WIDE, MAX, false, Image.FORMAT_RGBAF, data.to_byte_array()))
	_live = ImageTexture.create_from_image(Image.create_from_data(BONES * 3, LIVE, false, Image.FORMAT_RGBAF, bones.to_byte_array()))
	var maps: Dictionary = {"acts": ImageTexture.create_from_image(img), "live": _live, "who": _who, "acts_size": Vector2(img.get_width(), img.get_height()), "clouds": load("res://city/sky.res"),
		"top_day": load("res://city/top_day.res"), "top_night": load("res://city/top_night.res"), "roofs": load("res://city/roofs.res")}
	for n: String in ["people", "people_ink"]:
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://scripts/%s.gdshader" % n)
		for k: String in maps.keys():
			m.set_shader_parameter(k, maps[k])
		_mats.append(m)
	for n: String in ["near", "mid", "far", "ink"]:
		_sets.append(_many(Models.raw_mesh("folk_" + ("near" if n == "ink" else n)), _mats[1 if n == "ink" else 0]))
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	q.orientation = PlaneMesh.FACE_Y
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://scripts/person_shadow.gdshader")
	sm.set_shader_parameter("top_day", maps["top_day"])
	sm.set_shader_parameter("roofs", maps["roofs"])
	_mats.append(sm)
	_shade = _many(q, sm)


func _many(mesh: Mesh, mat: Material) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 200, 1000))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func set_night(k: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("night", k)


# --- people come and go -----------------------------------------------------------

func add(look: Dictionary) -> int:
	if free.is_empty():
		return -1
	var i: int = free.pop_back()
	on[i] = 1
	low[i] = 0
	dress(i, look)
	var o: int = i * WIDE * 4
	for k: int in 32:
		data[o + k] = 0.0
	data[o + 7] = float(look["head"])
	mood(i, 1.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0, 0.3)
	return i


func remove(i: int) -> void:
	on[i] = 0
	free.append(i)


func dress(i: int, look: Dictionary, held: String = "") -> void:
	var r: PackedFloat32Array = Looks.row(look, held)
	var o: int = i * WIDE * 4 + 32
	for k: int in 32:
		data[o + k] = r[k]


## Which row of bones: a movement and how far into it, 0 to 1. Below zero: a place in "live".
func frame(act: String, t: float) -> float:
	var a: Dictionary = acts[act]
	var n: float = float(a["n"])
	return float(a["at"]) + (fposmod(t, 1.0) * n if a["loop"] else clampf(t, 0.0, 1.0) * (n - 1.0))


func pose(i: int, a: float, b: float, mix_: float) -> void:
	var o: int = i * WIDE * 4
	data[o] = a
	data[o + 1] = b
	data[o + 2] = mix_


func look_to(i: int, yaw: float, pitch: float) -> void:
	var o: int = i * WIDE * 4 + 4
	data[o] = yaw
	data[o + 1] = pitch


func blink_white(i: int, k: float) -> void:
	data[i * WIDE * 4 + 6] = k


## The face: eyes open, brows up, brows angry (+) or sad (-), looking sideways and up, mouth wide, open, smile (+) or frown (-).
func mood(i: int, eyes: float, up: float, tilt: float, gx: float, gy: float, wide: float, open: float, smile: float) -> void:
	var o: int = i * WIDE * 4 + 8
	data[o] = eyes
	data[o + 1] = up
	data[o + 2] = tilt
	data[o + 3] = gx
	data[o + 4] = gy
	data[o + 5] = wide
	data[o + 6] = open
	data[o + 7] = smile


## Bones of somebody moved by physics, relative to where they are drawn.
func set_live(slot: int, bone: int, t: Transform3D) -> void:
	var o: int = (slot * BONES + bone) * 12
	bones[o] = t.basis.x.x
	bones[o + 1] = t.basis.y.x
	bones[o + 2] = t.basis.z.x
	bones[o + 3] = t.origin.x
	bones[o + 4] = t.basis.x.y
	bones[o + 5] = t.basis.y.y
	bones[o + 6] = t.basis.z.y
	bones[o + 7] = t.origin.y
	bones[o + 8] = t.basis.x.z
	bones[o + 9] = t.basis.y.z
	bones[o + 10] = t.basis.z.z
	bones[o + 11] = t.origin.z
	_live_dirty = true


## How a bone has moved away from how the body was built, in the person's own space.
func bone_at(i: int, bone: int) -> Transform3D:
	var o: int = i * WIDE * 4
	var a: Transform3D = _bone(data[o], bone)
	if data[o + 2] > 0.5:
		a = _bone(data[o + 1], bone)
	return a


func _bone(row: float, bone: int) -> Transform3D:
	var src: PackedFloat32Array = bones if row < -0.5 else _raw
	var o: int = ((int(-row - 0.5) if row < -0.5 else int(row + 0.5)) * BONES + bone) * 12
	return Transform3D(Basis(Vector3(src[o], src[o + 4], src[o + 8]), Vector3(src[o + 1], src[o + 5], src[o + 9]), Vector3(src[o + 2], src[o + 6], src[o + 10])), Vector3(src[o + 3], src[o + 7], src[o + 11]))


## Where a joint is in the world.
func joint(i: int, bone: int) -> Vector3:
	return at[i] * (bone_at(i, bone) * joints[bone])


# --- drawing -----------------------------------------------------------------------

func draw(eye: Vector3) -> void:
	var lists: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var shade: PackedFloat32Array = PackedFloat32Array()
	var count: Array[int] = [0, 0, 0, 0]
	var ns: int = 0
	for i: int in MAX:
		if on[i] == 0:
			continue
		var t: Transform3D = at[i]
		var d: float = t.origin.distance_to(eye)
		if d > FAR:
			continue
		var b: Basis = t.basis
		var r: PackedFloat32Array = PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, 1.0, 1.0, 1.0, 1.0, float(i), 0.0, 0.0, 0.0])
		var k: int = 0 if d < NEAR else (1 if d < MID else 2)
		lists[k].append_array(r)
		count[k] += 1
		if k == 0:
			lists[3].append_array(r)
			count[3] += 1
		if d < 45.0 and low[i] < 2:
			shade.append_array(PackedFloat32Array([1, 0, 0, t.origin.x, 0, 1, 0, t.origin.y + 0.012, 0, 0, 1, t.origin.z, 1, 1, 1, 1, 0.12 if low[i] == 1 else 1.0, 0, 0, 0]))
			ns += 1
	for k: int in 4:
		_fill(_sets[k], lists[k], count[k])
	_fill(_shade, shade, ns)
	_who.update(Image.create_from_data(WIDE, MAX, false, Image.FORMAT_RGBAF, data.to_byte_array()))
	if _live_dirty:
		_live_dirty = false
		_live.update(Image.create_from_data(BONES * 3, LIVE, false, Image.FORMAT_RGBAF, bones.to_byte_array()))


func _fill(mm: MultiMesh, b: PackedFloat32Array, n: int) -> void:
	mm.visible_instance_count = n
	if n > 0:
		b.resize(MAX * 20)
		mm.buffer = b
