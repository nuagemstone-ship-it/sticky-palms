class_name Whale
extends Node3D
## A whale, tangled up in old ropes. Pull all six loose and it is your friend: hold on to the rope on its back and it takes you round the whole trench.

const ROPES: int = 6

var world: World
var player: Player
var free: bool = false
var path: Array[Vector3] = []
var _home: Vector3
var _at: float = 0.0                 # how far along the round trip
var _speed: float = 0.0
var _clock: float = 0.0
var _t: float = 0.0
var _mat: ShaderMaterial
var _ropes: Array[Dictionary] = []
var _hold: Handle
var _call: float = 4.0
var _joy: float = 0.0
var _left: int = ROPES
var _line: MeshInstance3D
var _hint: Label3D


func build(g: Vector3) -> void:
	process_priority = -10
	_home = g + Vector3(0, 8.4, 0)
	path = world.trench.path
	var m: MeshInstance3D = Models.node("whale")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/whale.gdshader")
	m.material_override = _mat
	m.extra_cull_margin = 2.5
	add_child(m)
	global_transform = Transform3D(Basis(Vector3.UP, 0.6), _home)
	_hold = Handle.new()      # the rope that stays: a loop over its shoulders to hold on to
	_hold.a = Vector3(-0.95, 1.86, -1.15)
	_hold.b = Vector3(0.95, 1.86, -1.15)
	_hold.reach = 0.55
	_hold.live = false
	add_child(_hold)
	_hold.grabbed.connect(_mount)
	_hold.released.connect(_let_go)
	var loop: MeshLib = MeshLib.new()
	var last: Vector3 = Vector3.INF
	for i: int in 19:
		var a: float = lerpf(-2.5, 2.5, i / 18.0)
		var p: Vector3 = Vector3(sin(a) * 2.10, cos(a) * 1.90 - 0.02, -1.15)
		if last != Vector3.INF:
			loop.tube(last, p, 0.050, 0.050, 5, Color(0.72, 0.52, 0.30))
		last = p
	_line = loop.ink(0.010).node()
	add_child(_line)
	free = bool((Game.story["deep"] as Dictionary).get("whale", false))
	_hint = MeshLib.text("PULL THE ROPES LOOSE", 0.34, Color(1.0, 0.86, 0.46))
	_hint.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_hint.visibility_range_end = 20.0
	world.add_child(_hint)
	_hint.global_position = g + Vector3(0, 3.4, 0)
	_tie(true)
	if free:
		_at = 14.0
		global_position = _on_path(_at)
		_hold.live = true


## Somebody started the whole game over.
func again() -> void:
	if riding():
		_hold.drop()
	for r: Dictionary in _ropes:
		if r["hold"] != null:
			(r["hold"] as Node).queue_free()
			(r["mesh"] as Node).queue_free()
			(r["knot"] as Node).queue_free()
	_ropes.clear()
	free = false
	_hold.live = false
	_speed = 0.0
	global_transform = Transform3D(Basis(Vector3.UP, 0.6), _home)
	_tie(false)


func _tie(stones: bool) -> void:
	for i: int in ROPES:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var on: Vector3 = Vector3(side * 1.55, [-0.6, 0.6, -0.9][i / 2], [-3.4, 0.2, 3.0][i / 2])
		var a: float = i * TAU / ROPES + 0.4
		var f: Vector3 = world.ground(_home + Vector3(cos(a) * 9.5, -1.0, sin(a) * 9.5), 16.0)
		if stones:
			world.built("mooring", Transform3D(Basis(Vector3.UP, a), f), 50.0)
		if free:
			continue
		var top: Vector3 = f + Vector3.UP * 0.85
		var to: Vector3 = global_transform * on
		var r: MeshInstance3D = MeshLib.new().tube(Vector3.ZERO, Vector3(0, 0, -1), 0.060, 0.060, 6, Color(0.70, 0.50, 0.29)).ink(0.012).node()
		add_child(r)
		r.top_level = true
		var k: MeshInstance3D = Models.node("rope_coil", Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.62)
		add_child(k)
		k.top_level = true
		var h: Handle = Handle.new()
		h.reach = 0.42
		world.add_child(h)
		h.global_position = top + (to - top).normalized() * 0.55
		_ropes.append({"from": top, "on": on, "mesh": r, "knot": k, "hold": h, "pull": 0.0})
	_left = _ropes.size()


func _on_path(t: float) -> Vector3:
	return world.trench.along(t)


func riding() -> bool:
	return player != null and player.ride == self


func _mount() -> void:
	if not free or riding():
		return
	var l: Vector3 = to_local(_hold.point())
	player.board(self, l + Vector3(0, 0.62, 0.50))
	Sfx.play("whale", global_position, 6.0)
	_joy = 1.0


func _let_go() -> void:
	if riding():
		player.unboard(-global_basis.z * _speed * 0.8 + Vector3.UP * 0.8)


func _process(dt: float) -> void:
	if player == null:
		return
	var head: Vector3 = player.head_pos()
	var far: float = head.distance_to(global_position)
	var here: bool = world.area_of(world._zone) == "trench"
	visible = here and far < 75.0
	if not here:
		return
	_t += dt
	_hint.visible = not free
	_call -= dt
	if _call <= 0.0 and far < 60.0:
		_call = randf_range(9.0, 16.0)
		Sfx.play("whale", global_position, 4.0 if far > 20.0 else 0.0, 0.08, 0.86 if not free else 1.0)
	_joy = maxf(0.0, _joy - dt * 0.12)
	if free:
		_swim(dt, far)
	else:
		_struggle(dt, far)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("key_color", world._key)
	_mat.set_shader_parameter("shade_color", world._shade)
	for p: Paw in player.paws:      # it likes to be stroked
		if far < 9.0 and p.handle == null and p.speed > 0.3 and p.speed < 2.0 and _joy < 0.2:
			var l: Vector3 = to_local(p.pos)
			if Vector2(l.x / 2.2, l.y / 1.95).length() < 1.08 and absf(l.z) < 5.5:
				_joy = 1.0
				p.buzz(0.4, 0.2)
				Sfx.play("whale", global_position, 0.0, 0.05, 1.25)


func _struggle(dt: float, far: float) -> void:
	var loose: float = 1.0 - float(_left) / ROPES
	_clock += dt * (1.1 + 0.8 * loose)
	_mat.set_shader_parameter("power", 0.30 + 0.35 * loose)
	global_position = _home + Vector3(sin(_t * 0.5) * 0.15, sin(_t * 0.8) * 0.22 + loose * 0.8, 0)
	rotation = Vector3(0.05 * sin(_t * 0.7), 0.6 + 0.05 * sin(_t * 0.43), 0.10 * sin(_t * 0.6) * (1.0 - loose))
	if far > 30.0:
		return
	for r: Dictionary in _ropes:
		if r["hold"] == null:
			continue
		var h: Handle = r["hold"]
		var a: Vector3 = r["from"]
		var b: Vector3 = global_transform * (r["on"] as Vector3)
		var bend: Vector3 = Vector3.ZERO
		if h.paw != null:
			var rest: Vector3 = a + (b - a).normalized() * 0.55
			var d: float = h.hand().distance_to(rest)
			bend = (h.hand() - rest).limit_length(0.8)
			if d > 0.28:      # pull!
				r["pull"] = float(r["pull"]) + dt * clampf(d / 0.45, 0.6, 1.6)
				h.paw.buzz(clampf(float(r["pull"]), 0.3, 1.0), 0.03)
				if fmod(float(r["pull"]), 0.35) < dt * 1.5:
					Sfx.play("creak", h.global_position, -4.0, 0.1, 0.8 + float(r["pull"]) * 0.4)
			h.global_position = rest + bend
			if float(r["pull"]) > 1.35:
				_snap(r)
				continue
		else:
			r["pull"] = maxf(0.0, float(r["pull"]) - dt * 0.4)
			h.global_position = a + (b - a).normalized() * 0.55
		var way: Vector3 = b - h.global_position
		(r["mesh"] as MeshInstance3D).global_transform = Transform3D(Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, way.length())), h.global_position)
		(r["knot"] as MeshInstance3D).global_transform = Transform3D(MeshLib.up_basis((b - a).normalized()) * Basis.from_scale(Vector3.ONE * 0.62), a.lerp(h.global_position, 0.75))


func _snap(r: Dictionary) -> void:
	var h: Handle = r["hold"]
	var at: Vector3 = h.global_position
	if h.paw != null:
		h.paw.buzz(1.0, 0.2)
	h.drop()
	h.queue_free()
	r["hold"] = null
	(r["mesh"] as Node).queue_free()
	(r["knot"] as Node).queue_free()
	Sfx.play("snap", at, 3.0, 0.05)
	MeshLib.burst(world, at, Vector3.UP, 20, Color(0.78, 0.58, 0.34), 0.05, 3.4, 2.0, 1.2)
	MeshLib.burst(world, at, Vector3.UP, 12, Color(0.85, 0.98, 1.0), 0.05, 1.8, -1.6, 1.6)
	_left -= 1
	Sfx.play("whale", global_position, 5.0, 0.0, 1.0 + 0.06 * (ROPES - _left))
	if _left > 0:
		world.hunt.banner("%d MORE" % _left, "pull the ropes loose", at + Vector3.UP * 0.9, 2.0)
		return
	free = true
	Game.story["deep"]["whale"] = true
	_hold.live = true
	_joy = 1.0
	_at = _nearest(global_position)
	world.trench.finished("whale", "IT IS FREE", "hold on to the rope on its back", player.head_pos() + (global_position - player.head_pos()).normalized() * 3.5 + Vector3.UP)


func _nearest(p: Vector3) -> float:
	var best: int = 0
	for i: int in path.size():
		if path[i].distance_to(p) < path[best].distance_to(p):
			best = i
	return float(best)


func _swim(dt: float, far: float) -> void:
	var goal: float = 3.2
	if riding():
		goal = 8.5
	elif far < 16.0:
		goal = 0.55      # it waits for you
	_speed = lerpf(_speed, goal, 1.0 - exp(-0.8 * dt))
	_clock += dt * (0.9 + 0.30 * _speed)
	_mat.set_shader_parameter("power", clampf(0.45 + 0.07 * _speed, 0.0, 1.0))
	var a: Vector3 = _on_path(_at)
	var b: Vector3 = _on_path(_at + 0.25)
	_at = fposmod(_at + _speed * dt / maxf(a.distance_to(b) * 4.0, 0.5), float(path.size()))
	var to: Vector3 = _on_path(_at)
	var gap: Vector3 = (to - global_position) * (1.0 - exp(-3.0 * dt))
	global_position += gap.limit_length((_speed * 1.6 + 0.3) * dt)
	var look: Vector3 = _on_path(_at + 0.9) - global_position
	if look.length() > 0.2:
		var y: float = atan2(-look.x, -look.z)
		var turn: float = wrapf(y - rotation.y, -PI, PI)
		rotation.y += turn * (1.0 - exp(-0.9 * dt))
		rotation.x = lerpf(rotation.x, clampf(atan2(look.y, Vector2(look.x, look.z).length()), -0.4, 0.4), 1.0 - exp(-1.0 * dt))
		rotation.z = lerpf(rotation.z, clampf(turn * 0.6, -0.35, 0.35) + 0.10 * _joy * sin(_t * 3.0), 1.0 - exp(-1.5 * dt))
	if riding() and fmod(_t, 0.25) < dt:
		MeshLib.burst(world, global_transform * Vector3(randf_range(-1.5, 1.5), 1.2, 2.0), global_basis.z, 3, Color(0.82, 0.98, 1.0), 0.05, 1.6, -0.8, 1.2)
