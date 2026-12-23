class_name Dummy
extends Node3D
## One black and white ragdoll, or a piece of one: up to nine parts, eight joints, a skeleton inside.
## A joint is ON (solid), PULLED (coming apart, pulls itself back), OFF (torn) or GONE (one of its two sides is not here).

enum { ON, PULLED, OFF, GONE }
enum { LIMP, STAND, WALK }

const N: int = 9
const PARENT: Array[int] = [-1, 0, 1, 1, 3, 4, 1, 6, 7]
const NAMES: Array[String] = ["HIPS", "BODY", "HEAD", "UPPER ARM", "FOREARM", "HAND", "UPPER ARM", "FOREARM", "HAND"]
const MASS: Array[float] = [6.0, 7.5, 4.2, 1.9, 1.6, 1.0, 1.9, 1.6, 1.0]
const TOUGH: Array[float] = [0.0, 1.35, 1.10, 0.95, 0.80, 0.72, 0.95, 0.80, 0.72]     ## how hard each joint is to pull out
const MUSCLE: Array[float] = [0.55, 0.60, 0.40, 0.16, 0.14, 0.08, 0.16, 0.14, 0.08]
const VITAL: Array[float] = [0.30, 0.34, 0.95, 0.10, 0.07, 0.05, 0.10, 0.07, 0.05]    ## how much a wound there takes out of it
const SOCKET: Array[float] = [0.0, 0.105, 0.052, 0.050, 0.043, 0.036, 0.050, 0.043, 0.036]
const LAYER: int = 2
const BONE_CHIP: Color = Color(0.86, 0.83, 0.76)
const DARK_CHIP: Color = Color(0.17, 0.155, 0.17)

static var all: Array[Dummy] = []

var size: float = 1.0
var mode: int = LIMP
var parts: Array[RigidBody3D] = []        ## null where a part is missing
var state: PackedInt32Array = PackedInt32Array()
var stretch: PackedFloat32Array = PackedFloat32Array()
var health: PackedFloat32Array = PackedFloat32Array()     ## joints
var bone: PackedFloat32Array = PackedFloat32Array()       ## bones, 0 = broken
const ORGANS: Array = [["organ_brain", 2, Vector3(0, 0.612, 0.014)], ["organ_heart", 1, Vector3(-0.014, 0.302, -0.030)], ["organ_lung_l", 1, Vector3(-0.060, 0.318, -0.004)],
	["organ_lung_r", 1, Vector3(0.060, 0.318, -0.004)], ["organ_stomach", 1, Vector3(0.018, 0.222, -0.020)]]
var organs: Array[bool] = [true, true, true, true, true]
var _guts_shown: bool = false
var skin_k: Array = []                    ## triangle lists, see Flesh
var bone_k: Array = []
var holders: Array[Hold] = []
var look: BodyMesh
var yaw: float = 0.0
var life: float = 1.0
var ko: float = 0.0                       ## seconds until it can use its muscles again
var brace: float = 1.0                    ## how well it keeps its balance right now
var worth: float = 1.0                    ## the same dummy gives fewer points every time
var piece: bool = false                   ## cut off from another one
var kept: bool = false                    ## belongs to a scenario: the clean-up leaves it alone
var roof: bool = false                    ## stands on the high building
var age: float = 0.0
var peak: float = -INF
var flight_from: Vector3 = Vector3.ZERO

var _rid: Array[RID] = []
var _rest: Array[Vector3] = []
var _was: PackedVector3Array = PackedVector3Array()
var _strings: Dictionary = {}
var _sore: Array = []                     # [rest point, damage, mark place, part]
var _last_torn: Dictionary = {}
var _calm: float = 0.0
var _thud: float = 0.0
var _step: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _stag: Vector3 = Vector3.ZERO
var _hop: float = 0.0
var _wound: int = -1               ## the part whose wound a hand is pressed on
var _sore_at: Vector3 = Vector3.ZERO
var _sore_t: float = 0.0
var _sore_side: int = 1
var _flash: float = 0.0
var _creak: float = 0.0
var _side: int = -1                ## which half of a cut chest or head this piece has
var _tension: float = 0.0


static func make(where: Transform3D, how: int = LIMP, big: float = 1.0) -> Dummy:
	Flesh.prepare()
	var d: Dummy = Dummy.new()
	d.size = big
	d.mode = how
	d.yaw = where.basis.get_euler().y
	d._begin()
	for b: int in N:
		d.skin_k[b] = Flesh.skin[b]
		d.bone_k[b] = Flesh.bones[b]
		d._part(b, where * Transform3D(Basis.IDENTITY, d._rest[b]), d._shape(b))
	return d


static func rest_centre(b: int) -> Vector3:
	match b:
		0: return Vector3(0, 0.090, 0)
		1: return Vector3(0, 0.300, 0)
		2: return Vector3(0, 0.560, -0.004)
		3: return BodyMesh.on_arm(-1, 0.125)
		4: return BodyMesh.on_arm(-1, 0.395)
		5: return BodyMesh.on_arm(-1, 0.605)
		6: return BodyMesh.on_arm(1, 0.125)
		7: return BodyMesh.on_arm(1, 0.395)
	return BodyMesh.on_arm(1, 0.605)


func _begin() -> void:
	state.resize(N)
	stretch.resize(N)
	health.resize(N)
	bone.resize(N)
	_was.resize(N)
	health.fill(1.0)
	bone.fill(1.0)
	state.fill(GONE)
	parts.resize(N)
	skin_k.resize(N)
	bone_k.resize(N)
	_rid.resize(N)
	for b: int in N:
		_rest.append(rest_centre(b) * size)
	look = BodyMesh.take_spare() if piece else BodyMesh.new()
	add_child(look)


## The usual collision shape of a part: [shape, pose].
func _shape(b: int) -> Array:
	match b:
		0: return [_box(Vector3(0.245, 0.170, 0.190)), Basis.IDENTITY]
		1: return [_box(Vector3(0.282, 0.215, 0.196)), Basis.IDENTITY]
		2: return [_capsule(0.137, 0.306), Basis.IDENTITY]
		5, 8: return [_box(Vector3(0.060, 0.150, 0.100)), _along(BodyMesh.dir(-1 if b == 5 else 1))]
		3, 6: return [_capsule(0.056, 0.306), _along(BodyMesh.dir(-1 if b == 3 else 1))]
	return [_capsule(0.046, 0.292), _along(BodyMesh.dir(-1 if b == 4 else 1))]


func _box(s: Vector3) -> BoxShape3D:
	var b: BoxShape3D = BoxShape3D.new()
	b.size = s * size
	return b


func _capsule(r: float, h: float) -> CapsuleShape3D:
	var c: CapsuleShape3D = CapsuleShape3D.new()
	c.radius = r * size
	c.height = h * size
	return c


static func _along(d: Vector3) -> Basis:
	var y: Vector3 = -d
	var x: Vector3 = y.cross(Vector3(0, 0, 1)).normalized()
	return Basis(x, y, x.cross(y))


static var _rubber: PhysicsMaterial


func _part(b: int, at: Transform3D, shape: Array, share: float = 1.0) -> RigidBody3D:
	if _rubber == null:
		_rubber = PhysicsMaterial.new()
		_rubber.friction = 0.8
		_rubber.bounce = 0.05
	var r: RigidBody3D = RigidBody3D.new()
	r.collision_layer = LAYER
	r.collision_mask = 1 | 2 | 8 | 16
	r.mass = maxf(0.25, MASS[b] * size * size * share)
	r.physics_material_override = _rubber
	r.linear_damp = 0.05
	r.angular_damp = 1.6 if b < 3 else 2.4
	r.continuous_cd = b == 1 or b == 2
	r.set_meta(&"dummy", self)
	r.set_meta(&"part", b)
	r.top_level = true
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape[0]
	cs.basis = shape[1]
	r.add_child(cs)
	add_child(r)
	r.transform = at
	parts[b] = r
	return r


func _ready() -> void:
	all.append(self)
	for b: int in N:
		if parts[b] == null:
			continue
		if _was[b] != Vector3.ZERO:
			parts[b].linear_velocity = _was[b]
		_was[b] = parts[b].linear_velocity
		if b > 0 and parts[PARENT[b]] != null and state[b] != OFF and state[b] != PULLED and (not piece or _joined[b]):
			_connect(b)
	_exceptions()
	peak = middle().y
	flight_from = middle()
	if Game.xray:
		look.set_xray(true)
	_draw()


var _joined: Array[bool] = [false, true, true, true, true, true, true, true, true]


## Neighbours overlap at the joints: they never push each other.
func _exceptions() -> void:
	for p: Array in [[1, 0], [2, 1], [3, 1], [4, 3], [5, 4], [6, 1], [7, 6], [8, 7], [3, 2], [6, 2], [3, 6], [3, 0], [6, 0]]:
		if parts[p[0]] != null and parts[p[1]] != null:
			parts[p[0]].add_collision_exception_with(parts[p[1]])


func _exit_tree() -> void:
	all.erase(self)
	for h: Hold in holders.duplicate():
		h.let_go()
	for b: int in N:
		_disconnect(b)
		if parts[b] != null:
			Hold.release(parts[b])
	Sfx.loop("pull%d" % get_instance_id(), "", null, 0.0)


func has(b: int) -> bool:
	return parts[b] != null


func count() -> int:
	var n: int = 0
	for r: RigidBody3D in parts:
		if r != null:
			n += 1
	return n


## The most important part that is still here.
func core() -> int:
	for b: int in [1, 0, 2, 3, 6, 4, 7, 5, 8]:
		if parts[b] != null:
			return b
	return 0


func middle() -> Vector3:
	var r: RigidBody3D = parts[core()]
	return r.global_position if r != null else Vector3.ZERO


# --- joints -----------------------------------------------------------------

func _connect(b: int) -> void:
	_disconnect(b)
	var p: int = PARENT[b]
	var at: Vector3 = BodyMesh.joint_at(b) * size
	var j: RID = PhysicsServer3D.joint_create()
	var f: Basis
	var loose: bool = bone[b] <= 0.0 or bone[p] <= 0.0        # next to a broken bone everything bends the wrong way
	if b in [4, 7] and not loose:      # elbows only bend one way: the hinge line is z of this frame
		var d: Vector3 = BodyMesh.dir(-1 if b == 4 else 1)
		var z: Vector3 = d.cross(Vector3(0, 0, -1)).normalized()
		f = Basis(d, z.cross(d).normalized(), z)
		PhysicsServer3D.joint_make_hinge(j, parts[p].get_rid(), Transform3D(f, at - _rest[p]), parts[b].get_rid(), Transform3D(f, at - _rest[b]))
		PhysicsServer3D.hinge_joint_set_flag(j, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
		PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER, deg_to_rad(-150.0))
		PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER, deg_to_rad(6.0))
	else:
		var x: Vector3 = Vector3.UP if b < 3 else BodyMesh.dir(-1 if b < 6 else 1)
		var y: Vector3 = Vector3(0, 0, 1)
		f = Basis(x, y, x.cross(y).normalized())
		PhysicsServer3D.joint_make_cone_twist(j, parts[p].get_rid(), Transform3D(f, at - _rest[p]), parts[b].get_rid(), Transform3D(f, at - _rest[b]))
		var swing: float = [0.0, 32.0, 48.0, 100.0, 115.0, 55.0, 100.0, 115.0, 55.0][b]
		var twist: float = [0.0, 28.0, 65.0, 100.0, 80.0, 40.0, 100.0, 80.0, 40.0][b]
		if loose:
			swing = maxf(swing, 95.0 if b < 3 else 125.0)
			twist = 100.0
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, deg_to_rad(swing))
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, deg_to_rad(twist))
	_rid[b] = j
	state[b] = ON
	stretch[b] = 0.0
	look.joints[b] = Vector4(1, 0, look.joints[b].z, 0)


func _disconnect(b: int) -> void:
	if _rid[b].is_valid():
		PhysicsServer3D.free_rid(_rid[b])
	_rid[b] = RID()


## The two halves of joint b in the world: on the parent, on the child.
func socket(b: int) -> Vector3:
	return parts[PARENT[b]].global_transform * (BodyMesh.joint_at(b) * size - _rest[PARENT[b]])


func root(b: int) -> Vector3:
	return parts[b].global_transform * (BodyMesh.joint_at(b) * size - _rest[b])


## The joint starts to come apart.
func give(b: int) -> void:
	if state[b] != ON:
		return
	_disconnect(b)
	state[b] = PULLED
	look.open_up()
	wake()
	Sfx.play("crack", socket(b), -2.0, 0.12)
	Sfx.play("creak", socket(b), -4.0, 0.12)


func tear(b: int, kick: Vector3 = Vector3.ZERO, how: String = "RIPPED OFF") -> void:
	if b == 0 or state[b] == OFF or state[b] == GONE:
		return
	var was: float = stretch[b]
	_disconnect(b)
	state[b] = OFF
	_last_torn[b] = age
	look.joints[b] = Vector4(0, 0, look.joints[b].z, 0)
	stretch[b] = 0.0
	wake()
	var j: Vector3 = BodyMesh.joint_at(b)
	look.add_mark(j, j, SOCKET[b], 4)
	var a: Vector3 = socket(b)
	var c: Vector3 = root(b)
	if _strings.has(b) and is_instance_valid(_strings[b]):
		(_strings[b] as Strings).snap()
	else:
		var s: Strings = Strings.make(self, b, 0.0)
		add_child(s)
		s.snap()
	_strings.erase(b)
	var apart: Vector3 = (c - a).normalized() if a.distance_to(c) > 0.02 else (parts[b].global_position - parts[PARENT[b]].global_position).normalized()
	parts[b].apply_central_impulse(kick * 0.5 + apart * parts[b].mass * 1.2)
	var at: Vector3 = (a + c) * 0.5
	Sfx.play("rip", at, 1.0, 0.10)
	Sfx.play("crack", at, 1.0, 0.10, 0.8)
	Fx.puff(at, apart, 9, DARK_CHIP, 0.018 * size, 2.4)
	Fx.puff(at, -apart, 6, BONE_CHIP, 0.011 * size, 2.8)
	Game.tell("tear", {"part": b, "stretch": was, "how": how, "dummy": self})
	if b == 1:
		_show_guts()
		if randf() < 0.75:
			spill(4, -apart * 1.2 + Vector3.UP)
	elif b == 2:
		_show_guts()
	give_points(NAMES[b] + " " + how, 25 + int(was * 30.0), c)
	_lose(0.9 if b == 2 else (0.8 if b == 1 else 0.22))
	knock(3.0)
	_press_on(PARENT[b], j)
	Fx.shock(at, 1.0)


## A torn part that touches its socket again can be pushed back on.
func mend(b: int) -> void:
	if state[b] == ON or state[b] == GONE:
		return
	if _strings.has(b):
		(_strings[b] as Strings).queue_free()
		_strings.erase(b)
	_connect(b)
	wake()
	Sfx.play("crack", socket(b), -8.0, 0.1, 1.4)


func whole() -> bool:
	for b: int in range(1, N):
		if state[b] == OFF or state[b] == GONE:
			return false
	return not piece


func linked(a: int, c: int) -> bool:
	return parts[a] != null and parts[c] != null and _top(a) == _top(c)


func _top(b: int) -> int:
	while b > 0 and state[b] != OFF and state[b] != GONE:
		b = PARENT[b]
	return b


## The joints you pass on the way from part a to part c.
func _path(a: int, c: int) -> Array[int]:
	var up: Array[int] = []
	var x: int = a
	while x >= 0:
		up.append(x)
		x = PARENT[x]
	var out: Array[int] = []
	x = c
	while x >= 0 and not up.has(x):
		out.append(x)
		x = PARENT[x]
	for y: int in up:
		if y == x:
			break
		out.append(y)
	return out


# --- being hurt ----------------------------------------------------------------

func rest_point(b: int, world: Vector3) -> Vector3:
	return (parts[b].global_transform.affine_inverse() * world + _rest[b]) / size


## A bullet goes in at `at` and, if it is strong enough, out at `out` (Vector3.INF = it stays inside).
func shot(b: int, at: Vector3, dir: Vector3, kick: float, hole: float, hurt: float, out: Vector3 = Vector3.INF) -> void:
	wake()
	parts[b].apply_impulse(dir * kick, at - parts[b].global_position)
	if b != 1 and linked(b, 1):
		parts[1].apply_central_impulse(dir * kick * 0.40)
	var r: Vector3 = rest_point(b, at)
	look.add_mark(r, r, hole / size, 0)
	Fx.puff(at, -dir, 4, DARK_CHIP, 0.009, 2.2)
	Sfx.play("hit_deep", at, -1.0, 0.10)
	_flash = 0.07
	var e: Vector3 = r + (parts[b].global_basis.inverse() * dir).normalized() * 0.12
	if out != Vector3.INF:
		e = rest_point(b, out)
		look.add_mark(e, e, hole * 2.3 / size, 3)
		Fx.puff(out, dir, 8, DARK_CHIP, 0.016, 5.0)
		Fx.smoke(out, dir * 1.2, 0.05, Color(0.30, 0.28, 0.30, 0.5), 0.45, 2.2)
	_bone_hit(b, r, e, hurt, at, dir)
	_soreness(b, r, hurt, at, dir)
	_reel(dir * kick, hurt * VITAL[b] * 2.4, b)
	_lose(hurt * VITAL[b])
	_press_on(b, r)
	_near_joint(b, at, hurt, dir * kick, "SHOT OFF")
	Game.tell("shot", {"part": b, "dummy": self, "at": at})
	give_points("HEADSHOT" if b == 2 else "HIT", 10 if b == 2 else 4, at)


func _near_joint(b: int, at: Vector3, hurt: float, kick: Vector3, how: String) -> void:
	for j: int in range(1, N):
		if (state[j] != ON and state[j] != PULLED) or (j != b and PARENT[j] != b):
			continue
		var near: float = (socket(j) if PARENT[j] == b else root(j)).distance_to(at) / size
		if near < 0.095:
			health[j] -= hurt * (1.0 - near / 0.13) * (0.45 if j < 3 else 1.0)
			if health[j] <= 0.0:
				tear(j, kick, how)


## Did it pass a bone? Arms have one in the middle, the head is all bone, the body has ribs and a spine.
func _bone_hit(b: int, from: Vector3, to: Vector3, hurt: float, at: Vector3, dir: Vector3) -> void:
	var miss: float = 0.03
	match b:
		2: miss = 0.0
		0, 1: miss = 0.0 if absf(from.x) < 0.10 else 0.02
		_:
			var s: int = -1 if b < 6 else 1
			var a: Vector3 = BodyMesh.on_arm(s, 0.0)
			var d: Vector3 = BodyMesh.dir(s)
			var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to, a, a + d * 0.70)
			miss = pts[0].distance_to(pts[1])
	if miss > 0.024:
		return
	Fx.puff(at, -dir, 2 + int(hurt * 4.0), BONE_CHIP, 0.009, 3.2)
	Sfx.play("crack", at, -7.0 + minf(hurt, 1.0) * 6.0, 0.15, 1.15)
	hurt_bone(b, hurt * (0.55 if b < 3 else 1.0), at)


func hurt_bone(b: int, much: float, at: Vector3) -> void:
	if bone[b] <= 0.0:
		return
	bone[b] -= much
	if bone[b] > 0.0:
		return
	for i: int in BodyMesh.BONES:           # it lights up in the x-ray
		if Flesh.part_of(i) == b:
			look.joints[i].z = 1.0
	Sfx.play("snap", at, 2.0, 0.08)
	Fx.puff(at, Vector3.UP, 8, BONE_CHIP, 0.012, 2.6)
	Game.tell("break", {"part": b, "dummy": self})
	give_points("BROKEN " + ["HIPS", "RIBS", "SKULL", "ARM", "ARM", "HAND", "ARM", "ARM", "HAND"][b], 18, at)
	# everything around the broken bone loses its hold
	for j: int in range(1, N):
		if (j == b or PARENT[j] == b) and state[j] == ON and j > 2:
			_connect(j)
	if b < 3:
		_lose(0.55 if b == 2 else 0.35)


## Lots of damage in one place opens the body.
func _soreness(b: int, r: Vector3, hurt: float, at: Vector3, dir: Vector3) -> void:
	var it: Array = []
	for s: Array in _sore:
		if int(s[3]) == b and (s[0] as Vector3).distance_to(r) < 0.055:
			it = s
			break
	if it.is_empty():
		it = [r, 0.0, -1, b]
		_sore.append(it)
		if _sore.size() > 14:
			_sore.pop_front()
	it[1] += hurt
	it[0] = (it[0] as Vector3).lerp(r, 0.3)
	if it[1] > 1.15:
		var big: float = clampf(0.018 + 0.021 * float(it[1]), 0.0, 0.080 if b < 3 else 0.046)
		var fresh: bool = int(it[2]) < 0
		if not _guts_shown and b in [1, 2]:
			_show_guts()
		if float(it[1]) > 2.3 and b in [1, 2]:
			_maybe_spill(b, it[0], big, dir)
		it[2] = look.add_mark(it[0], it[0], big, 3, it[2])
		if fresh or hurt > 0.3:
			Fx.puff(at, -dir, 8, DARK_CHIP, 0.020, 3.5)
			Fx.puff(at, -dir, 5, BONE_CHIP, 0.012, 3.5)
			Sfx.play("rip", at, -5.0, 0.12, 1.2)
		if fresh:
			Game.tell("open", {"part": b, "dummy": self})
			give_points("OPENED UP", 20, at)


## Something heavy: bats, hammers, fists, falling crates. push = mass times speed.
func smack(b: int, at: Vector3, push: Vector3, tool: String = "", hurt: float = 0.0) -> void:
	var hard: float = push.length()
	wake()
	parts[b].apply_impulse(push, at - parts[b].global_position)
	if linked(b, 1) and b != 1:
		parts[1].apply_central_impulse(push * 0.35)
	if hard < 6.0:
		return
	_flash = 0.07
	var d: float = hurt if hurt > 0.0 else clampf((hard - 10.0) * 0.012, 0.0, 0.9)
	Sfx.play("smack", at, clampf(-10.0 + hard * 0.35, -9.0, 3.0), 0.10)
	Fx.puff(at, -push, 3, DARK_CHIP, 0.010, 1.8)
	if d > 0.12:
		hurt_bone(b, d * 1.15, at)
		var r: Vector3 = rest_point(b, at)
		look.add_mark(r, r, 0.020 + 0.018 * d, 2)
		if d > 0.4:
			_soreness(b, r, d * 0.7, at, push.normalized())
			_near_joint(b, at, d * 0.6, push, "KNOCKED OFF")
	_reel(push, d * VITAL[b] * 3.0 + hard * 0.004, b)
	_lose(d * VITAL[b] * 0.9)
	give_points(tool if tool != "" else "HIT", int(clampf(hard * 0.35, 2.0, 20.0)), at)
	Game.tell("smack", {"part": b, "hard": hard, "tool": tool, "dummy": self})


## A line where an edge went over the skin.
func scratch(b: int, from: Vector3, to: Vector3, wide: float, place: int = -1) -> int:
	wake()
	return look.add_mark(rest_point(b, from), rest_point(b, to), wide / size, 1, place)


func burn(b: int, at: Vector3, wide: float) -> void:
	var r: Vector3 = rest_point(b, at)
	look.add_mark(r, r, wide / size, 2)


func blast(at: Vector3, reach: float, power: float) -> void:
	wake()
	var got: bool = false
	for b: int in N:
		if parts[b] == null:
			continue
		var d: Vector3 = parts[b].global_position - at
		var l: float = d.length()
		if l > reach:
			continue
		got = true
		var k: float = 1.0 - l / reach
		var push: Vector3 = (d / maxf(l, 0.05) + Vector3.UP * 0.45) * power * k
		parts[b].apply_impulse(push * parts[b].mass * 0.14, Vector3(randf_range(-0.05, 0.05), 0.04, randf_range(-0.05, 0.05)))
		var near: Vector3 = parts[b].global_position - d.normalized() * 0.07 * size
		if k > 0.30:
			burn(b, near, 0.07 * size)
			hurt_bone(b, k * 1.1, near)
		if k > 0.45:
			_soreness(b, rest_point(b, near), k * 2.6, near, d.normalized())
		if b > 0 and k > 0.50 and randf() < k * 0.9:
			tear(b, d.normalized() * power * 0.4, "BLOWN OFF")
	if got:
		_lose(1.0 - clampf(middle().distance_to(at) / reach, 0.0, 1.0))
		knock(5.0)
		give_points("BLAST", 15, middle())
		Game.tell("blast", {"dummy": self})


func _lose(much: float) -> void:
	var was: float = life
	life -= much
	if was > 0.0 and life <= 0.0 and not piece:
		Game.tell("down", {"dummy": self})
		give_points("FINISHED", 30, middle())


## A hit throws it off balance. Small ones make it stagger, big ones knock it over.
func _reel(push: Vector3, much: float, _b: int) -> void:
	_stag += Vector3(push.x, 0, push.z).limit_length(60.0) * 0.040 / size
	_stag = _stag.limit_length(2.6)
	brace = maxf(0.0, brace - much)
	if brace < 0.22:
		knock(2.0 + much * 2.0)


## A free hand goes to the fresh wound and stays on it for a while.
func _press_on(b: int, r: Vector3) -> void:
	if parts[b] == null or (b > 2 and not _usable(b)):
		return
	var side: int = -1 if r.x < 0.0 else 1
	if b > 2:
		side = 1 if b < 6 else -1            # the other hand
	elif not _usable(5 if side < 0 else 8) or (r.distance_to(BodyMesh.shoulder(side)) < 0.17 and _usable(8 if side < 0 else 5)):
		side = -side
	if not _usable(5 if side < 0 else 8) or (b < 3 and r.z > 0.05):
		return
	_wound = b
	_sore_at = r
	_sore_side = side
	_sore_t = randf_range(3.0, 5.0)


## The hand is pulled onto the wound, the arm follows it.
func _press(hand: int) -> void:
	var side: int = -1 if hand < 6 else 1
	var h: RigidBody3D = parts[hand]
	var w: RigidBody3D = parts[_wound]
	var out: Vector3 = Vector3(_sore_at.x, 0.0, minf(_sore_at.z, -0.02)).normalized() if _wound < 3 else Vector3.ZERO
	var spot: Vector3 = w.global_transform * ((_sore_at + out * 0.030) * size - _rest[_wound])
	var palm_: Vector3 = h.global_transform * (BodyMesh.on_arm(side, BodyMesh.PALM) * size - _rest[hand])
	# to the other arm it goes round the front of the chest, not through it
	var chest: Transform3D = parts[1].global_transform
	if _wound > 2 and (chest.affine_inverse() * palm_).x * side > -0.01:
		spot = chest * (Vector3(-0.06 * side, -0.02, -0.21) * size)
	var v: Vector3 = (spot - palm_).limit_length(0.30) * 11.0
	h.linear_velocity = h.linear_velocity.lerp(w.linear_velocity + v, 0.34)
	for b: int in [hand - 1, hand - 2]:
		parts[b].angular_velocity *= 0.90


func knock(secs: float) -> void:
	ko = maxf(ko, minf(secs, 9.0))


func give_points(what: String, n: int, at: Vector3) -> void:
	Game.score(what, maxi(1, roundi(n * worth * (0.35 if piece else 1.0))), at)
	worth = maxf(0.12, worth * 0.975)


func wake() -> void:
	_calm = 0.0
	for p: RigidBody3D in parts:
		if p != null:
			p.sleeping = false


## Throw the whole thing, not just the part you held.
func fling(b: int, v: Vector3) -> void:
	wake()
	var t: int = _top(b)
	for i: int in N:
		if parts[i] != null and _top(i) == t:
			parts[i].linear_velocity = parts[i].linear_velocity.lerp(v, 1.0 if i == b else 0.62)


# --- organs ------------------------------------------------------------------------

func _show_guts() -> void:
	var l: Array = []
	for i: int in 5:
		l.append(Flesh.organs[i] if organs[i] and parts[ORGANS[i][1]] != null else null)
	look.wear_guts(Flesh.build(l) if l.any(func(x: Variant) -> bool: return x != null) else null)
	_guts_shown = true


## Falls out and can be picked up.
func spill(i: int, push: Vector3) -> void:
	if not organs[i] or parts[ORGANS[i][1]] == null:
		return
	organs[i] = false
	_show_guts()
	var b: int = ORGANS[i][1]
	var o: Item = Item.make(ORGANS[i][0])
	get_parent().add_child(o)
	o.scale_to(size)
	o.global_transform = parts[b].global_transform * Transform3D(Basis.IDENTITY, (ORGANS[i][2] as Vector3) * size - _rest[b])
	o.linear_velocity = parts[b].linear_velocity + push
	o.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	o.slip_out(self)
	Sfx.play("grab_body", o.global_position, 0.0, 0.1, 0.8)
	Fx.puff(o.global_position, push, 5, DARK_CHIP, 0.014, 2.0)
	Game.tell("organ", {"organ": i, "dummy": self})
	give_points(["BRAIN", "HEART", "LUNG", "LUNG", "STOMACH"][i] + " OUT", 25, o.global_position)
	_lose(1.0 if i < 2 else 0.4)


## A big opening right in front of an organ lets it out.
func _maybe_spill(b: int, r: Vector3, wide: float, dir: Vector3) -> void:
	for i: int in 5:
		if organs[i] and int(ORGANS[i][1]) == b and (ORGANS[i][2] as Vector3).distance_to(r) < wide + 0.085 and randf() < 0.45:
			spill(i, (-dir + Vector3.UP * 0.6).normalized() * randf_range(1.0, 2.2))
			return


# --- cutting -----------------------------------------------------------------------

## Cuts straight through the parts in `which` along a plane in the world. Everything that is no longer
## connected becomes a new ragdoll. Returns the new ones (empty = the blade found nothing to cut off).
func slice(plane: Plane, which: Array[int]) -> Array[Dummy]:
	var made: Array[Dummy] = []
	if _sawing:
		return made
	var saw: Array = []                 # [part, its bones, plane]: cut on the side, see _saw_bones
	var halves: Dictionary = {}         # part -> [skin below, skin above, bone below, bone above, plane in the rest pose]
	for b: int in which:
		if parts[b] == null:
			continue
		var inv: Transform3D = parts[b].global_transform.affine_inverse()
		var n: Vector3 = (inv.basis * plane.normal).normalized()
		var p: Vector3 = (inv * (plane.normal * plane.d) + _rest[b]) / size
		var pl: Plane = Plane(n, n.dot(p))
		var s: Array = Flesh.cut(skin_k[b], pl, Color(0.17, 0.155, 0.17), 0.0, 0.012)
		if s.is_empty() or s[0] == null or s[1] == null:
			continue
		if bone_k[b] != null:
			saw.append([b, bone_k[b], pl])
		halves[b] = [s[0], s[1], null, null, pl, s[2]]
	if halves.is_empty():
		return made
	# which pieces still hang together?
	var group: Dictionary = {}
	for b: int in N:
		if parts[b] == null:
			continue
		if halves.has(b):
			group[b * 2] = b * 2
			group[b * 2 + 1] = b * 2 + 1
		else:
			group[b * 2] = b * 2
	for j: int in range(1, N):
		if state[j] != ON and state[j] != PULLED:
			continue
		var at: Vector3 = BodyMesh.joint_at(j)
		var a: int = _node(halves, PARENT[j], at)
		var c: int = _node(halves, j, at)
		var ga: int = group[a]
		var gc: int = group[c]
		if ga != gc:
			for x: int in group:
				if group[x] == gc:
					group[x] = ga
	# the group with the core stays this dummy
	var c0: int = core()
	var keep: int = group[c0 * 2]
	if halves.has(c0) and _weight(halves, group, group[c0 * 2 + 1]) > _weight(halves, group, keep):
		keep = group[c0 * 2 + 1]
	var others: Dictionary = {}
	for x: int in group:
		if group[x] != keep:
			if not others.has(group[x]):
				others[group[x]] = []
			others[group[x]].append(x)
	var gone: Array[int] = []
	for g: int in others:
		var d: Dummy = Dummy.new()
		d.size = size
		d.piece = true
		d.mode = LIMP
		d.life = 0.0
		d.worth = worth
		d.kept = false
		d._begin()
		d._joined.fill(false)
		d.organs.fill(false)
		for x: int in others[g]:
			@warning_ignore("integer_division")
			var b: int = x / 2
			var old: RigidBody3D = parts[b]
			if halves.has(b):
				var h: Array = halves[b]
				var up: int = x % 2
				if b in [1, 2]:
					d._side = x
				d.skin_k[b] = h[up]
				d._half[b] = up
				d._part(b, old.global_transform, [Flesh.hull(h[up], _rest[b] / size, size), Basis.IDENTITY], (1.0 - float(h[5])) if up == 1 else float(h[5]))
			else:
				d.skin_k[b] = skin_k[b]
				d.bone_k[b] = bone_k[b]
				d._part(b, old.global_transform, [old.get_child(0).shape, old.get_child(0).basis], old.mass / (MASS[b] * size * size))
				gone.append(b)
			d._was[b] = old.linear_velocity + plane.normal * (0.55 if x % 2 == 1 or not halves.has(b) else -0.55)
			d.bone[b] = bone[b]
			for i: int in BodyMesh.BONES:
				if Flesh.part_of(i) == b:
					d.look.joints[i].z = look.joints[i].z
			d.health[b] = health[b]
		for j: int in range(1, N):
			if d.parts[j] != null and d.parts[PARENT[j]] != null:
				var at: Vector3 = BodyMesh.joint_at(j)
				var both: bool = (others[g] as Array).has(_node(halves, j, at)) and (others[g] as Array).has(_node(halves, PARENT[j], at))
				if both and (state[j] == ON or state[j] == PULLED):
					d._joined[j] = true
				elif state[j] == OFF and both:
					d.state[j] = OFF
					d.look.joints[j] = Vector4(0, 0, look.joints[j].z, 0)
			elif d.parts[j] != null and state[j] == OFF:
				d.look.joints[j] = Vector4(0, 0, look.joints[j].z, 0)
		d.look.copy_marks(look)
		d._sore = _sore.duplicate(true)
		d.look.open_up()
		d.look.wear(Flesh.build(d.skin_k), null)
		get_parent().add_child(d)
		made.append(d)
	# this one keeps what is left
	for b: int in halves:
		var up: int = -1
		if group.get(b * 2, -1) == keep:
			up = 0
		if group.get(b * 2 + 1, -1) == keep:
			up = 1 if up < 0 else 2
		if up < 0:
			gone.append(b)
			continue
		var h: Array = halves[b]
		skin_k[b] = h[mini(up, 1)]
		bone_k[b] = null
		_half[b] = mini(up, 1)
		var cs: CollisionShape3D = parts[b].get_child(0)
		cs.shape = Flesh.hull(skin_k[b], _rest[b] / size, size)
		cs.basis = Basis.IDENTITY
		parts[b].mass = maxf(0.25, parts[b].mass * ((1.0 - float(h[5])) if up == 1 else float(h[5])))
		parts[b].linear_velocity += plane.normal * (0.35 if up == 1 else -0.35)
	for j: int in range(1, N):
		if state[j] == GONE:
			continue
		var at: Vector3 = BodyMesh.joint_at(j)
		if gone.has(j) or gone.has(PARENT[j]) or group.get(_node(halves, j, at), -1) != keep or group.get(_node(halves, PARENT[j], at), -1) != keep:
			var torn: bool = state[j] == OFF
			_disconnect(j)
			state[j] = GONE
			if _strings.has(j):
				(_strings[j] as Strings).queue_free()
				_strings.erase(j)
			if not torn:
				look.joints[j] = Vector4(1, 0, look.joints[j].z, 0)
	for h: Hold in holders.duplicate():
		_rehold(h, gone, made, halves)
	# organs: right at the cut they fall out, the others go with their side
	for i: int in 5:
		var b: int = ORGANS[i][1]
		if not organs[i] or parts[b] == null:
			continue
		if halves.has(b):
			var off: float = (halves[b][4] as Plane).distance_to(ORGANS[i][2])
			if absf(off) < (0.050 if i == 0 else 0.034):
				spill(i, (plane.normal * signf(off) + Vector3.UP) * 0.9)
				continue
			var up: int = 1 if off > 0.0 else 0
			if group[b * 2 + up] != keep:
				organs[i] = false
				for d: Dummy in made:
					if d.parts[b] != null and d._side == up + b * 2:
						d.organs[i] = true
		elif gone.has(b):
			organs[i] = false
			for d: Dummy in made:
				if d.parts[b] != null:
					d.organs[i] = true
	_show_guts()
	for d: Dummy in made:
		d._show_guts()
	for b: int in gone:
		if parts[b] != null:
			Hold.release(parts[b])
			parts[b].collision_layer = 0
			parts[b].collision_mask = 0
			parts[b].queue_free()
			parts[b] = null
			skin_k[b] = null
			bone_k[b] = null
	look.open_up()
	look.wear(Flesh.build(skin_k), null)
	wake()
	_apart(made)
	_saw_bones(made, saw)
	if halves.has(0) or halves.has(1) or halves.has(2):
		_lose(1.0)
	else:
		_lose(0.25)
	knock(3.0)
	_draw()
	return made


var _sawing: bool = false
var _half: Dictionary = {}


## Sawing through a skeleton is a lot of triangles: another thread does it, the bones appear a few pictures later.
func _saw_bones(made: Array[Dummy], saw: Array) -> void:
	var all_: Array[Dummy] = [self]
	all_.append_array(made)
	for d: Dummy in all_:
		d._sawing = true
		if d.look.bones != null:
			d.look.bones.visible = false
	var out: Dictionary = {}
	var id: int = WorkerThreadPool.add_task(func() -> void:
		for s: Array in saw:
			out[s[0]] = Flesh.cut(s[1], s[2], Color(0.90, 0.87, 0.80), 0.0035))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
		if not is_inside_tree():
			break
	WorkerThreadPool.wait_for_task_completion(id)
	for d: Variant in all_:
		if not is_instance_valid(d) or not (d as Dummy).is_inside_tree():
			continue
		var x: Dummy = d
		for b: int in x._half:
			if out.has(b) and x.parts[b] != null:
				x.bone_k[b] = out[b][x._half[b]]
		x._half.clear()
		x.look.wear_bones(Flesh.build(x.bone_k))
		if x.look.bones != null:
			x.look.bones.visible = true
		x._sawing = false
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if not is_inside_tree():
			for y: Variant in all_:
				if is_instance_valid(y):
					(y as Dummy)._sawing = false
			return


## Fresh pieces still overlap where they were joined: let them slip apart before they bump into each other.
func _apart(made: Array[Dummy]) -> void:
	var bodies: Array = [parts.filter(func(r: Variant) -> bool: return r != null)]
	for d: Dummy in made:
		bodies.append(d.parts.filter(func(r: Variant) -> bool: return r != null))
	for i: int in bodies.size():
		for k: int in range(i + 1, bodies.size()):
			for a: RigidBody3D in bodies[i]:
				for b: RigidBody3D in bodies[k]:
					a.add_collision_exception_with(b)
	get_tree().create_timer(0.7, false, true).timeout.connect(func() -> void:
		for i: int in bodies.size():
			for k: int in range(i + 1, bodies.size()):
				for a: Variant in bodies[i]:
					for b: Variant in bodies[k]:
						if is_instance_valid(a) and is_instance_valid(b):
							(a as RigidBody3D).remove_collision_exception_with(b))


func _node(halves: Dictionary, b: int, at: Vector3) -> int:
	if not halves.has(b):
		return b * 2
	return b * 2 + (1 if (halves[b][4] as Plane).distance_to(at) >= 0.0 else 0)


func _weight(halves: Dictionary, group: Dictionary, g: int) -> float:
	var w: float = 0.0
	for x: int in group:
		if group[x] == g:
			@warning_ignore("integer_division")
			var b: int = x / 2
			w += MASS[b] * (1.0 if not halves.has(b) else (float(halves[b][5]) if x % 2 == 0 else 1.0 - float(halves[b][5])))
	return w


## A hand that held a part which now belongs to another piece keeps holding it.
func _rehold(h: Hold, gone: Array[int], made: Array[Dummy], halves: Dictionary) -> void:
	var b: int = h.part
	var rest: Vector3 = (h.local + _rest[b]) / size
	if not halves.has(b) and not gone.has(b):
		return
	if halves.has(b) and not gone.has(b):
		var side: float = (halves[b][4] as Plane).distance_to(rest)
		if Flesh.span(skin_k[b], (halves[b][4] as Plane).normal).y > (halves[b][4] as Plane).d + 0.01 == (side > 0.0):
			return
	for d: Dummy in made:
		if d.parts[b] == null:
			continue
		if halves.has(b):
			var n: Vector3 = (halves[b][4] as Plane).normal
			var up: bool = Flesh.span(d.skin_k[b], n).y > (halves[b][4] as Plane).d + 0.01
			if up != ((halves[b][4] as Plane).distance_to(rest) > 0.0):
				continue
		h.move(d)
		return
	h.let_go()


# --- every tick -------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	age += dt
	_flash = maxf(0.0, _flash - dt)
	ko = maxf(0.0, ko - dt)
	_thud -= dt
	_pull(dt)
	_springs(dt)
	if mode != LIMP and ko <= 0.0 and life > 0.0 and linked(0, 1):
		_sore_t -= dt
		_muscles(dt)
		brace = minf(1.0, brace + dt * 0.22)
	_feel_impacts(dt)


## Two things pull on it: whatever is weakest in between gives way.
func _pull(_dt: float) -> void:
	for i: int in range(holders.size() - 1, -1, -1):
		if not holders[i].alive():
			holders.remove_at(i)
	_tension = 0.0
	if holders.is_empty():
		return
	for p: RigidBody3D in parts:
		if p != null:
			p.sleeping = false
	for i: int in holders.size():
		for k: int in range(i + 1, holders.size()):
			var a: Hold = holders[i]
			var c: Hold = holders[k]
			if a.part == c.part:
				continue
			var weak: int = -1
			var open: bool = true
			for j: int in _path(a.part, c.part):
				if state[j] == OFF or state[j] == GONE:
					open = false
				elif state[j] == ON and (weak < 0 or TOUGH[j] * health[j] < TOUGH[weak] * health[weak]):
					weak = j
				elif state[j] == PULLED:
					open = false       # it already gives
					_tension = maxf(_tension, stretch[j] / limit(j))
			if not open or weak < 0:
				continue
			var far: float = a.want().distance_to(c.want()) - a.spot().distance_to(c.spot())
			var needs: float = 0.075 * size * TOUGH[weak] * maxf(health[weak], 0.2)
			_tension = maxf(_tension, clampf(far / needs, 0.0, 1.0) * 0.5)
			if far > needs:
				give(weak)


## How hard it is being pulled apart right now, 0..1. Hands turn this into vibration.
func tension() -> float:
	return clampf(_tension, 0.0, 1.0)


func limit(b: int) -> float:
	return (0.42 if b in [1, 2] else 0.36) * size * lerpf(0.55, 1.0, clampf(health[b], 0.0, 1.0))


## Joints that are coming apart pull themselves back together, until they tear.
func _springs(dt: float) -> void:
	var pulling: float = 0.0
	var most: float = 0.0
	for b: int in range(1, N):
		if state[b] == OFF:
			if not holders.is_empty() and age - float(_last_torn.get(b, -9.0)) > 0.8 and _held_by_hand(b) and socket(b).distance_to(root(b)) < 0.055 * size:
				mend(b)
			continue
		if state[b] != PULLED:
			continue
		var p: RigidBody3D = parts[PARENT[b]]
		var c: RigidBody3D = parts[b]
		var a: Vector3 = socket(b)
		var e: Vector3 = root(b)
		var x: Vector3 = e - a
		var l: float = x.length()
		var ra: Vector3 = a - p.global_position
		var re: Vector3 = e - c.global_position
		var rel: Vector3 = (c.linear_velocity + c.angular_velocity.cross(re)) - (p.linear_velocity + p.angular_velocity.cross(ra))
		var f: Vector3 = x.normalized() * minf(260.0 * size + 700.0 * l, 620.0) * smoothstep(0.0, 0.04, l) + rel * 9.0
		p.apply_force(f, ra)
		c.apply_force(-f, re)
		pulling = maxf(pulling, absf(l - stretch[b]) / dt)
		var before: float = stretch[b] / limit(b)
		stretch[b] = l
		most = maxf(most, l)
		look.joints[b] = Vector4(1, l / size, look.joints[b].z, 0)
		if l > 0.03 * size and not _strings.has(b):
			var s: Strings = Strings.make(self, b, 0.0)
			add_child(s)
			_strings[b] = s
		for mark: float in [0.30, 0.55, 0.80]:      # it cracks on the way
			if before < mark and l / limit(b) >= mark:
				Sfx.play("crack", (a + e) * 0.5, -3.0 + mark * 4.0, 0.15, 0.9 + mark * 0.3)
				Fx.puff((a + e) * 0.5, Vector3.UP, 3, DARK_CHIP, 0.010, 1.5)
				Fx.shock((a + e) * 0.5, 0.35 + mark * 0.4)
		if l > limit(b):
			tear(b)
		elif l < 0.018 * size and rel.length() < 1.5:
			mend(b)
	_creak = lerpf(_creak, clampf(pulling * 0.5, 0.0, 1.0) if most > 0.03 else 0.0, 1.0 - exp(-14.0 * dt))
	Sfx.loop("pull%d" % get_instance_id(), "strain", parts[core()], _creak * 0.9 if _creak > 0.03 else 0.0, 0.8 + most * 0.9)


func _held_by_hand(b: int) -> bool:
	for h: Hold in holders:
		if h.who is Paw and _top(h.part) == _top(b):
			return true
	return false


## Can this arm still hold itself up?
func _usable(b: int) -> bool:
	while b > 1:
		if bone[b] <= 0.0 or (state[b] != ON and state[b] != PULLED):
			return false
		b = PARENT[b]
	return true


## Sitting up, keeping its balance, staggering, walking on its hands.
func _muscles(dt: float) -> void:
	var s: float = clampf(age * 2.0, 0.0, 1.0) * lerpf(0.35, 1.0, brace) * lerpf(0.55, 1.0, clampf(life, 0.0, 1.0))
	if mode == WALK and holders.is_empty() and _stag.length() < 0.4:
		_walk(dt)
	var y: Basis = Basis(Vector3.UP, yaw)
	var sway: float = sin(age * 1.7 + float(get_instance_id() % 7)) * (0.05 + 0.22 * (1.0 - brace))
	var swing: float = sin(_step) if mode == WALK else 0.0
	var lean: Basis = Basis(Vector3.RIGHT, -0.16 if mode == WALK else 0.0)
	# staggering: short, quick steps the way it was hit, body leaning against it
	if _stag.length() > 0.15:
		var way: Vector3 = _stag.normalized()
		lean = (y.inverse() * Basis(Vector3.UP.cross(way).normalized(), 0.32 * minf(_stag.length(), 1.5)) * y) * lean
		_hop -= dt
		for b: int in [0, 1]:
			var v: Vector3 = parts[b].linear_velocity
			v.x = lerpf(v.x, _stag.x, 0.30)
			v.z = lerpf(v.z, _stag.z, 0.30)
			parts[b].linear_velocity = v
		if _hop <= 0.0:
			_hop = 0.24
			parts[0].apply_central_impulse(Vector3.UP * parts[0].mass * 0.9)
			Sfx.play("step", parts[0].global_position, -10.0, 0.15)
		_stag *= exp(-1.9 * dt)
	_turn(0, y * Basis(Vector3.BACK, swing * 0.12), s, dt)
	_turn(1, y * lean * Basis(Vector3.BACK, sway + swing * 0.16), s, dt)
	if state[2] == ON or state[2] == PULLED:
		_turn(2, y * Basis(Vector3.BACK, -sway), s, dt)
	for side: int in [-1, 1]:
		var b: int = 3 if side < 0 else 6
		if parts[b] == null or not _usable(b):
			continue
		if _sore_t > 0.0 and side == _sore_side and parts[_wound] != null and _usable(b + 2):
			_press(b + 2)
			continue
		var fling_: float = minf(_stag.length(), 1.6)
		var fwd: float = 0.35 + swing * side * 0.9 if mode == WALK else 0.30
		var arm: Basis = y * Basis(Vector3.RIGHT, fwd + fling_ * 0.5) * Basis(Vector3.BACK, (0.42 + fling_ * 0.55) * side)
		_turn(b, arm, s, dt)
		if parts[b + 1] != null and _usable(b + 1):
			_turn(b + 1, arm * Basis(Vector3.RIGHT, 0.55) * Basis(Vector3.BACK, -0.20 * side), s, dt)
			if parts[b + 2] != null and _usable(b + 2):
				_turn(b + 2, arm * Basis(Vector3.RIGHT, 0.55), s, dt)


func _turn(b: int, to: Basis, s: float, _dt: float) -> void:
	var r: RigidBody3D = parts[b]
	if r == null:
		return
	var q: Quaternion = (to * r.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var ang: float = q.get_angle()
	var w: Vector3 = q.get_axis() * minf(ang * (22.0 if b < 3 else 11.0), 9.0) if ang > 0.004 else Vector3.ZERO
	r.angular_velocity = r.angular_velocity.lerp(w, minf(MUSCLE[b] * s, 0.8))


func _walk(dt: float) -> void:
	var at: Vector3 = parts[0].global_position
	if _goal == Vector3.ZERO or Vector2(at.x - _goal.x, at.z - _goal.z).length() < 0.8 or randf() < dt * 0.05:
		var a: float = randf() * TAU
		_goal = Vector3(clampf(at.x + cos(a) * 6.0, -18.0, 18.0), at.y, clampf(at.z + sin(a) * 6.0, -12.0, 18.0))
	var to: Vector3 = _goal - at
	var want: float = atan2(-to.x, -to.z)
	yaw = rotate_toward(yaw, want, dt * 1.4)
	var before: float = _step
	_step += dt * 5.2
	if absf(parts[0].linear_velocity.y) < 1.5 and absf(angle_difference(yaw, want)) < 0.9:
		var fwd: Vector3 = Vector3(-sin(yaw), 0, -cos(yaw)) * 1.15 * size
		for b: int in [0, 1]:
			var v: Vector3 = parts[b].linear_velocity
			v.x = lerpf(v.x, fwd.x, 0.30)
			v.z = lerpf(v.z, fwd.z, 0.30)
			parts[b].linear_velocity = v
	if int(before / PI) != int(_step / PI):
		if absf(parts[0].linear_velocity.y) < 0.6:
			parts[0].apply_central_impulse(Vector3.UP * parts[0].mass * 1.6 * size)
			parts[1].apply_central_impulse(Vector3.UP * parts[1].mass * 0.8 * size)
		Sfx.play("step", at, -14.0, 0.15)


## Notices landings and crashes by how suddenly a part stops.
func _feel_impacts(dt: float) -> void:
	var c: int = core()
	var top: float = middle().y
	var worst: float = 0.0
	var where: int = c
	var moving: float = 0.0
	for b: int in N:
		if parts[b] == null:
			continue
		var v: Vector3 = parts[b].linear_velocity
		moving = maxf(moving, v.length())
		if b < 3 or b == c:
			var dv: float = (v - _was[b]).length() - 9.8 * dt
			if dv > worst and _was[b].length() > v.length():
				worst = dv
				where = b
		_was[b] = v
	if top > peak:
		peak = top
	if not holders.is_empty():
		flight_from = middle()             # a throw starts where the hand lets go
	if moving < 0.25:
		_calm += dt
		if _calm > 0.5:
			peak = top
			flight_from = middle()
	else:
		_calm = 0.0
	if worst > 2.2 and _thud <= 0.0 and holders.is_empty():
		_thud = 0.16
		var at: Vector3 = parts[where].global_position
		Sfx.play("thud", at, clampf(-16.0 + worst * 1.6, -14.0, 3.0), 0.12)
		var far: float = Vector2(at.x - flight_from.x, at.z - flight_from.z).length()
		if far > 12.0 and not piece:
			Game.record("throw", far)
			Game.tell("throw", {"far": far, "dummy": self, "at": at})
			give_points("%d M FLIGHT" % roundi(far), roundi(far * 0.9), at)
		flight_from = middle()
		if worst > 4.5:
			knock(1.0 + worst * 0.2)
			Fx.dust(at + Vector3.DOWN * 0.1, clampf(worst * 0.12, 0.4, 1.6))
			if worst > 7.0:
				hurt_bone(where, worst * 0.055, at)
				_lose(worst * 0.03)
			var fell: float = peak - top
			if fell > 3.0 and not piece:
				Game.record("drop", fell)
				Game.tell("drop", {"height": fell, "dummy": self, "at": at})
				give_points("%d M DROP" % roundi(fell), roundi(fell * 2.5), at)
			if fell > 11.0:
				_lose(1.0)
				_soreness(where, rest_point(where, at + Vector3.DOWN * 0.08), fell * 0.09, at, Vector3.DOWN)
				var loose: Array[int] = [3, 6, 4, 7, 2, 5, 8]
				loose.shuffle()
				var n: int = randi() % 2 + int(fell > 20.0)
				for j: int in loose:
					if n > 0 and state[j] == ON:
						n -= 1
						if randf() < 0.55:
							hurt_bone(j, 2.0, root(j))
						else:
							tear(j, Vector3(randf_range(-1, 1), 1, randf_range(-1, 1)) * 5.0, "TORN OFF")
			if fell > 3.0:
				peak = top


# --- looks --------------------------------------------------------------------------

func _process(_dt: float) -> void:
	if _calm > 1.5 and _flash <= 0.0 and age > 2.0 and holders.is_empty() and mode == LIMP:
		return
	_draw()


func _draw() -> void:
	var lo: Vector3 = Vector3.INF
	var hi: Vector3 = -Vector3.INF
	var s: Basis = Basis.from_scale(Vector3.ONE * size)
	for b: int in N:
		if parts[b] == null:
			continue
		var t: Transform3D = parts[b].global_transform
		lo = lo.min(t.origin)
		hi = hi.max(t.origin)
		var m: Transform3D = t * Transform3D(s, -_rest[b])
		look.set_bone(b, m)
		if b in [5, 8]:
			look.set_fingers(-1 if b == 5 else 1, m, [0.35, 0.38, 0.2])
	look.fit(lo - Vector3.ONE * 0.4 * size, hi + Vector3.ONE * 0.4 * size)
	look.coat.set_shader_parameter("hurt", _flash * 1.2)
	look.show_pose()
