class_name Player
extends Node3D
## The body: moved by the hands, by momentum, and by you really walking about.

const PUSH_MEMORY: float = 0.18   ## a push counts for this long, so you don't need perfect timing
const PUSH_MIN: float = 1.1       ## slower than this just moves you, without launching (your own metres a second)
## The only three reasons the game ever moves you by itself. Rule 3 in CLAUDE.md, checked by tests/rules.gd.
enum Why { CAUGHT, DIED, STUCK }

var origin: XROrigin3D
var cam: XRCamera3D
var body: CharacterBody3D
var hands: Array[Hand] = []
var velocity: Vector3 = Vector3.ZERO
var on_ground: bool = false
var frozen: bool = false    ## true = pictures: nothing moves
var scripted: bool = false  ## true = tests drive the hands

var _hist: Array[Vector3] = []   # body speed on each recent tick of a push
var _contact: bool = false
var _contact_t: float = 0.0
var _travel: Vector3 = Vector3.ZERO  # how far this push has moved you
var _carry: Vector3 = Vector3.ZERO  # speed you had when your hand came down
var _turn_ready: bool = true
var _fade: MeshInstance3D
var _fade_mat: StandardMaterial3D
var _fade_a: float = 1.0
var world: Place
var yaw: float = 0.0                ## which way your body faces
var in_water: bool = false
var _powered: bool = false          # true while sliding on speed your hands made
var _push_t: float = 9.0            # seconds since your last push
var _ground_t: float = 9.0          # seconds since your feet touched the ground
var _splash_t: float = 0.0
var _stuck_t: float = 0.0
var _cap: CapsuleShape3D
var _caps: CollisionShape3D
var _fits: float = 0.0              # the size everything is made for right now

signal moved(why: Why)              ## the game moved you


func _ready() -> void:
	origin = XROrigin3D.new()
	add_child(origin)
	cam = XRCamera3D.new()
	cam.near = 0.03
	cam.far = 330.0
	origin.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	body = CharacterBody3D.new()
	body.top_level = true
	body.collision_layer = 4
	body.collision_mask = 1
	_caps = CollisionShape3D.new()
	_cap = CapsuleShape3D.new()
	_caps.shape = _cap
	body.add_child(_caps)
	add_child(body)
	for l: bool in [true, false]:
		var c: XRController3D = XRController3D.new()
		c.tracker = &"left_hand" if l else &"right_hand"
		c.pose = &"grip"
		origin.add_child(c)
		c.position = Vector3(-0.25 if l else 0.25, 1.1, -0.3)
		c.button_pressed.connect(_on_button.bind(0 if l else 1))
		var p: Hand = Hand.new()
		add_child(p)
		p.setup(self, c, l)
		hands.append(p)
	hands[0].other = hands[1]
	hands[1].other = hands[0]
	_build_fade()
	fit()


## Makes your body, hands and steps fit the size you chose. The world around you stays as it is.
func fit() -> void:
	var b: float = Game.body()
	var taller: float = (b - _cap.height / 0.72) * 0.56 if _fits > 0.0 else 0.0
	_cap.radius = 0.2 * b
	_cap.height = 0.72 * b
	_caps.position.y = -0.2 * b
	origin.world_scale = Game.m
	_fits = Game.m
	for h: Hand in hands:
		h.fit()
	if taller > 0.0:   # grown: your feet stay where they are, your head goes up
		origin.global_position += _slide(Vector3.UP * taller, false)


func head_pos() -> Vector3:
	return cam.global_position


## Where you stand when the game starts. Never used after that.
func start_at(p: Vector3, facing: float) -> void:
	_put(p)
	turn(wrapf(facing - cam.global_rotation.y, -PI, PI))
	yaw = facing


## You got caught, you died, or you fell out of the world. Nothing else may move you.
func wake_up(p: Vector3, why: Why) -> void:
	_fade_a = 1.6
	if why != Why.STUCK:
		Game.lose_loot()
	_put(p)
	moved.emit(why)


func _put(p: Vector3) -> void:
	origin.global_position += p - cam.global_position
	body.global_position = p
	velocity = Vector3.ZERO
	_hist.clear()
	_contact = false
	for w: Hand in hands:
		w.reset()


## Runs once per picture the headset shows, so what you see never stutters against your hands.
func _process(dt: float) -> void:
	_fade_a = maxf(0.0, _fade_a - dt * 2.0)
	_fade.visible = _fade_a > 0.01
	_fade_mat.albedo_color.a = clampf(_fade_a, 0.0, 1.0)
	if frozen:
		return
	if _fits != Game.m:
		fit()
	dt = minf(dt, 0.05)
	_vr_move(dt)
	_carry_all(dt)
	_unstick(dt)


## Under the map, or stuck inside something solid: you land on the nearest street. Your stars stay.
func _unstick(dt: float) -> void:
	var p: Vector3 = body.global_position
	_stuck_t = _stuck_t + dt if world.inside_solid(p) else 0.0
	if p.y < world.bottom() or _stuck_t > 2.0:
		_stuck_t = 0.0
		wake_up(world.nearest_street(p), Why.STUCK)


## Hands, belt and back: whatever you carry follows after you have moved.
func _carry_all(dt: float) -> void:
	var f: Vector3 = -cam.global_basis.z
	if absf(f.y) > 0.8:
		f = cam.global_basis.y * (-1.0 if f.y > 0.0 else 1.0)
	yaw = lerp_angle(yaw, atan2(-f.x, -f.z), 1.0 - exp(-5.0 * dt))
	for p: Hand in hands:
		p.carry(dt)
	for n: Node in get_tree().get_nodes_in_group("gear"):
		var g: Gear = n
		if g.state != Gear.LOOSE:
			g.player = self
			g.follow(dt)
	for p: Hand in hands:
		p.grip_edge = false
		p.trigger_edge = false


## Is p behind your head or shoulders? That is where your bag hangs.
func is_behind(p: Vector3, depth: float = 0.05) -> bool:
	var l: Vector3 = Basis(Vector3.UP, -yaw) * (p - head_pos())
	var m: float = Game.m
	return l.z > depth * m and absf(l.x) < 0.42 * m and l.y > -0.46 * m and l.y < 0.28 * m


func belt(i: int) -> Gear:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		var g: Gear = n
		if g.state == Gear.BELT and g.side == i and not g.is_queued_for_deletion():
			return g
	return null


func belt_pos(i: int) -> Vector3:
	return head_pos() + Basis(Vector3.UP, yaw) * (Gear.BELT_AT[i] * Game.m)


func ground_sound(p: Vector3) -> String:
	return world.ground_sound(p) if world else "step_hard"


## Closes your eyes, from 0 to 1. They open again by themselves.
func dim(k: float) -> void:
	_fade_a = maxf(_fade_a, k * 1.2)


# --- VR ---------------------------------------------------------------

func _vr_move(dt: float) -> void:
	if not scripted:
		_read_input(dt)
	# your head moved in the real room: the body follows, or walls push you back
	var want: Vector3 = cam.global_position - body.global_position
	if want.length() > 0.6 * Game.m + 0.1:   # no head is that fast: the headset was recentred. The world shifts with you, you stay where you are.
		origin.global_position -= want
		want = Vector3.ZERO
	var moved: Vector3 = _slide(want, false)
	origin.global_position += moved - want

	var grabs: Array[Hand] = []
	var plants: Array[Hand] = []
	var lift: Vector3 = Vector3.ZERO
	for p: Hand in hands:
		p.solve(dt)
		p.handle_items(dt)
		if p.state == Hand.GRAB:
			grabs.append(p)
		elif p.state == Hand.TOUCH:
			plants.append(p)
		elif p.state == Hand.GLIDE:
			lift += p.push
	# a hand that is only resting on the ground must not hold back the one that pushes
	if plants.size() == 2 and grabs.is_empty():
		if plants[0].speed > 0.5 * Game.m and plants[1].speed < plants[0].speed * 0.4:
			plants.remove_at(1)
		elif plants[1].speed > 0.5 * Game.m and plants[0].speed < plants[1].speed * 0.4:
			plants.remove_at(0)
	var use: Array[Hand] = grabs if not grabs.is_empty() else plants

	if not use.is_empty():
		if not _contact:
			_contact = true
			_contact_t = 0.0
			_carry = velocity
			_travel = Vector3.ZERO
			_hist.clear()
		_contact_t += dt
		var total: Vector3 = Vector3.ZERO
		for p: Hand in use:
			total += p.push
		var step: Vector3 = _slide((total / use.size() * (1.0 if not grabs.is_empty() else Game.t("push"))).limit_length(0.4), false)
		origin.global_position += step
		if _contact_t > dt * 2.5:   # the first moment only cancels your landing speed
			_hist.append(step / dt)
			_travel += step
		while _hist.size() > int(ceilf(PUSH_MEMORY / dt)):
			_hist.pop_front()
		velocity = Vector3.ZERO
		# snap off: your push peaked and is slowing down, so fly
		if grabs.is_empty():
			var best: Vector3 = _best_push()
			var now: float = _recent(3).length()
			if best.length() > PUSH_MIN * Game.m and _travel.length() > 0.14 * Game.m and now < best.length() * Game.t("snap"):
				_launch(best)
				for p: Hand in hands:
					p.let_go_of_wall()
	else:
		if _contact:
			_launch(_best_push())
		if on_ground and not _powered and not in_water and lift.length() < 0.001 and velocity.length() < 0.01 and body.move_and_collide(Vector3.DOWN * 0.03, true, 0.002) != null:
			velocity = Vector3.ZERO   # sitting still: really still, even on a slope
		else:
			_fly(dt)
			origin.global_position += _slide(velocity * dt + lift, true)


## Everything that happens while no hand is holding you.
func _fly(dt: float) -> void:
	_push_t += dt
	_ground_t = 0.0 if on_ground else _ground_t + dt
	var before: float = Vector2(velocity.x, velocity.z).length()
	var level: float = world.water_level(body.global_position) if world else -INF
	var deep: float = clampf((level - (body.global_position.y - 0.42 * Game.body())) / (0.60 * Game.body()), 0.0, 1.0)
	if (deep > 0.25) != in_water:
		in_water = deep > 0.25
		if absf(velocity.y) > 1.2 * Game.m and _splash_t <= 0.0:
			_splash_t = 0.5
			var at: Vector3 = Vector3(body.global_position.x, level, body.global_position.z)
			Sfx.play("splash", at, clampf(absf(velocity.y) - 6.0, -8.0, 2.0))
			MeshLib.burst(get_parent(), at, Vector3.UP, 22, Color(0.80, 0.97, 1.0), 0.05, 1.5 + absf(velocity.y) * 0.45, 9.0, 0.8)
		if in_water and velocity.y < 0.0:
			velocity.y *= 0.5   # water catches you
	_splash_t -= dt
	# in water you weigh nothing: it never pushes you up and never pulls you down
	velocity.y -= Game.t("gravity") * Game.m * dt * (1.0 - clampf(deep / 0.55, 0.0, 1.0))
	if deep > 0.0:
		_swim(dt, level, deep)
	elif not on_ground:
		_steer(dt)
	var spring_up: float = world.bounce_at(body.global_position + Vector3.DOWN * 0.50 * Game.body()) if world else 0.0
	if spring_up > 0.0:
		_bounce(spring_up)
	# at high frame rates feet lose touch with bumpy ground for a frame now and then: that must not make you slide further
	if on_ground or (_ground_t < 0.06 and _push_t > 0.40 and velocity.y < 0.6 * Game.m):
		# right after a push you keep your speed, otherwise your feet hold: no sliding about
		var f: float = exp(-(Game.t("friction") if _push_t < 0.40 else 16.0) * dt)
		velocity.x *= f
		velocity.z *= f
		var now: float = Vector2(velocity.x, velocity.z).length()
		if now > before and now > 0.001:   # a slope never speeds you up, only your hands do
			velocity.x *= before / now
			velocity.z *= before / now
	velocity = velocity.limit_length(22.0)


## Zero-gravity swimming. Open hands paddle; a closed fist holds on to the water, so you can pull yourself exactly where you want.
func _swim(dt: float, level: float, deep: float) -> void:
	var m: float = Game.m
	velocity *= exp(-(0.75 + 0.24 * velocity.length() / m) * deep * dt)
	var look: Vector3 = -cam.global_basis.z
	var pull: Vector3 = Vector3.ZERO
	var fists: int = 0
	for p: Hand in hands:
		if p.pos.y > level or p.state == Hand.GRAB:
			continue
		if p.grip and p.held == null and (p.gear == null or p.gear.locked):
			pull -= p.hand_vel.limit_length(5.0 * m)
			fists += 1
		elif p.speed > 0.4 * m:
			var push: Vector3 = -p.hand_vel.limit_length(4.0 * m)
			var k: float = 1.0 if push.dot(look) > -0.2 else 0.15   # bringing your hand forward again costs nothing
			velocity += push * minf(p.speed / m, 2.5) * 2.1 * k * dt
		if p.speed > 1.4 * m and _splash_t <= 0.0:
			_splash_t = 0.40
			Sfx.play("paddle", p.pos, -4.0)
			MeshLib.burst(get_parent(), p.pos, Vector3.UP, 5, Color(0.80, 0.97, 1.0), 0.022, 0.8, -1.2, 0.9)
	if fists > 0 and pull.length() > 0.25 * m:
		velocity = velocity.lerp(pull / fists * 1.15, 1.0 - exp(-13.0 * dt))
	velocity = velocity.limit_length(6.5 * m if deep > 0.6 else 22.0)


## Trampolines, awnings and other things that throw you back up.
func _bounce(power: float) -> void:
	if velocity.y > 2.0:
		return
	power *= sqrt(Game.t("gravity") * Game.m / 8.5)   # always throws you equally high
	velocity.y = clampf(absf(velocity.y) * 0.9, power, power * 1.6)
	on_ground = false
	_powered = true
	_push_t = 0.0
	Sfx.play("bounce", body.global_position, 0.0)
	for p: Hand in hands:
		p.buzz(0.8, 0.12)


## In the air your path bends gently towards where you look. It never adds speed.
func _steer(dt: float) -> void:
	var look: Vector3 = -cam.global_basis.z
	look.y = 0.0
	var flat_v: Vector3 = Vector3(velocity.x, 0, velocity.z)
	var speed: float = flat_v.length()
	if look.length() < 0.3:
		return
	look = look.normalized()
	if speed > 1.5 * Game.m and flat_v.normalized().dot(look) > -0.2:
		var ang: float = flat_v.signed_angle_to(look, Vector3.UP)
		flat_v = flat_v.rotated(Vector3.UP, clampf(ang, -1.0, 1.0) * Game.t("air") * 1.6 * dt)
	velocity.x = flat_v.x
	velocity.z = flat_v.z


func _recent(n: int) -> Vector3:
	var v: Vector3 = Vector3.ZERO
	var k: int = mini(n, _hist.size())
	for i: int in k:
		v += _hist[_hist.size() - 1 - i]
	return v / maxf(1.0, float(k))


## The fastest stretch of the push you just made (about 45 ms of it).
func _best_push() -> Vector3:
	var w: int = 4
	if _hist.size() < w:
		return _recent(w)
	var best: Vector3 = Vector3.ZERO
	for i: int in _hist.size() - w + 1:
		var v: Vector3 = Vector3.ZERO
		for j: int in w:
			v += _hist[i + j]
		v /= float(w)
		if v.length_squared() > best.length_squared():
			best = v
	return best


func _launch(v: Vector3) -> void:
	_contact = false
	_hist.clear()
	var m: float = Game.m
	if v.length() < 0.5 * m or (_travel.length() < 0.10 * m and _contact_t < 0.2):   # just planting a hand stops you
		velocity = Vector3.ZERO
		return
	_powered = true
	_push_t = 0.0
	velocity = v * Game.t("jump")
	# quick pushes while running add to the speed you already had
	if _contact_t < 0.30 and v.length() > PUSH_MIN * m:
		velocity += v.normalized() * maxf(0.0, _carry.dot(v.normalized())) * Game.t("keep")
	velocity = velocity.limit_length(Game.t("max_speed") * m)
	velocity.y = minf(velocity.y, 7.2 * m)   # about 3 of your metres straight up at most


## Moves the body, sliding along walls. Returns how far it really went.
func _slide(motion: Vector3, momentum: bool) -> Vector3:
	var from: Vector3 = body.global_position
	var left_over: Vector3 = motion
	if momentum:
		on_ground = false
	for _i: int in 4:
		if left_over.length_squared() < 1e-10:
			break
		var hit: KinematicCollision3D = body.move_and_collide(left_over, false, 0.002)
		if hit == null:
			break
		var n: Vector3 = hit.get_normal()
		left_over = hit.get_remainder().slide(n)
		if momentum:
			velocity = velocity.slide(n)
			if n.y > 0.5:
				on_ground = true
				# you only slide if your hands gave you speed; sitting down on a slope holds
				if not _powered or velocity.length() < 0.45 * Game.m:
					_powered = false
					velocity = Vector3.ZERO
					break
	return body.global_position - from


func _read_input(dt: float) -> void:
	for p: Hand in hands:
		var g: float = p.squeeze("grip")
		var t: float = p.squeeze("trigger")
		var g2: bool = g > (0.40 if p.grip else 0.70)
		var t2: bool = t > (0.35 if p.trigger else 0.55)
		p.grip_edge = g2 and not p.grip
		p.trigger_edge = t2 and not p.trigger
		p.grip = g2
		p.trigger = t2
	var x: float = hands[1].stick().x
	if Game.t("turn") < 0.5:
		if absf(x) > 0.7 and _turn_ready:
			_turn_ready = false
			turn(-signf(x) * PI / 4.0)
		elif absf(x) < 0.3:
			_turn_ready = true
	elif absf(x) > 0.2:
		turn(-x * 2.2 * dt)


func turn(angle: float) -> void:
	var pivot: Vector3 = cam.global_position
	origin.global_transform = Transform3D(Basis(Vector3.UP, angle), pivot) * Transform3D(Basis.IDENTITY, -pivot) * origin.global_transform
	yaw += angle
	for p: Hand in hands:
		p.reset()


func _on_button(b: String, i: int) -> void:
	if b == "ax_button":
		hands[i].quick()
	elif b == "by_button":
		hands[i].release()


# --- extras ---------------------------------------------------------------

func _build_fade() -> void:
	_fade = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(1, 1)
	_fade.mesh = q
	_fade.position.z = -0.1
	_fade_mat = StandardMaterial3D.new()
	_fade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fade_mat.no_depth_test = true
	_fade_mat.render_priority = 100
	_fade_mat.albedo_color = Color(0.08, 0.05, 0.08, 1)
	_fade.material_override = _fade_mat
	cam.add_child(_fade)

