class_name Doll
extends Node3D
## A floppy body: eleven pieces held together by joints. There are only a few of these; whoever falls over borrows one.
## Knees and elbows bend the right way, everything else flops about.

## bone, one end, other end, thickness, weight, hangs on
const PIECES: Array = [
	[0, Vector3(-0.035, 0.500, 0.0), Vector3(0.035, 0.500, 0.0), 0.085, 2.4, -1],
	[1, Vector3(-0.045, 0.690, 0.0), Vector3(0.045, 0.690, 0.0), 0.092, 2.6, 0],
	[2, Vector3(0.0, 0.940, 0.0), Vector3(0.0, 0.975, 0.0), 0.120, 1.5, 1],
	[3, Vector3(-0.135, 0.734, 0.0), Vector3(-0.220, 0.649, 0.0), 0.042, 0.6, 1],
	[4, Vector3(-0.240, 0.629, 0.0), Vector3(-0.375, 0.494, 0.0), 0.042, 0.6, 3],
	[6, Vector3(0.135, 0.734, 0.0), Vector3(0.220, 0.649, 0.0), 0.042, 0.6, 1],
	[7, Vector3(0.240, 0.629, 0.0), Vector3(0.375, 0.494, 0.0), 0.042, 0.6, 5],
	[9, Vector3(-0.065, 0.440, 0.0), Vector3(-0.067, 0.285, 0.0), 0.056, 1.0, 0],
	[10, Vector3(-0.067, 0.245, 0.0), Vector3(-0.070, 0.050, 0.0), 0.048, 0.9, 7],
	[12, Vector3(0.065, 0.440, 0.0), Vector3(0.067, 0.285, 0.0), 0.056, 1.0, 0],
	[13, Vector3(0.067, 0.245, 0.0), Vector3(0.070, 0.050, 0.0), 0.048, 0.9, 9],
]
const FOLLOW: Dictionary = {4: 5, 7: 8, 10: 11, 13: 14}     ## hands and feet go along with the bone before them
const HINGE: Array[int] = [4, 6, 8, 10]
var parts: Array[RigidBody3D] = []
var mids: Array[Vector3] = []
var who: Person = null
var slot: int = 0                 ## place in Folk.live
var held: Dictionary = {}         ## piece -> the hand that holds it
var since: float = 0.0            ## how long it has been lying about
var calm: float = 0.0             ## how long it has hardly moved
var limp: float = 0.0
var _was: Array[Vector3] = []


func _ready() -> void:
	for p: Array in PIECES:
		var b: RigidBody3D = RigidBody3D.new()
		var c: CollisionShape3D = CollisionShape3D.new()
		var s: CapsuleShape3D = CapsuleShape3D.new()
		var a: Vector3 = p[1]
		var e: Vector3 = p[2]
		s.radius = p[3]
		s.height = a.distance_to(e) + 2.0 * float(p[3])
		c.shape = s
		var y: Vector3 = (e - a).normalized()
		var x: Vector3 = y.cross(Vector3.BACK).normalized()
		c.basis = Basis(x, y, x.cross(y))
		b.add_child(c)
		b.mass = p[4]
		b.collision_layer = 0
		b.collision_mask = 0
		b.linear_damp = 0.04
		b.angular_damp = 3.4
		b.can_sleep = false
		b.freeze = true
		b.continuous_cd = parts.size() < 3
		b.set_meta("doll", self)
		b.set_meta("piece", parts.size())
		add_child(b)
		mids.append((a + e) * 0.5)
		b.position = mids[-1]
		parts.append(b)
		_was.append(Vector3.INF)
	var j: Array[Vector3] = (get_parent() as Crowd).folk.joints
	for i: int in PIECES.size():
		var to: int = PIECES[i][5]
		if to < 0:
			continue
		parts[i].add_collision_exception_with(parts[to])
		var jo: Joint3D
		var at: Vector3 = j[int(PIECES[i][0])]
		if i in HINGE:
			var h: HingeJoint3D = HingeJoint3D.new()
			h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			var knee: bool = i >= 7
			h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -2.3 if knee else -0.05)
			h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 0.05 if knee else 2.4)
			jo = h
			jo.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), at)
			if not knee:   # elbows: the arm hangs out at 45 degrees here
				var side: float = -1.0 if i == 4 else 1.0
				var arm: Vector3 = Vector3(side, -1, 0).normalized()
				var axis: Vector3 = Vector3(1, side, 0).normalized()
				jo.basis = Basis(arm, axis.cross(arm), axis)
		else:
			var k: ConeTwistJoint3D = ConeTwistJoint3D.new()
			k.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, [0.0, 0.60, 0.70, 2.5, 0.0, 2.5, 0.0, 1.25, 0.0, 1.25, 0.0][i])
			k.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.45)
			jo = k
			var d: Vector3 = (mids[i] - at).normalized()
			var up: Vector3 = d.cross(Vector3.BACK).normalized()
			jo.basis = Basis(d, up, d.cross(up))
			jo.position = at
		add_child(jo)
		jo.node_a = jo.get_path_to(parts[to])
		jo.node_b = jo.get_path_to(parts[i])
	rest()


## Back into the drawer.
func rest() -> void:
	who = null
	held.clear()
	for i: int in parts.size():
		var b: RigidBody3D = parts[i]
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
		b.global_position = Vector3(slot * 3.0, -60.0, 0) + mids[i]


## Takes over from the animation, exactly as the person stands right now.
func start(p: Person, push: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	who = p
	since = 0.0
	calm = 0.0
	limp = 0.0
	var f: Folk = p.crowd.folk
	var at: Transform3D = f.at[p.id]
	for i: int in parts.size():
		var t: Transform3D = at * f.bone_at(p.id, int(PIECES[i][0]))
		var b: RigidBody3D = parts[i]
		b.freeze = false
		b.collision_layer = 8
		b.collision_mask = 1 | 8
		b.sleeping = false
		b.global_transform = Transform3D(t.basis.orthonormalized(), t * mids[i])
		b.linear_velocity = push * (1.0 if i in [1, 2] else (0.85 if i == 0 else 0.6))
		b.angular_velocity = spin
		_was[i] = b.global_position
	draw()


func middle() -> Vector3:
	return parts[0].global_position


func speed() -> float:
	return (parts[0].linear_velocity.length() + parts[1].linear_velocity.length() + parts[2].linear_velocity.length()) / 3.0


## Which piece is closest to a point, and how far away its skin is.
func nearest(p: Vector3) -> Array:
	var best: int = 0
	var d: float = INF
	for i: int in parts.size():
		var a: Vector3 = parts[i].global_transform * ((PIECES[i][1] as Vector3) - mids[i])
		var e: Vector3 = parts[i].global_transform * ((PIECES[i][2] as Vector3) - mids[i])
		var g: float = Geometry3D.get_closest_point_to_segment(p, a, e).distance_to(p) - float(PIECES[i][3])
		if g < d:
			d = g
			best = i
	return [best, d]


func shove(piece: int, v: Vector3) -> void:
	parts[piece].linear_velocity += v
	if piece > 1:
		parts[1].linear_velocity += v * 0.35
	calm = 0.0


func _physics_process(dt: float) -> void:
	if who == null:
		return
	since += dt
	for i: int in held.keys():   # a hand drags the piece it holds, the rest follows
		var h: Hand = held[i]
		var goal: Vector3 = h.palm()
		var b: RigidBody3D = parts[i]
		var v: Vector3 = (goal - b.global_position) / dt * 0.45
		b.linear_velocity = v.limit_length(16.0)
		parts[1].linear_velocity = parts[1].linear_velocity.lerp(v.limit_length(9.0), 0.10 if i != 1 else 0.0)
		calm = 0.0
	if limp > 0.0:   # shivering from the taser
		limp -= dt
		for i: int in [3, 5, 7, 9, 2]:
			parts[i].angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 9.0
	elif since < 1.4 and speed() > 2.5:   # arms and legs flail in the air
		for i: int in [4, 6, 8, 10]:
			parts[i].angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.4
	for b: RigidBody3D in parts:   # bodies squeezed into each other must not shoot off into the sky
		b.linear_velocity = b.linear_velocity.limit_length(14.0)
		b.angular_velocity = b.angular_velocity.limit_length(24.0)
	if parts[1].global_position.distance_to(parts[0].global_position) > 0.75 and held.is_empty():   # torn apart: put it back together
		for i: int in range(1, parts.size()):
			parts[i].global_transform = Transform3D(parts[0].global_basis, parts[0].global_transform * (mids[i] - mids[0]))
			parts[i].linear_velocity = parts[0].linear_velocity
			parts[i].angular_velocity = Vector3.ZERO
			if i < 3:
				_was[i] = parts[i].global_position
	for i: int in 3:   # nothing slips through a wall
		_was[i] = Loose.keep_out_of_walls(parts[i], _was[i]) if held.is_empty() else parts[i].global_position
	calm = calm + dt if speed() < 0.30 else 0.0
	if calm > 0.0:   # settles instead of trembling
		for b: RigidBody3D in parts:
			b.linear_velocity *= exp(-4.0 * dt)
			b.angular_velocity *= exp(-6.0 * dt)


## Tells the drawing code where every bone is.
func draw() -> void:
	var f: Folk = who.crowd.folk
	var root: Transform3D = Transform3D(Basis.IDENTITY, parts[0].global_position)
	f.at[who.id] = root
	var inv: Vector3 = -root.origin
	var fit: Basis = Basis.from_scale(Vector3(who.wide, who.tall, who.wide))
	for i: int in parts.size():
		var t: Transform3D = parts[i].global_transform
		t.origin += inv
		t = t * Transform3D(fit, -(fit * mids[i]))
		var b: int = PIECES[i][0]
		f.set_live(slot, b, t)
		if FOLLOW.has(b):
			f.set_live(slot, FOLLOW[b], t)
			if b == 7:
				f.set_live(slot, 15, t)
	f.pose(who.id, -float(slot) - 1.0, 0.0, 0.0)
