class_name Avatar
extends Node3D
## Your own body: the same black and white model as the dummies, moved by your head and hands.

var player: Player
var look: BodyMesh
var _btn: Node3D
var _cap: MeshInstance3D
var _lit: ShaderMaterial
var _pressed: bool = false
var _in: float = 0.0


func _init() -> void:
	look = BodyMesh.new()
	process_priority = 10


func _ready() -> void:
	add_child(look)
	for i: int in 2:
		var l: Label3D = Mat.text("", 0.017)
		l.top_level = true
		add_child(l)
		player.wrist.append(l)
	_btn = Node3D.new()
	_btn.top_level = true
	add_child(_btn)
	var rim: MeshInstance3D = Mat.node("button_rim")
	rim.scale = Vector3.ONE * 0.27
	_btn.add_child(rim)
	_cap = Mat.node("button_grey", true)
	_cap.scale = Vector3.ONE * 0.27
	_btn.add_child(_cap)
	_lit = _cap.material_override


## The pose of one bone: the line from a to b in the rest pose goes to the line from x to y in the world.
static func _segment(a: Vector3, b: Vector3, ref: Vector3, x: Vector3, y: Vector3, wref: Vector3) -> Transform3D:
	var d: Vector3 = (b - a).normalized()
	var r: Vector3 = (ref - d * ref.dot(d)).normalized()
	var rest: Basis = Basis(d, r, d.cross(r))
	var e: Vector3 = y - x
	var l: float = maxf(e.length(), 0.001)
	e /= l
	var q: Vector3 = wref - e * wref.dot(e)
	q = q.normalized() if q.length() > 0.001 else e.cross(Vector3.RIGHT).normalized()
	var k: float = l / a.distance_to(b)
	var world: Basis = Basis(e * k, q, e.cross(q))
	var m: Basis = world * rest.inverse()
	return Transform3D(m, x - m * a)


static func hand_bone(side: int, pose: Transform3D) -> Transform3D:
	var d: Vector3 = BodyMesh.dir(side)
	var t: Vector3 = Vector3(0, 0, -1)
	var p: Vector3 = Vector3(-0.8 * side, -0.6, 0.0)
	var rest: Basis = Basis(d, t, p)
	var b: Basis = pose.basis
	var world: Basis = Basis(-b.z, b.y, b.x * -side)
	var m: Basis = world * rest.inverse()
	return Transform3D(m, pose.origin - m * (BodyMesh.on_arm(side, BodyMesh.PALM) + p * 0.022))


func _process(_dt: float) -> void:
	var cam: Transform3D = player.cam.global_transform
	if player.flat:
		look.visible = false
		return
	var y: Basis = Basis(Vector3.UP, player.yaw)
	var down: float = clampf(cam.basis.z.y, -1.0, 1.0)
	var neck: Vector3 = cam.origin + Vector3.DOWN * 0.165 + y.z * (0.085 + 0.05 * maxf(0.0, down))
	var chest: Transform3D = Transform3D(y, neck - y * Vector3(0, 0.41, 0))
	look.set_bone(0, chest)
	look.set_bone(1, chest)
	look.set_bone(2, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), neck))
	var lo: Vector3 = chest.origin - Vector3.ONE * 0.4
	var hi: Vector3 = chest.origin + Vector3.ONE * 0.8
	for i: int in 2:
		var p: Paw = player.paws[i]
		var side: int = -1 if p.left else 1
		p.fingers(get_process_delta_time())
		var pose: Transform3D = p.pose()
		var hand: Transform3D = hand_bone(side, pose)
		var s: Vector3 = chest * BodyMesh.shoulder(side)
		var w: Vector3 = hand * BodyMesh.on_arm(side, BodyMesh.UPPER + BodyMesh.LOWER)
		var reach: Vector3 = w - s
		var l: float = maxf(reach.length(), 0.05)
		var a: float = BodyMesh.UPPER
		var b: float = BodyMesh.LOWER
		if l > (a + b) * 0.985:       # longer than the arm: it stretches with you
			var k: float = l / ((a + b) * 0.985)
			a *= k
			b *= k
		var x: float = clampf((l * l + a * a - b * b) / (2.0 * l), -a, a)
		var h: float = sqrt(maxf(0.0, a * a - x * x))
		var dir: Vector3 = reach / l
		var pole: Vector3 = y * Vector3(0.75 * side, -0.75, 0.35)
		pole = (pole - dir * pole.dot(dir)).normalized()
		var elbow: Vector3 = s + dir * x + pole * h
		var bn: int = 3 if side < 0 else 6
		var j0: Vector3 = BodyMesh.on_arm(side, 0.0)
		var j1: Vector3 = BodyMesh.on_arm(side, BodyMesh.UPPER)
		var j2: Vector3 = BodyMesh.on_arm(side, BodyMesh.UPPER + BodyMesh.LOWER)
		look.set_bone(bn, _segment(j0, j1, Vector3(0, 0, 1), s, elbow, -pole if false else y.z))
		look.set_bone(bn + 1, _segment(j1, j2, Vector3(0, 0, -1), elbow, w, pose.basis.y))
		look.set_bone(bn + 2, hand)
		look.set_fingers(side, hand, [p.curl[0], p.curl[1], p.curl[2]])
		lo = lo.min(pose.origin - Vector3.ONE * 0.25)
		hi = hi.max(pose.origin + Vector3.ONE * 0.25)
		_wrist(i, p, pose, elbow, w)
	_button()
	look.set_xray(Game.xray)
	look.fit(lo, hi)
	look.show_pose()


## Push it with a finger of the other hand: the skeletons show through.
func _button() -> void:
	var p: Paw = player.paws[0]
	var pose: Transform3D = p.pose()
	var x: Transform3D = _wrist_at[0]
	_btn.global_transform = Transform3D(x.basis, x.origin + x.basis * Vector3(0.0, 0.0, -0.004)) * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.036, 0))
	var q: Paw = player.paws[1]
	var tip: Vector3 = q.shown() - q.aim().z * 0.085
	var c: Vector3 = _btn.global_position
	var near: float = minf(tip.distance_to(c), q.shown().distance_to(c) - 0.02)
	var down: bool = near < 0.050 and not q.busy() and pose.origin.distance_to(q.shown()) > 0.02
	if down and not _pressed:
		player.toggle_xray()
		q.buzz(0.7, 0.05)
		p.buzz(0.5, 0.05)
	if down or near > 0.075:
		_pressed = down
	_in = lerpf(_in, 1.0 if down else 0.0, 0.3)
	_cap.position.y = -0.007 * _in
	_lit.set_shader_parameter("tint", Color(0.75, 1.0, 1.25) if Game.xray else Color(1, 1, 1))
	_lit.set_shader_parameter("dim", 1.7 if Game.xray else 1.0)


var _wrist_at: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]


func _wrist(i: int, p: Paw, pose: Transform3D, elbow: Vector3, w: Vector3) -> void:
	var l: Label3D = player.wrist[i]
	var d: Vector3 = (w - elbow).normalized()
	var up: Vector3 = pose.basis.y
	up = (up - d * up.dot(d)).normalized()
	var at: Vector3 = w - d * 0.075 + up * 0.052
	var right: Vector3 = d.cross(up)
	l.global_transform = Transform3D(Basis(right, d, right.cross(d)), at)
	_wrist_at[i] = l.global_transform
	if p.item is Gun:
		l.text = (p.item as Gun).status()
	elif i == 0:
		l.text = "%d\nPOINTS" % Game.points
	else:
		l.text = "SLOW" if player.slow else ""
