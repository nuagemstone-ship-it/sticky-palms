class_name HandModel
extends Node3D
## A slim hand with three fingers in a thin black glove, bending with your buttons:
## trigger = pointing finger, grip = the other finger, resting on A/B or the stick = thumb.
## Controller grip pose: palm looks along +X (left hand), pointing finger side is -Z.

const FWD: Vector3 = Vector3(0, -0.92, -0.39)
const SIDE: Vector3 = Vector3(0, 0.39, -0.92)
const NAMES: Array[String] = ["th", "ix", "ou"]
## how far each joint bends when the finger is fully closed
const FULL: Array = [[0.22, 0.62, 0.95], [1.30, 1.55, 0.95], [1.38, 1.60, 1.00]]
var left: bool = true
var curl: Array[float] = [0.1, 0.1, 0.1]   # thumb, pointer, outer
var watch: Watch                           ## only on the left wrist
var sleeve: MeshInstance3D                 ## takes the colour of your clothes
var _bones: Skeleton3D
var _axis: Vector3
var _thumb_axis: Vector3
static var _glove: ShaderMaterial


func build(is_left: bool) -> void:
	left = is_left
	var s: float = 1.0 if left else -1.0
	var tag: String = "_l" if left else "_r"
	var palm_n: Vector3 = Vector3(s, 0, 0)
	_axis = FWD.cross(palm_n).normalized()
	_bones = Skeleton3D.new()
	add_child(_bones)
	_bones.add_bone("palm")
	_bones.set_bone_rest(0, Transform3D.IDENTITY)
	var j: Dictionary = Models.json("hand_joints")
	for i: int in 3:
		var before: Vector3 = Vector3.ZERO
		var parent: int = 0
		for q: int in 3:
			var a: Array = j[NAMES[i]][q]
			var p: Vector3 = Vector3(float(a[0]) * s, float(a[1]), float(a[2]))
			var b: int = _bones.add_bone("%s%d" % [NAMES[i], q])
			_bones.set_bone_parent(b, parent)
			_bones.set_bone_rest(b, Transform3D(Basis.IDENTITY, p - before))
			before = p
			parent = b
	var t0: Array = j["th"][0]
	var t2: Array = j["th"][2]
	var t_dir: Vector3 = Vector3((float(t2[0]) - float(t0[0])) * s, float(t2[1]) - float(t0[1]), float(t2[2]) - float(t0[2])).normalized()
	_thumb_axis = t_dir.cross((palm_n * 0.80 - SIDE * 0.60 + FWD * 0.15).normalized()).normalized()
	_bones.reset_bone_poses()
	var skin: MeshInstance3D = MeshInstance3D.new()
	skin.mesh = Models.raw_mesh("hand" + tag)
	skin.material_override = glove()
	skin.skin = _bones.create_skin_from_rest_transforms()
	_bones.add_child(skin)
	skin.skeleton = NodePath("..")
	sleeve = _piece("sleeve" + tag)
	dress(hoodie())
	Game.changed.connect(func() -> void: dress(hoodie()))
	if left:
		_piece("watch")
		watch = Watch.new()
		add_child(watch)


static func glove() -> ShaderMaterial:
	if _glove == null:
		_glove = Models.tinted(Color(1, 1, 1, 0.999))
	return _glove


## Your hoodies, in the order they hang in the wardrobe.
const HOODIES: Array[String] = ["3b3d42", "d8382c", "f2b52e", "1f9e93", "ece6d8", "6a4fb8"]


## The colour of what you wear right now.
static func hoodie() -> Color:
	return Color(HOODIES[int(Game.facts.get("hoodie", 0)) % HOODIES.size()]).srgb_to_linear()


func dress(c: Color) -> void:
	sleeve.material_override = Models.tinted(c)


func _piece(n: String) -> MeshInstance3D:
	var mi: MeshInstance3D = Models.node(n)
	add_child(mi)
	return mi


## want = three values from 0 (straight) to 1 (fully bent).
func pose(want: Array[float], dt: float) -> void:
	var k: float = 1.0 - exp(-22.0 * dt)
	for i: int in 3:
		curl[i] = lerpf(curl[i], want[i], k)
		var ax: Vector3 = _thumb_axis if i == 0 else _axis
		for q: int in 3:
			_bones.set_bone_pose_rotation(1 + i * 3 + q, Quaternion(ax, (curl[i] - (0.10 if i > 0 else 0.0)) * float(FULL[i][q])))


## The tip of the pointing finger, in world space.
func fingertip() -> Vector3:
	var j: Array = (Models.joints())["ix"][3]
	var tip: Vector3 = Vector3(float(j[0]) * (1.0 if left else -1.0), float(j[1]), float(j[2]))
	return global_transform * (_bones.get_bone_global_pose(6) * _bones.get_bone_global_rest(6).affine_inverse() * tip)
