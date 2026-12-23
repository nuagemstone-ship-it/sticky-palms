class_name Machines
extends Node3D
## The scenarios on the plate: press, rip rig, wrecking ball, cannon, crash track, range.
## Each one has a button that puts a fresh dummy where it is needed.

var yard: Yard
var player: Player

# press
var head: AnimatableBody3D
var _press: float = 0.0            ## 0 up .. 1 down
var _press_to: float = 0.0
var _crushed: Dictionary = {}
var _bang: bool = false
# rig
var clamps: Array[AnimatableBody3D] = []
var _rig: Array[Hold] = []
var _rig_dummy: Dummy
var rig_lever: Handle
var _span: float = 0.55
var _rig_v: float = 0.0
# ball
var ball: RigidBody3D
var _chain: MeshInstance3D
var _ball_joint: RID
const HOOK: Vector3 = Vector3(22.0, 9.0, -24.0)
const ROPE: float = 6.95
var _pull: float = 0.0
# cannon
var barrel: Node3D
var cannon_lever: Handle
var _pitch: float = 16.0
var _load: Dummy
# cart
var cart: AnimatableBody3D
var _cart_v: float = 0.0
var _cart_on: bool = false
var _cart_back: float = 0.0
var _seat: Array[Hold] = []
var _cart_dummy: Dummy
var bricks: Array[RigidBody3D] = []
var _brick_mm: MultiMesh
# range
var sleds: Array[AnimatableBody3D] = []
var _targets: Array[Dummy] = [null, null, null]
var _sled_hold: Array = [null, null, null]
var _t: float = 0.0
var _again: Array[float] = [0.0, 0.0, 0.0]
var range_on: bool = true


func _ready() -> void:
	_make_press()
	_make_rig()
	_make_ball()
	_make_cannon()
	_make_cart()
	_make_range()
	_make_loose()


func _kine(model: String, at: Vector3) -> AnimatableBody3D:
	var b: AnimatableBody3D = AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_child(Mat.node(model))
	Mat.collide(b, model)
	b.position = at
	add_child(b)
	return b


func _button(text: String, at: Vector3, turn: float, what: Callable, red: bool = true) -> void:
	var b: Push = Push.make(text, "button" if red else "button_grey", 1.5, 0.05)
	yard._post(b, at, turn)
	b.pressed.connect(what)


func _lever(text: String, at: Vector3, turn: float, mid: bool) -> Handle:
	var h: Handle = Handle.make(mid)
	var c: StaticBody3D = StaticBody3D.new()
	c.collision_layer = 1
	c.collision_mask = 0
	c.add_child(Mat.node("lever_base"))
	Mat.collide(c, "lever_base")
	c.position = at
	c.rotation.y = turn
	add_child(c)
	h.position = Vector3(0, 0.82, 0)
	c.add_child(h)
	var l: Label3D = Mat.text(text, 0.075)
	l.position = Vector3(0, 0.52, 0.175)
	l.visibility_range_end = 9.0
	c.add_child(l)
	return h


func _dummy(at: Vector3, how: int, turn: float = PI) -> Dummy:
	while yard.whole_ones() >= Yard.MOST:
		if not yard._remove_oldest(false):
			break
	var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, turn), at), how)
	yard.add_child(d)
	Sfx.play("spawn", at, -5.0)
	return d


# --- press ---------------------------------------------------------------------------------

func _make_press() -> void:
	head = _kine("press_head", Vector3(19.0, 3.6, -8.0))
	var h: Handle = _lever("PRESS", Vector3(16.6, 0, -6.3), 0.0, false)
	h.set_value(0.0)
	h.moved.connect(func(v: float) -> void: _press_to = 1.0 if v > 0.55 else 0.0)
	_button("DUMMY", Vector3(17.4, 0, -6.1), 0.0, func() -> void: _dummy(Vector3(19.0, 0.42, -8.0), Dummy.LIMP))


func _press_step(dt: float) -> void:
	var was: float = _press
	_press = move_toward(_press, _press_to, dt * (0.85 if _press_to > 0.5 else 0.40))
	head.position.y = lerpf(3.6, 0.46, _press * _press if _press_to > 0.5 else _press)
	Sfx.loop("press", "loop_press", head, 0.6 if was != _press else 0.0, 1.15 if _press_to > 0.5 else 0.85)
	if _press_to < 0.5:
		_bang = false
		_crushed.clear()
	if _press > 0.90 and _press_to > 0.5:
		for d: Dummy in Dummy.all.duplicate():
			for b: int in Dummy.N:
				if d.parts[b] == null:
					continue
				var l: Vector3 = d.parts[b].global_position - Vector3(19.0, 0.35, -8.0)
				if absf(l.x) < 0.95 and absf(l.z) < 0.85 and l.y < 0.40 and not _crushed.has(d.get_instance_id() * 10 + b):
					_crushed[d.get_instance_id() * 10 + b] = true
					_crush(d, b)
	if _press >= 1.0 and not _bang:
		_bang = true
		Sfx.play("press_hit", head.global_position, 3.0)
		Fx.dust(Vector3(19, 0.45, -8), 1.8)
		Fx.shock(Vector3(19, 0.6, -8), 1.0)


## Flat: every bone in it goes.
func _crush(d: Dummy, b: int) -> void:
	var at: Vector3 = d.parts[b].global_position
	d.hurt_bone(b, 3.0, at)
	d._soreness(b, d.rest_point(b, at + Vector3.UP * 0.06), 2.2, at, Vector3.DOWN)
	d._lose(1.0)
	d.knock(8.0)
	Fx.puff(at, Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), 8, Dummy.DARK_CHIP, 0.020, 4.0)
	if randf() < 0.5 and b > 0:
		d.tear(b, Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)) * 6.0, "CRUSHED")
	if b == 1 or b == 2:
		Game.tell("crushed", {"dummy": d})
		d.give_points("CRUSHED", 40, at)


# --- rip rig ---------------------------------------------------------------------------------

func _make_rig() -> void:
	for s: int in [-1, 1]:
		var c: AnimatableBody3D = _kine("clamp", Vector3(19.0 + s * 0.55, 1.30, 2.0))
		c.collision_layer = 0
		clamps.append(c)
	rig_lever = _lever("PULL", Vector3(17.6, 0, 3.7), 0.0, true)
	_button("DUMMY", Vector3(18.5, 0, 3.9), 0.0, _rig_load)
	_button("LET GO", Vector3(19.4, 0, 3.9), 0.0, _rig_free, false)


func _rig_free() -> void:
	for h: Hold in _rig:
		h.let_go()
	_rig.clear()
	Sfx.play("mag_out", clamps[0].global_position, 0.0)


## Hangs a dummy up by both hands.
func _rig_load() -> void:
	_rig_free()
	_span = 0.62
	for i: int in 2:
		clamps[i].position.x = 19.0 + (-1.0 if i == 0 else 1.0) * _span
	var d: Dummy = _dummy(Vector3(19.0, 0.86, 2.0), Dummy.LIMP, 0.0)
	_rig_dummy = d
	d.kept = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(d):
		return
	for i: int in 2:
		var b: int = 5 if i == 0 else 8
		var h: Hold = Hold.make(d, b, d.parts[b].global_position, clamps[i], self)
		h.at = Vector3(0, -0.14, 0)
		h.repin()
		_rig.append(h)


func _rig_step(dt: float) -> void:
	var want: float = rig_lever.value
	_rig_v = lerpf(_rig_v, want * 0.55, 1.0 - exp(-5.0 * dt))
	var before: float = _span
	_span = clampf(_span + _rig_v * dt, 0.45, 2.25)
	for i: int in 2:
		clamps[i].position.x = 19.0 + (-1.0 if i == 0 else 1.0) * _span
	Sfx.loop("rig", "loop_press", clamps[0], clampf(absf(_span - before) / dt * 1.2, 0.0, 0.5), 1.3)
	if not _rig.is_empty() and _rig_dummy != null and is_instance_valid(_rig_dummy):
		var gone: bool = false
		for j: int in range(1, Dummy.N):
			gone = gone or _rig_dummy.state[j] == Dummy.OFF
		if gone and _rig_dummy.kept:
			_rig_dummy.kept = false
			Game.tell("rigged", {"dummy": _rig_dummy})
			_rig_dummy.give_points("PULLED APART", 40, _rig_dummy.middle())
	for i: int in range(_rig.size() - 1, -1, -1):
		if not _rig[i].alive():
			_rig.remove_at(i)


# --- wrecking ball ------------------------------------------------------------------------------

func _make_ball() -> void:
	ball = RigidBody3D.new()
	ball.collision_layer = 8
	ball.collision_mask = 1 | 2 | 8
	ball.mass = 260.0
	ball.linear_damp = 0.02
	ball.angular_damp = 0.8
	ball.continuous_cd = true
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.85
	cs.shape = s
	ball.add_child(cs)
	ball.add_child(Mat.node("wball"))
	ball.position = HOOK + Vector3.DOWN * (ROPE + 1.1)
	add_child(ball)
	_chain = Mat.node("chain")
	_chain.top_level = true
	add_child(_chain)
	_ball_joint = PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_pin(_ball_joint, ball.get_rid(), Vector3(0, ROPE + 1.1, 0), RID(), HOOK)
	var h: Handle = _lever("PULL BACK", Vector3(18.4, 0, -20.4), 0.0, false)
	h.set_value(0.0)
	h.moved.connect(func(v: float) -> void:
		if v < 0.5 and _pull > 0.5:
			Sfx.play("mag_out", ball.global_position, 4.0)
		_pull = v)
	_button("3 DUMMIES", Vector3(19.3, 0, -20.2), 0.0, func() -> void:
		for i: int in 3:
			_dummy(Vector3(21.2 + i * 0.95, 0.05, -25.4 - absf(i - 1.0) * 0.3 + 1.0), Dummy.STAND, PI))
	var hit: Callable = func(o: Node) -> void:
		var v: float = ball.linear_velocity.length()
		if o.has_meta(&"dummy") and v > 2.0:
			var d: Dummy = o.get_meta(&"dummy")
			var b: int = o.get_meta(&"part")
			d.smack(b, d.parts[b].global_position, ball.linear_velocity.limit_length(9.0) * 9.0, "WRECKING BALL", clampf(v * 0.12, 0.2, 1.4))
			Sfx.play("wreck_hit", ball.global_position, clampf(v - 6.0, -4.0, 4.0))
			Fx.shock(ball.global_position, 1.0)
			Game.tell("wrecked", {"dummy": d})
	ball.contact_monitor = true
	ball.max_contacts_reported = 6
	ball.body_entered.connect(hit)


func _exit_tree() -> void:
	if _ball_joint.is_valid():
		PhysicsServer3D.free_rid(_ball_joint)


func _ball_step(_dt: float) -> void:
	if _pull > 0.05:
		# drawn back along +z, up to about 60 degrees
		var a: float = _pull * 1.05
		var goal: Vector3 = HOOK + Vector3(0, -cos(a), sin(a)) * (ROPE + 1.1)
		ball.sleeping = false
		ball.linear_velocity = (goal - ball.global_position).limit_length(2.0) * 2.4
	var from: Vector3 = ball.global_transform * Vector3(0, 1.1, 0)
	var y: Vector3 = HOOK - from
	var l: float = maxf(y.length(), 0.1)
	y /= l
	var x: Vector3 = y.cross(Vector3(0, 0.1, 1)).normalized()
	_chain.global_transform = Transform3D(Basis(x, y * l, x.cross(y)), from)


# --- cannon ----------------------------------------------------------------------------------------

func _make_cannon() -> void:
	barrel = Mat.node("cannon")
	barrel.position = Vector3(-26.0, 1.35, 13.0)
	add_child(barrel)
	cannon_lever = _lever("AIM", Vector3(-23.9, 0, 14.6), 0.0, true)
	_button("LOAD", Vector3(-23.0, 0, 14.8), 0.0, _cannon_load, false)
	_button("FIRE", Vector3(-22.1, 0, 14.8), 0.0, _cannon_fire)


func _cannon_load() -> void:
	if _load != null and is_instance_valid(_load):
		return
	_load = _dummy(barrel.global_transform * Vector3(0, -0.3, -1.6), Dummy.LIMP)
	_load.kept = true
	for p: RigidBody3D in _load.parts:
		p.freeze = true
	_seat_load()
	Sfx.play("mag_in", barrel.global_position, 2.0)


## It sits in the barrel, head first.
func _seat_load() -> void:
	var x: Transform3D = barrel.global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, -1.25))
	for b: int in Dummy.N:
		if _load.parts[b] != null:
			_load.parts[b].global_transform = x * Transform3D(Basis.IDENTITY, _load._rest[b] * (Vector3(0.45, 1, 0.8) if b > 2 else Vector3.ONE))


func _cannon_fire() -> void:
	var out: Vector3 = barrel.global_transform * Vector3(0, 0, -2.2)
	var dir: Vector3 = -barrel.global_basis.z
	Fx.flash(out, 18.0)
	Fx.puff(out, dir, 24, Color(1.0, 0.65, 0.28), 0.03, 14.0, 1.0, 0.4)
	for i: int in 8:
		Fx.smoke(out + dir * i * 0.12, dir * (4.0 - i * 0.3) + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)), 0.32, Color(0.55, 0.52, 0.52, 0.6), 1.6, 3.0)
	Sfx.shot("boom", out, 2.0)
	Fx.shock(out, 1.0)
	_kick = 0.45
	if player != null and player.head_pos().distance_to(barrel.global_position) < 5.0:
		for p: Paw in player.paws:
			p.buzz(1.0, 0.2)
	if _load == null or not is_instance_valid(_load):
		return
	var d: Dummy = _load
	_load = null
	d.kept = false
	for p: RigidBody3D in d.parts:
		if p != null:
			p.freeze = false
			p.global_position += dir * 1.3
			p.linear_velocity = dir * 27.0
			p.angular_velocity = Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	d.wake()
	d.peak = d.middle().y
	d.flight_from = out
	Game.tell("fired_out", {"dummy": d})


var _kick: float = 0.0


func _cannon_step(dt: float) -> void:
	_pitch = clampf(_pitch + cannon_lever.value * dt * 22.0, 4.0, 62.0)
	_kick = maxf(0.0, _kick - dt * 0.9)
	barrel.rotation.x = deg_to_rad(_pitch)
	barrel.position = Vector3(-26.0, 1.35, 13.0) + barrel.basis.z * _kick
	if _load != null and is_instance_valid(_load):
		_seat_load()


# --- crash track --------------------------------------------------------------------------------------

func _make_cart() -> void:
	cart = _kine("cart", Vector3(-15.5, 0.05, 12.4))
	for b: Array in [[Vector3(1.35, 0.2, 1.9), Vector3(0, 0.3, 0)], [Vector3(1.35, 0.5, 0.12), Vector3(0, 0.6, 0.9)], [Vector3(0.62, 0.6, 0.12), Vector3(0, 0.72, 0.68)]]:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var s: BoxShape3D = BoxShape3D.new()
		s.size = b[0]
		cs.shape = s
		cs.position = b[1]
		cart.add_child(cs)
	_button("DUMMY", Vector3(-12.9, 0, 13.6), 0.0, _cart_load, false)
	_button("GO", Vector3(-12.0, 0, 13.6), 0.0, func() -> void:
		if not _cart_on and _cart_back <= 0.0:
			_cart_on = true
			_cart_v = 1.0
			Sfx.play("lift_stop", cart.global_position, 0.0))
	_brick_mm = MultiMesh.new()
	_brick_mm.transform_format = MultiMesh.TRANSFORM_3D
	_brick_mm.mesh = Mat.model("brick")
	_brick_mm.instance_count = 20
	_brick_mm.custom_aabb = AABB(Vector3(-24, -2, -22), Vector3(16, 14, 24))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = _brick_mm
	mi.material_override = Mat.solid()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_stack()


func _process(_dt: float) -> void:
	for i: int in bricks.size():
		if not bricks[i].sleeping or _cart_back > 0.0 or _fresh > 0:
			_brick_mm.set_instance_transform(i, bricks[i].global_transform)
	_fresh = maxi(0, _fresh - 1)


var _fresh: int = 3


func _cart_load() -> void:
	if _cart_on or _cart_back > 0.0:
		return
	for h: Hold in _seat:
		h.let_go()
	_seat.clear()
	_cart_dummy = _dummy(cart.global_position + Vector3(0, 0.56, 0.32), Dummy.STAND, 0.0)


## A wall of loose bricks right in front of the block.
func _stack() -> void:
	for b: RigidBody3D in bricks:
		b.queue_free()
	bricks.clear()
	_fresh = 3
	for r: int in 5:
		for i: int in 4:
			var b: RigidBody3D = RigidBody3D.new()
			b.collision_layer = 8
			b.collision_mask = 1 | 2 | 8
			b.mass = 5.0
			var cs: CollisionShape3D = CollisionShape3D.new()
			var s: BoxShape3D = BoxShape3D.new()
			s.size = Vector3(0.62, 0.30, 0.30)
			cs.shape = s
			b.add_child(cs)
			b.position = Vector3(-15.5 + (i - 1.5) * 0.635 + (0.16 if r % 2 else -0.16), 0.26 + r * 0.302, -12.6)
			b.sleeping = true
			add_child(b)
			bricks.append(b)


func _cart_step(dt: float) -> void:
	if _cart_on:
		_cart_v = minf(_cart_v + dt * 13.0, 19.0)
		cart.position.z -= _cart_v * dt
		Sfx.loop("cart", "loop_roll", cart, clampf(_cart_v * 0.06, 0.1, 0.9), 0.6 + _cart_v * 0.05)
		if _cart_dummy != null and is_instance_valid(_cart_dummy):       # it rides along until the crash
			for p: RigidBody3D in _cart_dummy.parts:
				if p != null:
					p.linear_velocity = p.linear_velocity.lerp(Vector3(0, p.linear_velocity.y, -_cart_v), 0.6)
		if cart.position.z < -11.4:
			_cart_on = false
			_cart_back = 6.0
			Sfx.loop("cart", "", null, 0.0)
			Sfx.play("crash", cart.global_position + Vector3(0, 0.5, -1), 5.0)
			Fx.dust(cart.global_position + Vector3(0, 0.3, -1.1), 2.6)
			Fx.puff(cart.global_position + Vector3(0, 0.7, -1.2), Vector3(0, 0.6, 1), 22, Color(0.61, 0.35, 0.27), 0.05, 6.0)
			Fx.shock(cart.global_position, 1.0)
			for b: RigidBody3D in bricks:
				b.sleeping = false
				b.linear_velocity = Vector3(randf_range(-4, 4), randf_range(2, 7), randf_range(-1, 5))
				b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
			if _cart_dummy != null and is_instance_valid(_cart_dummy) and _cart_dummy.middle().distance_to(cart.global_position) < 3.5:
				var d: Dummy = _cart_dummy
				d.knock(8.0)
				for p: RigidBody3D in d.parts:
					if p != null:
						p.linear_velocity = Vector3(randf_range(-1, 1), randf_range(1.5, 3.5), -18.0)
				Game.tell("crash", {"dummy": d})
				d.give_points("CRASH", 40, d.middle())
			for d: Dummy in Dummy.all.duplicate():        # anyone in the way
				if d != _cart_dummy and d.middle().distance_to(cart.global_position + Vector3(0, 0.3, -1.4)) < 1.4:
					d.smack(d.core(), d.middle(), Vector3(0, 20, -90), "CRASH", 1.3)
			_cart_dummy = null
		for d: Dummy in Dummy.all.duplicate():
			if d != _cart_dummy and _cart_v > 5.0 and d.ko < 7.0:
				var l: Vector3 = d.middle() - (cart.global_position + Vector3(0, 0.4, -1.1))
				if absf(l.x) < 0.9 and absf(l.z) < 0.5 and l.y < 0.9:
					d.smack(d.core(), d.middle(), Vector3(randf_range(-20, 20), 45, -_cart_v * 6.0), "RUN OVER", 0.9)
					d.knock(8.0)
	elif _cart_back > 0.0:
		_cart_back -= dt
		if _cart_back < 3.5:
			cart.position.z = move_toward(cart.position.z, 12.4, dt * 9.0)
			if cart.position.z < 12.3:
				_cart_back = maxf(_cart_back, 0.2)
			elif _cart_back <= 0.0:
				_stack()


# --- range ------------------------------------------------------------------------------------------------

func _make_range() -> void:
	for i: int in 3:
		var s: AnimatableBody3D = _kine("sled", Vector3(28.5, 0.02, [-2.0, -14.0, -28.0][i]))
		s.collision_layer = 0
		sleds.append(s)
	_button("ON / OFF", Vector3(25.0, 0, 13.4), 0.0, func() -> void:
		range_on = not range_on
		if not range_on:
			for i: int in 3:
				_drop_target(i))
	range_on = false


func _drop_target(i: int) -> void:
	if _sled_hold[i] != null:
		(_sled_hold[i] as Hold).let_go()
	_sled_hold[i] = null
	if _targets[i] != null and is_instance_valid(_targets[i]):
		_targets[i].kept = false
	_targets[i] = null
	_again[i] = 3.0


func _range_step(dt: float) -> void:
	if not range_on:
		return
	_t += dt
	for i: int in 3:
		var x: float = 28.5 + sin(_t * [0.9, 0.7, 0.5][i] + i * 2.0) * 2.3
		sleds[i].position.x = x
		var d: Dummy = _targets[i]
		if d == null or not is_instance_valid(d):
			_again[i] -= dt
			if _again[i] <= 0.0 and player != null and player.head_pos().distance_to(Vector3(28.5, 0.6, 15)) < 9.0:
				d = _dummy(sleds[i].global_position + Vector3(0, 0.20, 0), Dummy.STAND, PI)
				d.kept = true
				_targets[i] = d
				var h: Hold = Hold.make(d, 0, d.parts[0].global_position, sleds[i], self)
				h.at = Vector3(0, 0.27, 0)
				h.repin()
				_sled_hold[i] = h
				_again[i] = 0.0
			continue
		if d.life <= 0.0 or (_sled_hold[i] as Hold) == null or not (_sled_hold[i] as Hold).alive():
			_drop_target(i)


# --- loose things ---------------------------------------------------------------------------------------------

func _make_loose() -> void:
	for a: Array in [["crate", Vector3(0.62, 0.62, 0.62), 9.0, [Vector3(12.0, 0.32, -3.0), Vector3(12.7, 0.32, -3.1), Vector3(12.3, 0.95, -3.0), Vector3(-11.8, 0.32, -4.0), Vector3(-11.9, 0.95, -4.0)]],
			["barrel", Vector3.ZERO, 12.0, [Vector3(-12.6, 0.41, -5.2), Vector3(-11.9, 0.41, -5.6), Vector3(12.9, 0.41, -4.6)]],
			["chair", Vector3(0.5, 0.36, 0.5), 5.0, [Vector3(-2.6, 24.20, -28.0), Vector3(9.4, 0.02, -7.0)]]]:
		for p: Vector3 in a[3]:
			var b: RigidBody3D = RigidBody3D.new()
			b.collision_layer = 8
			b.collision_mask = 1 | 2 | 8
			b.mass = a[2]
			var cs: CollisionShape3D = CollisionShape3D.new()
			if a[0] == "barrel":
				var c: CylinderShape3D = CylinderShape3D.new()
				c.radius = 0.26
				c.height = 0.80
				cs.shape = c
			else:
				var s: BoxShape3D = BoxShape3D.new()
				s.size = a[1]
				cs.shape = s
				if a[0] == "chair":
					cs.position.y = 0.18
					var back: CollisionShape3D = CollisionShape3D.new()
					var bs: BoxShape3D = BoxShape3D.new()
					bs.size = Vector3(0.5, 0.5, 0.06)
					back.shape = bs
					back.position = Vector3(0, 0.58, 0.22)
					b.add_child(back)
			b.add_child(cs)
			b.add_child(Mat.node(a[0]))
			b.position = p
			add_child(b)


func _physics_process(dt: float) -> void:
	_press_step(dt)
	_rig_step(dt)
	_ball_step(dt)
	_cannon_step(dt)
	_cart_step(dt)
	_range_step(dt)
