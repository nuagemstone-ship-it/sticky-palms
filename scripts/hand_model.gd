class_name HandModel
extends Node3D
## Your hand: one chunky piece with three fingers (no claws, no fur) that bends with your buttons:
## trigger = pointing finger, grip = the big outer finger, resting on A/B or the stick = thumb.
## Controller grip pose: palm looks along +X (left hand), index finger side is -Z.

const FWD: Vector3 = Vector3(0, -0.92, -0.39)
const SIDE: Vector3 = Vector3(0, 0.39, -0.92)
const NAMES: Array[String] = ["th", "ix", "ou"]
var left: bool = true
var curl: Array[float] = [0.1, 0.1, 0.1]   # thumb, pointer, outer
var watch: Label3D                         ## the little counter on your sleeve
var _bones: Skeleton3D
var _axis: Vector3
var _thumb_axis: Vector3


func build(is_left: bool) -> void:
	left = is_left
	var s: float = 1.0 if left else -1.0
	var palm_n: Vector3 = Vector3(s, 0, 0)
	_axis = FWD.cross(palm_n).normalized()
	var t_dir: Vector3 = (FWD * 0.60 + SIDE * 0.74 + palm_n * 0.26).normalized()
	_thumb_axis = t_dir.cross((palm_n * 0.75 - SIDE * 0.65 + FWD * 0.2).normalized()).normalized()
	_bones = Skeleton3D.new()
	add_child(_bones)
	_bones.add_bone("palm")
	_bones.set_bone_rest(0, Transform3D.IDENTITY)
	var j: Dictionary = Models.json("hand_joints")
	for i: int in 3:
		var before: Vector3 = Vector3.ZERO
		for q: int in 2:
			var a: Array = j[NAMES[i]]["j%d" % (q + 1)]
			var p: Vector3 = Vector3(float(a[0]) * s, float(a[1]), float(a[2]))
			var b: int = _bones.add_bone("%s%d" % [NAMES[i], q + 1])
			_bones.set_bone_parent(b, 0 if q == 0 else b - 1)
			_bones.set_bone_rest(b, Transform3D(Basis.IDENTITY, p - before))
			before = p
	_bones.reset_bone_poses()
	var skin: MeshInstance3D = Models.node("hand_l" if left else "hand_r")
	skin.layers = Models.HANDS
	skin.skin = _bones.create_skin_from_rest_transforms()
	_bones.add_child(skin)
	skin.skeleton = NodePath("..")
	# back of the sleeve, like a wrist watch
	var x: Vector3 = FWD * s
	var z: Vector3 = -palm_n
	watch = MeshLib.text("", 0.0130)
	watch.transform = Transform3D(Basis(x, z.cross(x), z), palm_n * -0.028 - FWD * 0.012 - FWD * 0.106 + z * 0.0342)
	watch.line_spacing = -6.0
	watch.layers = Models.HANDS
	add_child(watch)


## want = three values from 0 (straight) to 1 (fully bent).
func pose(want: Array[float], dt: float) -> void:
	var k: float = 1.0 - exp(-22.0 * dt)
	for i: int in 3:
		curl[i] = lerpf(curl[i], want[i], k)
		var ax: Vector3 = _thumb_axis if i == 0 else _axis
		var full: Vector2 = Vector2(0.75, 0.85) if i == 0 else Vector2(1.35, 1.55)
		_bones.set_bone_pose_rotation(1 + i * 2, Quaternion(ax, curl[i] * full.x))
		_bones.set_bone_pose_rotation(2 + i * 2, Quaternion(ax, curl[i] * full.y))
