class_name Dock
extends Node3D
## The old dock: an air pump, three valves and three levers bring the sunken submarine back to life.

const STROKES: int = 14

var world: World
var player: Player
var sub: Submarine
var step: int = 0                     ## 0 pump, 1 valves, 2 levers, 3 done
var _pump: Handle
var _arm: Node3D
var _arm_rest: Transform3D
var _arm_v: float = 0.4
var _up: bool = true
var _strokes: float = 0.0
var _wheels: Array[Node3D] = []
var _holds: Array[Handle] = []
var _angle: Array[float] = [0.0, 0.0, 0.0]
var _press: Array[float] = [0.18, 0.55, 0.20]      # what the three gauges show
var _bars: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _good: float = 0.0
var _levers: Array[Lever] = []
var _lamps: Array[StandardMaterial3D] = []
var _signs: Array[Label3D] = []
var _rest: Transform3D
var _afloat: Transform3D
var _lift: float = 0.0
var _tick: float = 0.0


## g = the ground in the middle of the site.
func build(g: Vector3) -> void:
	global_position = g
	rotation.y = -0.5
	var deck: Transform3D = global_transform * Transform3D(Basis.IDENTITY, Vector3(-1.6, 0.0, 0))
	world.built("dock_deck", deck, 60.0)
	world.built("crane", global_transform * Transform3D(Basis(Vector3.UP, -0.35), Vector3(-3.6, -0.1, -6.0)), 70.0)
	_afloat = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(3.1, 1.35, 0.4))
	_rest = global_transform * Transform3D(Basis.from_euler(Vector3(0.20, PI - 0.25, 0.42)), Vector3(3.0, 0.55, 0.9))
	sub = Submarine.new()
	sub.world = world
	sub.player = player
	world.add_child(sub)
	# the pump
	var p: Transform3D = global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-5.6, 1.24, -2.3))
	world.built("pump", p, 40.0)
	_arm = Node3D.new()
	add_child(_arm)
	_arm.global_transform = p * Transform3D(Basis.IDENTITY, Vector3(-0.36, 1.38, 0))
	_arm_rest = _arm.global_transform
	_arm.add_child(Models.node("pump_arm"))
	_pump = Handle.new()
	_pump.a = Vector3(1.35, 0, -0.26)
	_pump.b = Vector3(1.35, 0, 0.26)
	_pump.reach = 0.26
	_arm.add_child(_pump)
	_say("1  PUMP\nair into the boat", Vector3(-5.5, 3.25, -3.0), 0.6)
	# the valves
	for i: int in 3:
		var at: Transform3D = global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2.35, 1.24, -1.5 + 1.15 * i))
		world.built("valve_pipe", at, 40.0)
		var w: Node3D = Node3D.new()
		add_child(w)
		w.global_transform = at * Transform3D(Basis.IDENTITY, Vector3(0, 1.0, -0.27))
		w.add_child(Models.node("valve_wheel"))
		_wheels.append(w)
		var h: Handle = Handle.new()
		h.reach = 0.40
		add_child(h)
		h.global_transform = w.global_transform
		h.grabbed.connect(_grab_wheel.bind(i))
		_holds.append(h)
		_gauge(at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.52, 0)), i)
	_say("2  VALVES\nall three in the green", Vector3(-2.0, 3.55, -0.35), PI * 0.5 + PI)
	# the levers
	var pn: Transform3D = global_transform * Transform3D(Basis(Vector3.UP, 0.0), Vector3(-4.2, 1.24, 3.3))
	world.built("panel", Transform3D(pn.basis * Basis(Vector3.UP, PI), pn.origin), 40.0)
	for i: int in 3:
		var l: Lever = Lever.new()
		add_child(l)
		l.global_transform = pn * Transform3D(Basis(Vector3.UP, PI), Vector3(-0.50 + 0.50 * i, 0.48, -0.72))
		l.scale = Vector3.ONE * 0.9
		l.back = 0.06      # they creep back up: be quick, or use both hands
		_levers.append(l)
		_lamps.append(_lamp(pn * Vector3(-0.50 + 0.50 * i, 1.18, -0.20)))
	_say("3  LEVERS\nall three down at once", Vector3(-4.2, 2.95, 3.4), PI)
	step = int((Game.story["deep"] as Dictionary).get("sub", 0))
	if step >= 3:
		_lift = 1.0
		var at: Array = (Game.story["deep"] as Dictionary).get("at", [])
		if at.size() == 4:
			sub.global_position = Vector3(float(at[0]), float(at[1]), float(at[2]))
			sub.rotation.y = float(at[3])
		else:
			sub.global_transform = _afloat
		sub.set_working(true)
	elif step >= 1:
		_lift = 1.0
	_place()
	_show()


func _say(s: String, p: Vector3, turn: float) -> void:
	var l: Label3D = MeshLib.text(s, 0.17)
	l.line_spacing = -10.0
	l.position = p
	l.rotation.y = turn
	l.visibility_range_end = 26.0
	add_child(l)
	_signs.append(l)


func _lamp(p: Vector3) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.30, 0.10, 0.10)
	var n: MeshInstance3D = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 0.055
	s.height = 0.11
	s.radial_segments = 10
	s.rings = 5
	s.material = m
	n.mesh = s
	n.visibility_range_end = 30.0
	add_child(n)
	n.global_position = p
	return m


## A glass tube with a coloured column in it, and a green zone.
func _gauge(xf: Transform3D, i: int) -> void:
	var back: MeshInstance3D = MeshLib.new().box(MeshLib.at(Vector3(0, 0.30, -0.03)), Vector3(0.24, 0.72, 0.05), Color(0.10, 0.13, 0.20)).box(MeshLib.at(Vector3(0, 0.44, 0.0)), Vector3(0.20, 0.13, 0.03), MeshLib.glow(Color(0.20, 0.80, 0.32), 0.5)).ink(0.008).node()
	back.visibility_range_end = 30.0
	add_child(back)
	back.global_transform = xf
	var b: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.10, 1.0, 0.03)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = m
	b.mesh = bm
	b.visibility_range_end = 30.0
	add_child(b)
	b.global_transform = xf
	_bars.append(b)
	_mats.append(m)
	b.set_meta("xf", xf)


func _grab_wheel(i: int) -> void:
	_angle[i] = _hand_angle(i)


func _hand_angle(i: int) -> float:
	var l: Vector3 = _wheels[i].get_parent_node_3d().global_transform.affine_inverse() * _holds[i].hand()
	var c: Transform3D = _holds[i].transform
	var q: Vector3 = c.affine_inverse() * l
	return atan2(q.y, q.x)


func now() -> Vector3:      # where the next thing to do is
	return [_arm.global_position, _wheels[1].global_position, _levers[1].global_position, sub.global_position + Vector3.UP][step]


## Somebody started the whole game over.
func again() -> void:
	step = 0
	_strokes = 0.0
	_lift = 0.0
	_good = 0.0
	_press = [0.18, 0.55, 0.20]
	_signs[0].text = "1  PUMP\nair into the boat"
	for l: Lever in _levers:
		l.set_value(0.0)
	sub.leave()
	sub.speed = 0.0
	sub.set_working(false)
	_place()
	_show()


func _next(n: int) -> void:
	step = n
	Game.story["deep"]["sub"] = n
	Game.done()
	Sfx.play("done", player.head_pos(), 0.0)
	_show()


func _show() -> void:
	for i: int in 3:
		_signs[i].modulate = Color(0.55, 1.0, 0.60) if step > i else (Color(1.0, 0.86, 0.46) if step == i else Color(0.55, 0.62, 0.72))
	_pump.live = step == 0
	for h: Handle in _holds:
		h.live = step == 1
	for l: Lever in _levers:
		l.handle.live = step == 2


func _place() -> void:
	if step >= 3:
		return
	var k: float = smoothstep(0.0, 1.0, _lift)
	sub.global_transform = _rest.interpolate_with(_afloat, k)
	if step > 0:
		sub.position.y += 0.05 * sin(Time.get_ticks_msec() * 0.0012)


func _process(dt: float) -> void:
	if player == null or player.head_pos().distance_to(global_position) > 45.0:
		return
	_tick -= dt
	match step:
		0: _pumping(dt)
		1: _valves(dt)
		2: _all_three(dt)
	_place()
	for i: int in 3:
		var xf: Transform3D = _bars[i].get_meta("xf")
		var v: float = 1.0 if step > 1 and false else clampf(_press[i], 0.04, 1.0)
		_bars[i].global_transform = xf * Transform3D(Basis.from_scale(Vector3(1, v * 0.66, 1)), Vector3(0, -0.03 + v * 0.33, 0.012))
		_mats[i].albedo_color = Color(0.36, 1.0, 0.48) if _is_good(i) else Color(1.0, 0.52, 0.22)


func _pumping(dt: float) -> void:
	if _pump.paw != null:
		var l: Vector3 = _arm_rest.affine_inverse() * _pump.hand()
		var to: float = clampf(atan2(l.y, maxf(l.x, 0.3)), -0.50, 0.45)
		var was: float = _arm_v
		_arm_v = lerpf(_arm_v, to, 1.0 - exp(-14.0 * dt))
		if absf(_arm_v - was) > 0.004:
			_pump.paw.buzz(0.22, 0.02)
		if _up and _arm_v < -0.16:
			_up = false
			_stroke()
		elif not _up and _arm_v > 0.18:
			_up = true
			Sfx.play("creak", _arm.global_position, -10.0, 0.1, 1.5)
	else:
		_arm_v = move_toward(_arm_v, 0.30, dt * 0.5)
	_arm.rotation.z = _arm_v
	_lift = move_toward(_lift, _strokes / STROKES, dt * 0.16)
	if _strokes >= STROKES and _lift >= 0.995:
		_next(1)


func _stroke() -> void:
	_strokes = minf(_strokes + 1.0, STROKES)
	Sfx.play("leather", _arm.global_position, 0.0, 0.1, 0.7)
	Sfx.play("bubbles", sub.global_position, -4.0)
	if _pump.paw != null:
		_pump.paw.buzz(0.8, 0.08)
	MeshLib.burst(world, sub.global_position + Vector3(randf_range(-0.8, 0.8), 0.4, randf_range(-1.5, 1.5)), Vector3.UP, 16, Color(0.82, 0.98, 1.0), 0.07, 1.8, -2.0, 1.8)
	_signs[0].text = "1  PUMP\n%d of %d" % [int(_strokes), STROKES]


func _is_good(i: int) -> bool:
	return _press[i] > 0.60 and _press[i] < 0.80


## Every wheel moves its own gauge up, and pulls the next one down a little.
func _valves(dt: float) -> void:
	for i: int in 3:
		if _holds[i].paw == null:
			continue
		var a: float = _hand_angle(i)
		var d: float = wrapf(a - _angle[i], -PI, PI)
		if absf(d) > 0.9:      # the hand jumped over the middle
			_angle[i] = a
			continue
		_angle[i] = a
		_wheels[i].rotation = _holds[i].rotation
		_turn_wheel(i, d)
		var k: float = d / TAU
		_press[i] = clampf(_press[i] + k * 0.42, 0.04, 1.0)
		if i < 2:
			_press[i + 1] = clampf(_press[i + 1] - k * 0.22, 0.04, 1.0)
		if absf(d) > 0.01 and _tick <= 0.0:
			_tick = 0.16
			Sfx.play("creak", _wheels[i].global_position, -12.0, 0.15, 1.8)
			_holds[i].paw.buzz(0.4, 0.03)
	var all: bool = _is_good(0) and _is_good(1) and _is_good(2)
	_good = _good + dt if all else 0.0
	if _good > 0.8:
		for i: int in 3:
			MeshLib.burst(world, _wheels[i].global_position, Vector3.UP, 12, Color(0.5, 1.0, 0.6), 0.03, 2.0, -0.5, 1.0)
		_next(2)


func _turn_wheel(i: int, d: float) -> void:
	var s: float = float(_wheels[i].get_meta("a", 0.0)) + d
	_wheels[i].set_meta("a", s)
	(_wheels[i].get_child(0) as Node3D).rotation.z = s


func _all_three(_dt: float) -> void:
	var down: int = 0
	for i: int in 3:
		var on: bool = _levers[i].value > 0.62
		down += int(on)
		_lamps[i].albedo_color = Color(0.40, 1.0, 0.45) if on else Color(0.95, 0.30, 0.20)
	if down == 3:
		Sfx.play("stone", sub.global_position, 3.0, 0.0, 1.3)
		Sfx.play("fanfare", sub.global_position, -2.0, 0.0)
		for i: int in 5:
			MeshLib.burst(world, sub.global_position + Vector3(randf_range(-1, 1), 0.8, randf_range(-2, 2)), Vector3.UP, 20, Color(1.0, 0.86, 0.42), 0.05, 3.4, 0.6, 1.6)
		for p: Paw in player.paws:
			p.buzz(1.0, 0.5)
		sub.global_transform = _afloat
		sub.set_working(true)
		_next(3)
		world.trench.finished("sub", "THE SUBMARINE IS YOURS", "take the wheel and push the lever forward", sub.global_position + Vector3.UP * 2.4)
