class_name Paw
extends Node3D
## One hand. The part that moves you is copied from the owner's cave game (molehaul), with its numbers:
##   FREE   in the air
##   TOUCH  planted on something: your body moves opposite to your hand
##   GRAB   holding on with grip
##   GLIDE  just pushed off: brushes over things without catching on them
## The second half is about what the hand holds: a weapon, a dummy, a lever.

enum { FREE, TOUCH, GRAB, GLIDE }

const RADIUS: float = 0.075
const STICK: float = 0.012        ## lift off this far and the hand lets go
const GRAB_REACH: float = 0.09    ## extra reach when squeezing grip
const GRAB_WINDOW: float = 0.22   ## squeeze this long before touching and it still catches
const BREAK_DIST: float = 0.65    ## the hand lets go if your real hand gets this far away
const FLOOR_Y: float = 0.65       ## surfaces flatter than this count as ground

var player: Player
var ctrl: XRController3D          ## grip pose: where the hand is, and how a handle lies in the fist
var point: XRController3D         ## aim pose: where a gun in this hand points
var other: Paw
var left: bool = false

# filled in by the player (or by tests)
var grip: bool = false
var trigger: bool = false
var grip_edge: bool = false
var trigger_edge: bool = false

var state: int = FREE
var pos: Vector3 = Vector3.ZERO      ## where the hand really is
var normal: Vector3 = Vector3.UP
var push: Vector3 = Vector3.ZERO     ## how far this hand wants to move the body
var speed: float = 0.0               ## how fast you are moving this hand, m/s
var hand_vel: Vector3 = Vector3.ZERO ## the hand's movement relative to your body
var world_vel: Vector3 = Vector3.ZERO

var item: Item = null                ## a weapon or tool this hand holds
var hold: Hold = null                ## a dummy this hand holds
var handle: Handle = null            ## a lever, a crank, a rope
var fist: AnimatableBody3D           ## the solid hand: pushes dummies, carries what you grab
var curl: Array[float] = [0.0, 0.0, 0.0]
var fake: Dictionary = {}            ## tests and pictures can press buttons here

var _last_local: Vector3 = Vector3.ZERO
var _last_pos: Vector3 = Vector3.ZERO
var _sag: float = 0.0
var _glide_t: float = 0.0
var _since_grip: float = 9.0
var _touch_cool: float = 0.0
var _shape: SphereShape3D = SphereShape3D.new()
var _spin: Vector3 = Vector3.ZERO
var _last_basis: Basis = Basis.IDENTITY
var _soft: float = 0.0               ## the solid hand stays out of the way this long after letting go
var _punch: float = 0.0
var _rumble: float = 0.0
var _last_fist: Vector3 = Vector3.ZERO


func setup(p: Player, c: XRController3D, a: XRController3D, is_left: bool) -> void:
	player = p
	ctrl = c
	point = a
	left = is_left
	top_level = true
	_shape.radius = RADIUS
	fist = AnimatableBody3D.new()
	fist.sync_to_physics = false
	fist.top_level = true
	fist.collision_layer = 16
	fist.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.058
	cs.shape = s
	fist.add_child(cs)
	add_child(fist)
	reset()


# --- moving you: copied from molehaul ---------------------------------------------------

func target() -> Vector3:
	var chest: Vector3 = player.head_pos() + Vector3.DOWN * 0.22
	var off: Vector3 = (ctrl.global_position - chest) * Game.t("arm")
	return chest + off.limit_length(1.25)


func reset() -> void:
	state = FREE
	push = Vector3.ZERO
	pos = target()
	_last_local = pos - player.head_pos()
	if is_inside_tree() and player.is_inside_tree():
		pos = _sweep(player.head_pos() + Vector3.DOWN * 0.1, pos)[0]   # never start behind a wall
	_last_pos = pos


func _space() -> PhysicsDirectSpaceState3D:
	return player.get_world_3d().direct_space_state


## Moves a ball from a to b and stops at rock. Returns [end position, hit?, normal].
func _sweep(a: Vector3, b: Vector3) -> Array:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.collision_mask = 1
	for attempt: int in 3:
		q.transform.origin = a
		q.motion = b - a
		var r: PackedFloat32Array = _space().cast_motion(q)
		if r[0] >= 1.0:
			return [b, false, Vector3.UP]
		var at: Vector3 = a + (b - a) * r[0]
		q.transform.origin = a + (b - a) * minf(r[1] + 0.02, 1.0)
		q.motion = Vector3.ZERO
		var info: Dictionary = _space().get_rest_info(q)
		if r[0] < 0.001:
			# started flush with the rock: ease off it, so moving away is never "blocked"
			q.transform.origin = a
			var start: Dictionary = _space().get_rest_info(q)
			var out: Vector3 = start["normal"] if not start.is_empty() else (b - a).normalized()
			if attempt < 2 and out.dot(b - a) > 0.0:
				a += out * 0.006
				continue
		var n: Vector3 = info["normal"] if not info.is_empty() else -(b - a).normalized()
		return [at + n * 0.002, true, n]
	return [a, true, -(b - a).normalized()]


## The rock within reach of p, or an empty dictionary.
func _rock(p: Vector3, extra: float) -> Dictionary:
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = RADIUS + extra
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	q.transform.origin = p
	return _space().get_rest_info(q)


## You can grip walls, roofs and ledges, but not the ground you stand on.
func _can_grab() -> bool:
	if busy():
		return false
	var r: Dictionary = _rock(pos, GRAB_REACH)
	if r.is_empty():
		return false
	var n: Vector3 = r["normal"]
	return n.y < FLOOR_Y or pos.y > player.head_pos().y - 0.40


func solve(dt: float) -> void:
	var to: Vector3 = target()
	var local: Vector3 = to - player.head_pos()
	hand_vel = hand_vel.lerp((local - _last_local) / dt, 0.5)
	_last_local = local
	speed = hand_vel.length()
	push = Vector3.ZERO
	_touch_cool -= dt
	_glide_t += dt
	if handle != null:      # a hand on a lever does not push you about
		state = FREE
		pos = to
		return
	_since_grip = 0.0 if grip_edge else _since_grip + dt
	if grip_edge and _thing_near():
		_since_grip = 9.0   # reaching for a tool or stone on a ledge takes the thing, not the ledge

	if state == GRAB:
		if grip and pos.distance_to(to) < BREAK_DIST * 1.6 and not _rock(pos, GRAB_REACH + 0.08).is_empty():
			push = pos - to
			return
		state = FREE
	if grip and _since_grip < GRAB_WINDOW and _can_grab():
		state = GRAB
		_since_grip = 9.0
		push = pos - to
		Sfx.play("grab", pos, -5.0)
		buzz(0.5, 0.05)
		return

	if state == TOUCH:
		var off: Vector3 = to - pos
		var way: Array = _sweep(pos, to)
		var blocked: bool = way[1] and (way[0] as Vector3).distance_to(pos) < 0.05
		if off.length() < BREAK_DIST and (blocked or (off.length() < 0.16 and not _rock(to, STICK).is_empty())):
			if normal.y < FLOOR_Y:   # a bare paw can push off a wall, but slides down if you just lean on it
				_sag = minf(_sag + 16.0 * dt, 6.0)
				if _sag > 1.0:
					pos = _sweep(pos, pos + Vector3.DOWN * (_sag - 1.0) * dt)[0]
			push = pos - to
			return
		state = FREE

	if pos.distance_to(to) > BREAK_DIST:
		pos = player.head_pos() + Vector3.DOWN * 0.15
	var r: Array = _sweep(pos, to)
	pos = r[0]
	if not r[1]:
		if state == GLIDE and _glide_t > 0.05 and _rock(pos, 0.03).is_empty():
			state = FREE
		return
	normal = r[2]
	if busy() and normal.y < FLOOR_Y:
		return   # the hand with a tool never catches on walls, so you can swing freely
	if state == GLIDE:
		# still brushing along after a push: only catch again if you clearly push again
		if _glide_t < 0.10 or hand_vel.dot(-normal) < 0.9:
			var rest: Vector3 = to - pos
			pos = _sweep(pos, pos + rest - normal * rest.dot(normal))[0]
			push = normal * maxf(0.0, (pos - to).dot(normal))
			return
	state = TOUCH
	_sag = 0.0
	push = pos - to
	if _touch_cool <= 0.0:
		_touch_cool = 0.12
		var hard: float = clampf(speed / 4.0, 0.1, 1.0)
		Sfx.play("step", pos, linear_to_db(hard) - 4.0, 0.10)
		buzz(0.15 + 0.5 * hard, 0.03)


## Called when you push off: stop holding, and don't catch again straight away.
func let_go_of_rock() -> void:
	if state == TOUCH:
		state = GLIDE
		_glide_t = 0.0


## Where the hand is drawn: free hands follow the controller exactly, planted ones stay on the rock.
func shown() -> Vector3:
	var to: Vector3 = target()
	return to if state == FREE and pos.distance_to(to) < 0.25 else pos


# --- end of the copied part ---------------------------------------------------------------

func buzz(amp: float, secs: float) -> void:
	if is_instance_valid(ctrl):
		ctrl.trigger_haptic_pulse("haptic", 0.0, clampf(amp, 0.0, 1.0), secs, 0.0)


func busy() -> bool:
	return item != null or hold != null


## How a gun lies in this hand: -z is where it points.
func aim() -> Basis:
	var b: Basis = point.global_basis.orthonormalized()
	if not player.scripted and not point.get_has_tracking_data():
		b = knuckles() * Basis(Vector3.RIGHT, 0.35)
	return b


## The hand itself, made from the grip pose: -z forward over the knuckles, y towards the thumb.
func knuckles() -> Basis:
	var g: Basis = ctrl.global_basis.orthonormalized()
	return Basis(g.x, -g.z, g.y)


func palm() -> Vector3:
	return shown() + aim() * Vector3(0.028 if left else -0.028, -0.005, -0.030)


## Where the hand is drawn this moment: [place, orientation] (see knuckles for the axes).
func pose() -> Transform3D:
	if item != null:
		return item.hand_pose(self)
	if handle != null:
		return Transform3D(aim(), handle.point_for(self))
	return Transform3D(aim(), shown())


# --- things you hold ------------------------------------------------------------------------

func handle_items(dt: float) -> void:
	world_vel = world_vel.lerp((pos - _last_pos) / dt, 0.4)
	_last_pos = pos
	var turned: Quaternion = (ctrl.global_basis.orthonormalized() * _last_basis.inverse()).get_rotation_quaternion()
	_spin = _spin.lerp(turned.get_axis() * turned.get_angle() / dt if turned.get_angle() > 0.001 else Vector3.ZERO, 0.4)
	_last_basis = ctrl.global_basis.orthonormalized()
	_soft -= dt
	_punch -= dt
	if item != null and not is_instance_valid(item):
		item = null
	if hold != null and not hold.alive():
		hold = null
		_soft = 0.3
	if handle != null and (not grip or not is_instance_valid(handle)):
		if is_instance_valid(handle):
			handle.drop(self)
		handle = null
	if grip_edge and not busy() and handle == null and state != GRAB:
		_pick_up()
	if item != null:
		if trigger_edge:
			item.use(self, true)
		elif not trigger:
			item.use(self, false)
		if item != null and not grip:
			item.leave(self)
	elif trigger_edge and hold == null and handle == null:
		Item.set_off(self)
	if hold != null:
		_feel_hold(dt)
		if not grip:
			_let_go_of_dummy()


## The nearest thing the hand could take: [distance, what kind, the thing, extra].
func _nearest() -> Array:
	var p: Vector3 = palm()
	var best: Array = [0.17, "", null, null]
	var h: Handle = Handle.near(p, 0.17)
	if h != null:
		best = [h.point_for(self).distance_to(p) * 0.8, "handle", h, null]
	for i: Item in Item.all:
		var d: Array = i.reach(self, p)
		# something small lying against or under a body is what you reach for, not the body
		var far: float = float(d[0]) * (0.35 if i.id.begins_with("organ_") else 1.0)
		if far < float(best[0]):
			best = [far, "item", i, d[1]]
	# a dummy: whatever part the palm touches
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.105
	q.shape = s
	q.collision_mask = Dummy.LAYER
	q.transform.origin = p
	var info: Dictionary = _space().get_rest_info(q)
	if not info.is_empty():
		var far: float = (info["point"] as Vector3).distance_to(p) * 0.9 + 0.02
		if far < float(best[0]):
			var o: Object = instance_from_id(info["collider_id"])
			if o != null and o.has_meta(&"dummy"):
				best = [far, "dummy", o.get_meta(&"dummy"), [o.get_meta(&"part"), info["point"]]]
	return best


func _thing_near() -> bool:
	return not busy() and (_nearest()[1] != "" or player.pouch(self))


func _pick_up() -> void:
	var b: Array = _nearest()
	match b[1]:
		"handle":
			handle = b[2]
			handle.take(self)
			buzz(0.4, 0.04)
			Sfx.play("grab", pos, -6.0)
		"item":
			(b[2] as Item).take(self, b[3])
		"dummy":
			_grab_dummy(b[2], b[3][0], b[3][1])
		_:
			if player.pouch(self):
				player.give_ammo(self)


func _grab_dummy(d: Dummy, part: int, at: Vector3) -> void:
	_place_fist(1.0)
	hold = Hold.make(d, part, at.lerp(fist.global_position, 0.6), fist, self)
	# hold it where it was touched: the hand and the spot meet
	hold.at = Vector3.ZERO
	hold.repin()
	_rumble = 0.0
	buzz(0.6, 0.05)
	Sfx.play("grab_body", pos, -3.0)


## The harder you pull, the more it shakes.
func _feel_hold(dt: float) -> void:
	var t: float = hold.dummy.tension()
	_rumble -= dt
	if t > 0.12 and _rumble <= 0.0:
		_rumble = lerpf(0.07, 0.022, t)
		buzz(t * t * 0.9 + 0.1, 0.03)
	var r: RigidBody3D = hold.dummy.parts[hold.part]
	if r != null:
		r.angular_velocity = r.angular_velocity.lerp(_spin.limit_length(14.0), 0.10)


func _let_go_of_dummy() -> void:
	var d: Dummy = hold.dummy
	var b: int = hold.part
	hold.let_go()
	hold = null
	_soft = 0.35
	if d != null and is_instance_valid(d) and d.parts[b] != null:
		var v: Vector3 = world_vel * 1.15
		if v.length() > 1.2:
			d.fling(b, v.limit_length(15.0))
			if v.length() > 4.0:
				Sfx.play("whoosh", pos, -6.0)


## Drop whatever this hand has, without throwing it.
func empty() -> void:
	if item != null:
		item.leave(self)
	if hold != null:
		hold.let_go()
		hold = null
	if handle != null:
		handle.drop(self)
		handle = null


func _place_fist(_k: float) -> void:
	fist.global_position = shown()


## The solid hand, once per physics tick. Closed and fast it is a punch.
func _physics_process(dt: float) -> void:
	if player == null or player.flat:
		return
	var to: Vector3 = shown()
	var v: Vector3 = (to - _last_fist) / dt
	if to.distance_to(_last_fist) > 1.0:
		v = Vector3.ZERO
	fist.collision_layer = 16 if not busy() and handle == null and _soft <= 0.0 else 0
	if not busy() and handle == null and _punch <= 0.0 and v.length() > 2.6 and _soft <= 0.0:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_last_fist - v.normalized() * 0.03, to + v.normalized() * 0.07, Dummy.LAYER)
		var h: Dictionary = _space().intersect_ray(q)
		if not h.is_empty():
			var o: Object = h["collider"]
			if o.has_meta(&"dummy"):
				_punch = 0.28
				var hard: float = minf(v.length(), 11.0)
				var closed: bool = curl[0] > 0.5 or grip
				(o.get_meta(&"dummy") as Dummy).smack(o.get_meta(&"part"), h["position"], v.normalized() * hard * (2.6 if closed else 1.5), "PUNCH" if closed else "SLAP", clampf((hard - 3.0) * 0.045, 0.0, 0.4) if closed else 0.02)
				buzz(minf(1.0, hard * 0.14), 0.06)
	_last_fist = to
	fist.global_transform = Transform3D(aim(), to)


# --- looks ------------------------------------------------------------------------------------

func fingers(dt: float) -> void:
	var g: float = fake.get("grip", ctrl.get_float("grip"))
	var t: float = fake.get("trigger", ctrl.get_float("trigger"))
	var t_near: bool = ctrl.is_button_pressed("trigger_touch") or t > 0.05
	var th_near: bool = fake.has("thumb") or ctrl.is_button_pressed("ax_touch") or ctrl.is_button_pressed("by_touch") or ctrl.is_button_pressed("primary_touch")
	var want: Array[float] = [maxf(0.18 if t_near else 0.0, t), g, 0.55 if th_near else 0.05]
	if item != null:
		want = item.fingers(self, t)
	elif hold != null or handle != null:
		want = [0.72, 0.76, 0.6]
	elif state == GRAB:
		want = [0.55, 0.55, 0.3]
	elif state == TOUCH:
		want = [0.02, 0.02, 0.0]
	for i: int in 3:
		curl[i] = lerpf(curl[i], want[i], 1.0 - exp(-24.0 * dt))
