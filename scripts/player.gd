class_name Player
extends Node3D
## You. Moving is copied from the owner's cave game (molehaul) and keeps its numbers: your hands push the world
## away, by momentum, and by you really walking about. Below that: belt, ammo pouch, x-ray, slow motion.

const PUSH_MEMORY: float = 0.18   ## a push counts for this long, so you don't need perfect timing
const PUSH_MIN: float = 1.1       ## slower than this just moves you, without launching
const HOME_HOLD: float = 1.2
const BELT_AT: Array[Vector3] = [Vector3(-0.23, -0.50, 0.02), Vector3(0.23, -0.50, 0.02)]
const BACK_AT: Vector3 = Vector3(0.16, -0.10, 0.17)

var origin: XROrigin3D
var cam: XRCamera3D
var body: CharacterBody3D
var paws: Array[Paw] = []
var velocity: Vector3 = Vector3.ZERO
var on_ground: bool = false
var spawn: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 15.0))
var flat: bool = false      ## true = no headset, keyboard and mouse
var frozen: bool = false    ## true = pictures: nothing moves
var scripted: bool = false  ## true = tests drive the hands
var stick: Vector2 = Vector2.ZERO
var yaw: float = 0.0                ## which way your body faces
var slots: Array[Item] = [null, null, null]    ## left hip, right hip, back
var slow: bool = false
var look: BodyMesh

var _hist: Array[Vector3] = []   # body speed on each recent tick of a push
var _contact: bool = false
var _contact_t: float = 0.0
var _grab_launch: bool = false
var _travel: Vector3 = Vector3.ZERO  # how far this push has moved you
var _carry: Vector3 = Vector3.ZERO  # speed you had when your hand came down
var _turn_ready: bool = true
var _home_t: float = 0.0
var _fade: MeshInstance3D
var _fade_mat: StandardMaterial3D
var _fade_a: float = 1.0
var _powered: bool = false          # true while sliding on speed your hands made
var _push_t: float = 9.0            # seconds since your last push
var _ground_t: float = 9.0          # seconds since your feet touched the ground
var _stroll: Vector3 = Vector3.ZERO
var _wind: float = 0.0
var _by: Array[bool] = [false, false]
var _pitch: float = 0.0
var _hud: Label
var wrist: Array[Label3D] = []


func _ready() -> void:
	process_priority = -10
	origin = XROrigin3D.new()
	add_child(origin)
	cam = XRCamera3D.new()
	cam.near = 0.04
	cam.far = 400.0
	origin.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	body = CharacterBody3D.new()
	body.top_level = true
	body.collision_layer = 4
	body.collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 0.72
	cs.shape = cap
	cs.position.y = -0.2
	body.add_child(cs)
	add_child(body)
	for l: bool in [true, false]:
		var c: XRController3D = XRController3D.new()
		c.tracker = &"left_hand" if l else &"right_hand"
		c.pose = &"grip"
		origin.add_child(c)
		c.position = Vector3(-0.25 if l else 0.25, 1.1, -0.3)
		c.button_pressed.connect(_on_button.bind(0 if l else 1))
		var a: XRController3D = XRController3D.new()
		a.tracker = c.tracker
		a.pose = &"aim"
		origin.add_child(a)
		var p: Paw = Paw.new()
		add_child(p)
		p.setup(self, c, a, l)
		paws.append(p)
	paws[0].other = paws[1]
	paws[1].other = paws[0]
	_build_fade()
	var av: Avatar = Avatar.new()
	av.player = self
	add_child(av)
	look = av.look
	teleport(spawn.origin)
	Fx.me.shocked.connect(_shocked)


func head_pos() -> Vector3:
	return cam.global_position


func teleport(p: Vector3) -> void:
	origin.global_position += p - cam.global_position
	body.global_position = p
	velocity = Vector3.ZERO
	_hist.clear()
	_contact = false
	for w: Paw in paws:
		w.reset()


func go_home() -> void:
	_fade_a = 1.0
	Sfx.play("whoosh", spawn.origin)
	teleport(spawn.origin)


func enter_flat() -> void:
	flat = true
	_hud = Label.new()
	_hud.position = Vector2(18, 14)
	_hud.add_theme_font_size_override("font_size", 20)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.text = "Preview without a headset: WASD, mouse, Space up, H home, X x-ray, 1-9 weapon, click to use"
	add_child(_hud)


## Runs once per picture the headset shows, so what you see never stutters against your hands.
## Slow motion slows the world, not you.
func _process(dt: float) -> void:
	dt = minf(dt / maxf(Engine.time_scale, 0.01), 0.05)
	_fade_a = maxf(0.0, _fade_a - dt * 2.0)
	_fade.visible = _fade_a > 0.01
	_fade_mat.albedo_color.a = clampf(_fade_a, 0.0, 1.0)
	if frozen:
		return
	if flat:
		_flat_move(dt)
	else:
		_vr_move(dt)
	var f: Vector3 = -cam.global_basis.z
	if absf(f.y) > 0.8:
		f = cam.global_basis.y * (-1.0 if f.y > 0.0 else 1.0)
	yaw = lerp_angle(yaw, atan2(-f.x, -f.z), 1.0 - exp(-5.0 * dt))
	for p: Paw in paws:
		p.grip_edge = false
		p.trigger_edge = false
	_wind -= dt
	if _wind <= 0.0 and velocity.length() > 7.0 and not on_ground:
		_wind = 0.8
		Sfx.play("whoosh", head_pos() + velocity.normalized() * 0.8, -14.0)
	if body.global_position.y < -26.0:
		go_home()


## An explosion throws you.
func shove(at: Vector3, reach: float) -> void:
	var d: Vector3 = head_pos() - at
	if d.length() < reach * 1.2:
		velocity += (d.normalized() + Vector3.UP * 0.6) * 9.0 * (1.0 - d.length() / (reach * 1.2))
		_powered = true
		_push_t = 0.0
		on_ground = false


## Something violent happened: hands that are near feel it.
func _shocked(at: Vector3, strong: float) -> void:
	for p: Paw in paws:
		var d: float = p.pos.distance_to(at)
		var k: float = strong * clampf(1.2 - d * 0.8, 0.0, 1.0)
		if p.hold != null and d < 1.6:
			k = maxf(k, strong)
		if k > 0.05:
			p.buzz(k, 0.05 + 0.10 * k)


## A lift or a platform under your feet takes you along.
func carried(by: Vector3) -> void:
	origin.global_position += by
	body.global_position += by
	for p: Paw in paws:
		p.pos += by
		p._last_pos += by


# --- moving, copied from molehaul ---------------------------------------------------------------

func _vr_move(dt: float) -> void:
	if not scripted:
		_read_input(dt)
	# your head moved in the real room: the body follows, or rock pushes you back
	var want: Vector3 = cam.global_position - body.global_position
	if want.length() > 2.0:
		body.global_position = cam.global_position - want.limit_length(0.01)
		want = Vector3.ZERO
	var moved: Vector3 = _slide(want, false)
	origin.global_position += moved - want

	var grabs: Array[Paw] = []
	var plants: Array[Paw] = []
	var lift: Vector3 = Vector3.ZERO
	for p: Paw in paws:
		p.solve(dt)
		p.handle_items(dt)
		if p.state == Paw.GRAB:
			grabs.append(p)
		elif p.state == Paw.TOUCH:
			plants.append(p)
		elif p.state == Paw.GLIDE:
			lift += p.push
	# a hand that is only resting on the ground must not hold back the one that pushes
	if plants.size() == 2 and grabs.is_empty():
		if plants[0].speed > 0.5 and plants[1].speed < plants[0].speed * 0.4:
			plants.remove_at(1)
		elif plants[1].speed > 0.5 and plants[0].speed < plants[1].speed * 0.4:
			plants.remove_at(0)
	var use: Array[Paw] = grabs if not grabs.is_empty() else plants

	if not use.is_empty():
		if not _contact:
			_contact = true
			_contact_t = 0.0
			_carry = velocity
			_travel = Vector3.ZERO
			_hist.clear()
		_contact_t += dt
		_grab_launch = not grabs.is_empty()
		var total: Vector3 = Vector3.ZERO
		for p: Paw in use:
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
			if best.length() > PUSH_MIN and _travel.length() > 0.14 and now < best.length() * Game.t("snap"):
				_launch(best)
				for p: Paw in paws:
					p.let_go_of_rock()
	else:
		if _contact:
			_launch(_best_push())
		if on_ground and stick.length() < 0.2 and not _powered and lift.length() < 0.001 and velocity.length() < 0.01 and body.move_and_collide(Vector3.DOWN * 0.03, true, 0.002) != null:
			velocity = Vector3.ZERO   # sitting still: really still, even on a slope
		else:
			_fly(dt)
			origin.global_position += _slide(velocity * dt + lift, true)


## Everything that happens while no hand is holding you.
func _fly(dt: float) -> void:
	_push_t += dt
	_ground_t = 0.0 if on_ground else _ground_t + dt
	var before: float = Vector2(velocity.x, velocity.z).length()
	velocity.y -= Game.t("gravity") * dt
	if not on_ground:
		_steer(dt)
	# at high frame rates feet lose touch with bumpy ground for a frame now and then: that must not make you slide further
	if on_ground or (_ground_t < 0.06 and _push_t > 0.40 and velocity.y < 0.6):
		# right after a push you keep your speed, otherwise your feet hold: no sliding about
		var f: float = exp(-(Game.t("friction") if _push_t < 0.40 else 16.0) * dt)
		velocity.x *= f
		velocity.z *= f
		var now: float = Vector2(velocity.x, velocity.z).length()
		if now > before and now > 0.001:   # a slope never speeds you up, only your hands do
			velocity.x *= before / now
			velocity.z *= before / now
	_walk(dt)
	velocity = velocity.limit_length(22.0)


## Walking slowly with the left stick, for when your arms want a rest.
func _walk(dt: float) -> void:
	if stick.length() < 0.2 or _ground_t > 0.12 or velocity.y > 1.0:
		_stroll = Vector3(velocity.x, 0, velocity.z)
		return
	var way: Vector3 = Basis(Vector3.UP, yaw) * Vector3(stick.x, 0, -stick.y).limit_length(1.0) * 1.9
	if _stroll.length() < 0.6:      # the first step has to get going
		_stroll = way.normalized() * 0.6
	_stroll = _stroll.lerp(way, 1.0 - exp(-9.0 * dt))
	velocity.x = _stroll.x
	velocity.z = _stroll.z
	_powered = true
	_push_t = 1.0      # let go and you stand still


## In the air your path bends gently towards where you look. It never adds speed.
func _steer(dt: float) -> void:
	var look: Vector3 = -cam.global_basis.z
	look.y = 0.0
	var flat_v: Vector3 = Vector3(velocity.x, 0, velocity.z)
	var speed: float = flat_v.length()
	if look.length() < 0.3:
		return
	look = look.normalized()
	if speed > 1.5 and flat_v.normalized().dot(look) > -0.2:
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
	if v.length() < 0.5 or (_travel.length() < 0.10 and _contact_t < 0.2):   # just planting a hand stops you
		velocity = Vector3.ZERO
		return
	_powered = true
	_push_t = 0.0
	var spring: float = 1.0
	velocity = v * Game.t("jump") * spring
	# quick pushes while running add to the speed you already had
	if _contact_t < 0.30 and v.length() > PUSH_MIN:
		velocity += v.normalized() * maxf(0.0, _carry.dot(v.normalized())) * Game.t("keep")
	velocity = velocity.limit_length(Game.t("max_speed") * spring)
	velocity.y = minf(velocity.y, 7.2 * spring)   # about 3 m straight up at most


## Moves the body, sliding along rock. Returns how far it really went.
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
				if not _powered or velocity.length() < 0.45:
					_powered = false
					velocity = Vector3.ZERO
					break
	return body.global_position - from


func _read_input(dt: float) -> void:
	var home: bool = false
	for p: Paw in paws:
		var g: float = p.ctrl.get_float("grip")
		var t: float = p.ctrl.get_float("trigger")
		var g2: bool = g > (0.40 if p.grip else 0.70)
		var t2: bool = t > (0.35 if p.trigger else 0.55)
		p.grip_edge = g2 and not p.grip
		p.trigger_edge = t2 and not p.trigger
		p.grip = g2
		p.trigger = t2
		home = home or p.ctrl.is_button_pressed("by_button")
	if home:
		_home_t += dt
		_fade_a = maxf(_fade_a, _home_t / HOME_HOLD)
		if _home_t > HOME_HOLD:
			_home_t = -999.0
			go_home()
	else:
		_home_t = 0.0
	stick = paws[0].ctrl.get_vector2("primary")
	var x: float = paws[1].ctrl.get_vector2("primary").x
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
	for p: Paw in paws:
		p.reset()


# --- buttons, belt, ammo ---------------------------------------------------------------------------

func _on_button(b: String, i: int) -> void:
	press(b, i)


## A / X: magazine, slide, drum. B / Y tapped: x-ray (left) and slow motion (right). B / Y held: back to the start.
func press(b: String, i: int) -> void:
	if b == "ax_button":
		if paws[i].item != null:
			paws[i].item.button(paws[i])
		else:
			Item.set_off(paws[i])
	elif b == "by_button":
		await get_tree().create_timer(0.28, true, false, true).timeout
		if not paws[i].ctrl.is_button_pressed("by_button"):
			if i == 0:
				toggle_xray()
			else:
				set_slow(not slow)


func toggle_xray() -> void:
	Game.set_xray(not Game.xray)
	Sfx.play("xray_on", head_pos(), -6.0, 0.0, 1.0 if Game.xray else 0.7)


func set_slow(on: bool) -> void:
	slow = on
	Engine.time_scale = 0.22 if on else 1.0
	Engine.physics_ticks_per_second = roundi(Game.hz / Engine.time_scale)
	Sfx.play("slow_in" if on else "slow_out", head_pos(), -6.0, 0.0)


func slot_pos(i: int) -> Vector3:
	return head_pos() + Basis(Vector3.UP, yaw) * (BELT_AT[i] if i < 2 else BACK_AT)


func slot_xf(i: int) -> Transform3D:
	var b: Basis = Basis(Vector3.UP, yaw)
	if i < 2:
		return Transform3D(b * Basis(Vector3.RIGHT, -PI / 2.0 + 0.25), slot_pos(i))
	return Transform3D(b * Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, PI / 2.0), slot_pos(i))


## Is this hand at your belly, where the ammunition is, while the other one holds a gun that needs some?
func pouch(p: Paw) -> bool:
	if p.other.item == null or not p.other.item is Gun:
		return false
	var at: Vector3 = head_pos() + Basis(Vector3.UP, yaw) * Vector3(0, -0.46, -0.10)
	var d: Vector3 = p.shown() - at
	return Vector2(d.x, d.z).length() < 0.25 and absf(d.y) < 0.16


func give_ammo(p: Paw) -> void:
	var g: Gun = p.other.item
	var m: Item = g.fresh_ammo()
	if m == null:
		return
	get_parent().add_child(m)
	m.global_transform = Transform3D(p.aim(), p.shown())
	m.take(p, "main")
	Sfx.play("mag_out", p.pos, -8.0)


# --- keyboard and mouse preview -----------------------------------------------------------------------

func _flat_move(dt: float) -> void:
	var f: Vector2 = Vector2.ZERO
	if not scripted:
		f = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var dir: Vector3 = Basis(Vector3.UP, cam.global_rotation.y) * Vector3(f.x, 0, f.y).normalized()
	velocity.x = dir.x * 4.0
	velocity.z = dir.z * 4.0
	if Input.is_physical_key_pressed(KEY_SPACE) and not scripted:
		velocity.y = 4.0
	else:
		velocity.y -= Game.t("gravity") * dt
	origin.global_position += _slide(velocity * dt, true)
	for p: Paw in paws:
		p.ctrl.global_transform = cam.global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-0.2 if p.left else 0.2, -0.2, -0.45))
		p.point.global_transform = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.2 if p.left else 0.2, -0.2, -0.45))
		p.pos = p.target()
		p.grip = p.item != null
		p.trigger = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		p.handle_items(dt)


func _unhandled_input(e: InputEvent) -> void:
	if not flat:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m: InputEventMouseMotion = e
		origin.rotate_y(-m.relative.x * 0.003)
		_pitch = clampf(_pitch - m.relative.y * 0.003, -1.45, 1.45)
		cam.rotation.x = _pitch
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			paws[1].trigger_edge = true
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		var k: int = (e as InputEventKey).physical_keycode
		if k == KEY_H:
			go_home()
		elif k == KEY_X:
			Game.set_xray(not Game.xray)
		elif k == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif k >= KEY_1 and k <= KEY_9 and Item.all.size() > k - KEY_1:
			paws[1].empty()
			Item.all[k - KEY_1].take(paws[1], "main")


# --- the dark blink when you are moved -------------------------------------------------------------------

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
