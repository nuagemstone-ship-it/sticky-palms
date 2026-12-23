class_name Lighthouse
extends Node3D
## The drowned lighthouse. Wake its lamp, then turn the three mirrors so that they hand the light on to the door of the sun.

const NEAR: float = 0.085            ## this close (in radians) and the mirror clicks into place

var world: World
var player: Player
var awake: bool = false
var won: bool = false
var _lens: Node3D
var _lever: Lever
var _mirrors: Array[Node3D] = []     ## they shine along their own -Z
var _holds: Array = []               # [left, right] for every mirror
var _yaw: Array[float] = [0.0, 0.0, 0.0]
var _fixed: Array[bool] = [false, false, false]      # clicked into place: stays that way
var _grab: Array = [null, null, null]
var _lit: int = 0                    ## how many mirrors have light
var _beams: Array[MeshInstance3D] = []
var _mat: StandardMaterial3D
var _eye: Vector3
var _leaf: Node3D
var _open: float = 0.0
var _sweep: Array[MeshInstance3D] = []
var _t: float = 0.0
var _lens_mat: ShaderMaterial
var _mid: Vector3
var _loot: Array[Loose] = []


func build(tower: Vector3, spots: Array[Vector3], door: Vector3) -> void:
	world.built("lh_tower", Transform3D(Basis(Vector3.UP, 2.4), tower), 80.0)
	_lens = Models.node("lh_lens", tower + Vector3.UP * 15.85)
	add_child(_lens)
	world._group(_lens, tower + Vector3.UP * 16.0, 80.0)
	_lens_mat = MeshLib.material().duplicate()
	_lens.material_override = _lens_mat
	_lever = Lever.new()
	add_child(_lever)
	var f: Vector3 = Vector3(spots[0].x - tower.x, 0, spots[0].z - tower.z).normalized()
	var at: Vector3 = world.ground(tower + f * 4.6 + Vector3.UP * 3.0, 6.0)
	_lever.global_transform = Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), at + Vector3.UP * 0.35)
	_lever.scale = Vector3.ONE * 1.5
	_lever.pulled.connect(_wake)
	var t: Label3D = MeshLib.text("WAKE THE LIGHT", 0.18, Color(1.0, 0.86, 0.46))
	t.visibility_range_end = 26.0
	add_child(t)
	t.global_transform = Transform3D(_lever.global_basis.orthonormalized(), at + Vector3.UP * 1.75)
	_eye = door + Vector3(1.0, 4.95, 0.0)
	var turn: float = PI * 0.5 + PI
	world.built("sundoor", Transform3D(Basis(Vector3.UP, turn), door), 60.0)
	_leaf = world.built("sundoor_leaf", Transform3D(Basis(Vector3.UP, turn), door), 60.0)
	_leaf.set_meta("y", _leaf.position.y)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_color = Color(1.0, 0.90, 0.56, 0.30)
	_mat.disable_fog = true
	_mat.vertex_color_use_as_albedo = true
	won = bool((Game.story["deep"] as Dictionary).get("beam", false))
	awake = won
	for i: int in 3:
		world.built("mirror_stand", Transform3D(Basis(Vector3.UP, i * 1.3), spots[i]), 60.0)
		var m: Node3D = Node3D.new()
		add_child(m)
		m.global_position = spots[i] + Vector3.UP * 0.80
		m.add_child(Models.node("mirror"))
		_mirrors.append(m)
		var two: Array[Handle] = []
		for s: float in [-1.0, 1.0]:
			var h: Handle = Handle.new()
			h.a = Vector3(s * 1.02, 0.75, 0.40)
			h.b = Vector3(s * 1.02, 1.35, 0.40)
			h.reach = 0.26
			h.grabbed.connect(_take.bind(i, h))
			m.add_child(h)
			two.append(h)
		_holds.append(two)
	for i: int in 3:
		_yaw[i] = _right(i) + [1.9, -1.4, 2.4][i] * (0.0 if won else 1.0)
		_mirrors[i].rotation.y = _yaw[i]
		_fixed[i] = won
	for i: int in 4:
		_beams.append(_beam(0.10))
	for i: int in 2:
		_sweep.append(_beam(1.7, true))
	_open = 1.0 if won else 0.0
	_show()
	_room(door)


## The treasure room behind the door. What lies there is yours, once.
func _room(door: Vector3) -> void:
	var mid: Vector3 = world.ground(door + Vector3(-10.5, 2.0, -1.0), 8.0)
	for i: int in 4:
		var p: Vector3 = world.ground(mid + Vector3([4.4, 4.4, 0.4, 0.4][i], 1.5, [-2.3, 2.3, -2.9, 2.9][i]), 5.0)
		world.built("column_%d" % [1, 2, 2, 1][i], Transform3D(Basis(Vector3.UP, i * 1.3), p + Vector3.DOWN * 0.25), 40.0)
	for i: int in 9:
		var a: float = lerpf(1.75, 4.55, i / 8.0)
		var p: Vector3 = world.ground(mid + Vector3(cos(a) * 3.0, 1.8, sin(a) * 2.8), 5.0)
		var c: MeshInstance3D = Models.node("ore_aurora" if i % 2 == 0 else "glowbell", p + Vector3.DOWN * 0.05, Vector3(0.12 * sin(i * 2.0), i * 1.7, 0.12 * cos(i * 3.0)), Vector3.ONE * (1.1 + 0.35 * sin(i * 2.3)))
		world.add_child(c)
		world._group(c, p, 34.0)
	world.built("goldpile", Transform3D(Basis(Vector3.UP, 0.5), mid + Vector3.DOWN * 0.05), 40.0)
	var o: OmniLight3D = OmniLight3D.new()
	o.light_color = Color(1.0, 0.82, 0.46)
	o.light_energy = 2.2
	o.omni_range = 9.0
	o.distance_fade_enabled = true
	o.distance_fade_begin = 26.0
	o.distance_fade_length = 8.0
	o.light_cull_mask = 0xFFFFF & ~Models.HANDS
	world.add_child(o)
	o.global_position = mid + Vector3.UP * 3.2
	_hoard(mid)


func _hoard(mid: Vector3) -> void:
	_mid = mid
	if (Game.story["deep"] as Dictionary).has("sunroom"):
		return
	for i: int in 6:
		var l: Loose = Loose.make(["doubloons", "crown", "goblet", "doubloons", "amulet", "trident"][i])
		l.freeze = true
		world.add_child(l)
		_loot.append(l)
		var a: float = i * TAU / 6.0
		var p: Vector3 = mid + Vector3(cos(a) * 0.75, 0.42, sin(a) * 0.62)
		l.global_transform = Transform3D(Basis(Vector3.UP, a), p + Vector3.UP * (0.0 - (l.get_child(0) as MeshInstance3D).mesh.get_aabb().position.y))
		l.gone.connect(func() -> void:
			Game.story["deep"]["sunroom"] = true
			Game.dirty())


## Somebody started the whole game over.
func again() -> void:
	awake = false
	won = false
	_open = 0.0
	_lever.set_value(0.0)
	for i: int in 3:
		_fixed[i] = false
		_yaw[i] = _right(i) + [1.9, -1.4, 2.4][i]
		_mirrors[i].rotation.y = _yaw[i]
	for l: Variant in _loot:
		if is_instance_valid(l):
			(l as Loose).queue_free()
	_loot.clear()
	_hoard(_mid)
	_show()


## A beam one metre long, along Y. fade = it gets wider and disappears towards the far end.
func _beam(r: float, fade: bool = false) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts: int = 5 if fade else 1
	for k: int in parts:
		for i: int in 10:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var a: float = TAU * (i + c.x) / 10.0
				var t: float = (k + c.y) / parts
				var w: float = lerpf(r * 0.16, r, t) if fade else r
				st.set_color(Color(1, 1, 1, (1.0 - t) * (1.0 - t) * 0.75 if fade else 1.0))
				st.add_vertex(Vector3(cos(a) * w, t - 0.5, sin(a) * w))
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _mat
	m.visible = false
	m.top_level = true
	add_child(m)
	return m


func _src(i: int) -> Vector3:      # where beam i starts: the lamp, then the mirrors
	return _lens.global_position + Vector3.UP * 0.8 if i == 0 else _mirrors[i - 1].global_position + Vector3.UP * 1.05


func _dst(i: int) -> Vector3:
	return _eye if i == 3 else _mirrors[i].global_position + Vector3.UP * 1.05


## The way mirror i has to face.
func _right(i: int) -> float:
	var d: Vector3 = _dst(i + 1) - _src(i + 1) if i < 2 else _eye - _src(3)
	return atan2(-d.x, -d.z)


func goal() -> Vector3:
	if not awake:
		return _lever.global_position
	return _mirrors[mini(_lit - 1, 2)].global_position + Vector3.UP if _lit > 0 and _lit < 4 else _eye


func _wake() -> void:
	if awake:
		return
	awake = true
	Sfx.play("discover", _lens.global_position, 6.0, 0.0)
	Sfx.play("stone", _lever.global_position, 0.0)
	_show()


func _take(i: int, h: Handle) -> void:
	var l: Vector3 = h.hand() - _mirrors[i].global_position
	_grab[i] = atan2(-l.x, -l.z) - _yaw[i]


func _show() -> void:
	_lit = 0
	if awake:
		_lit = 1
		while _lit < 4 and _fixed[_lit - 1]:
			_lit += 1
	for i: int in 4:
		_beams[i].visible = awake and i < _lit
		if not _beams[i].visible:
			continue
		var a: Vector3 = _src(i)
		var b: Vector3 = _dst(i)
		if i > 0 and i == _lit - 1:      # this one shines into nowhere yet
			var d: Vector3 = -_mirrors[i - 1].global_basis.z
			var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + d * 1.2, a + d * 60.0, 1))
			b = h["position"] if not h.is_empty() else a + d * 60.0
		_between(_beams[i], a, b)


static func _between(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var y: Vector3 = d.normalized()
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	m.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), (a + b) * 0.5)


func _process(dt: float) -> void:
	if player == null:
		return
	var far: float = player.head_pos().distance_to(_mirrors[2].global_position)
	if far > 75.0:
		for s: MeshInstance3D in _sweep:
			s.visible = false
		return
	_t += dt
	_lens.rotation.y += dt * (0.7 if awake else 0.05)
	_lens_mat.set_shader_parameter("key_color", (Vector3(1.6, 1.5, 1.2) if awake else Vector3(0.10, 0.12, 0.16)))
	_lens_mat.set_shader_parameter("shade_color", (Vector3(1.2, 1.1, 0.9) if awake else Vector3(0.05, 0.06, 0.10)))
	for i: int in 2:      # once it is awake for good, two great beams turn through the dark
		_sweep[i].visible = won
		if won:
			var d: Vector3 = Vector3(cos(_t * 0.35 + i * PI), 0.02, sin(_t * 0.35 + i * PI))
			_between(_sweep[i], _src(0) + d, _src(0) + d * 34.0)
	var turned: bool = false
	for i: int in 3:
		for h: Handle in _holds[i]:
			h.live = _lit == i + 1 and not won
			if h.paw == null:
				continue
			var l: Vector3 = h.hand() - _mirrors[i].global_position
			var to: float = atan2(-l.x, -l.z) - float(_grab[i])
			var was: float = _yaw[i]
			_yaw[i] = lerp_angle(_yaw[i], to, 1.0 - exp(-10.0 * dt))
			if absf(wrapf(_yaw[i] - _right(i), -PI, PI)) < NEAR and absf(wrapf(to - _right(i), -PI, PI)) < NEAR * 1.5:      # it clicks into place
				_yaw[i] = _right(i)
				_fixed[i] = true
				h.paw.buzz(1.0, 0.15)
				Sfx.play("clack", _mirrors[i].global_position, 2.0, 0.0, 0.6)
				Sfx.play("ok", _mirrors[i].global_position, 0.0, 0.0, 0.8 + 0.15 * i)
				h.drop()
				h.live = false
			elif absf(wrapf(_yaw[i] - was, -PI, PI)) > 0.004:
				h.paw.buzz(0.25, 0.02)
			_mirrors[i].rotation.y = _yaw[i]
			turned = true
			break
	if turned:
		_show()
		if _lit >= 4 and not won:
			_win()
	if won and _open < 1.0:
		_open = minf(1.0, _open + dt / 4.5)
	_leaf.position.y = float(_leaf.get_meta("y")) + 4.1 * smoothstep(0.0, 1.0, _open)


func _win() -> void:
	won = true
	Game.story["deep"]["beam"] = true
	Sfx.play("gate", _eye, 5.0, 0.0, 1.2)
	for i: int in 4:
		MeshLib.burst(world, _eye + Vector3(0.6, randf_range(-3, 0), randf_range(-2, 2)), Vector3.RIGHT, 22, Color(1.0, 0.86, 0.42), 0.05, 3.0, 0.5, 1.6)
	world.trench.finished("beam", "THE LIGHT IS BACK", "the door of the sun is open", _eye + Vector3(3.0, 0.6, 0))
	_show()
