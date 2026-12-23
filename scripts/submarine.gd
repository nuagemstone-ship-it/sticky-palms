class_name Submarine
extends Node3D
## The little submarine. Take the wheel and you sit in it: push the lever forward to go, pull the wheel to rise, push it to dive, move it sideways to turn.

const SEAT: Vector3 = Vector3(0, 1.02, 0.42)
const TOP: float = 11.0
const ROUND: float = 1.35            ## how much room it needs

var world: World
var player: Player
var working: bool = false
var hull: Node3D                     ## tilts; you never do
var speed: float = 0.0
var _wheel: Node3D
var _grips: Array[Handle] = []
var _from: Vector3 = Vector3.ZERO
var _steer: Vector2 = Vector2.ZERO
var _gas: Lever
var _prop: MeshInstance3D
var _light: SpotLight3D
var _body: AnimatableBody3D
var _out: PushButton
var _hum: AudioStreamPlayer3D
var _turn: float = 0.0
var _rise: float = 0.0
var _spin: float = 0.0
var _bump: float = 0.0
var _save: float = 0.0
var _t: float = 0.0
var _dials: Array[Label3D] = []


func _ready() -> void:
	process_priority = -10      # moves before you do, so you sit still in it
	hull = Node3D.new()
	add_child(hull)
	hull.add_child(Models.node("sub"))
	_prop = Models.node("sub_prop", Vector3(0, 0.52, 2.72))
	hull.add_child(_prop)
	var glass: MeshInstance3D = Models.node("sub_glass")
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.70, 0.95, 1.0, 0.10)
	glass.material_override = m
	hull.add_child(glass)
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 0.72, -0.30)
	hull.add_child(_wheel)
	_wheel.add_child(Models.node("yoke"))
	for s: float in [-1.0, 1.0]:
		var h: Handle = Handle.new()
		h.a = Vector3(s * 0.196, 0.0, 0)
		h.b = Vector3(s * 0.196, 0.13, 0)
		h.reach = 0.20
		h.grabbed.connect(_hold.bind(h))
		_wheel.add_child(h)
		_grips.append(h)
	_gas = Lever.new()
	_gas.springy = false
	_gas.position = Vector3(0.62, 0.36, 0.02)
	_gas.scale = Vector3.ONE * 0.85
	hull.add_child(_gas)
	_gas.set_value(1.0)
	_out = PushButton.make(0.070, Color(0.95, 0.32, 0.22), "OUT")
	_out.position = Vector3(-0.56, 0.74, -0.52)
	_out.rotation = Vector3(-0.6, 0.35, 0)
	hull.add_child(_out)
	_out.pressed.connect(leave)
	_light = SpotLight3D.new()
	_light.position = Vector3(0, 0.1, -2.7)
	_light.light_color = Color(1.0, 0.95, 0.80)
	_light.light_energy = 0.0
	_light.spot_range = 34.0
	_light.spot_angle = 34.0
	_light.spot_attenuation = 0.7
	_light.light_cull_mask = 0xFFFFF & ~Models.HANDS
	hull.add_child(_light)
	for x: float in [-0.52, 0.52]:      # speed on the left, how deep you are on the right
		var l: Label3D = MeshLib.text("", 0.052, Color(0.55, 1.0, 0.85))
		l.line_spacing = -8.0
		l.transform = Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(x, 0.505, -0.580))
		l.visibility_range_end = 8.0
		hull.add_child(l)
		_dials.append(l)
	var map: TrenchMap = TrenchMap.make(world, player, 0.25, false)
	map.transform = Transform3D(Basis.looking_at(Vector3(0.80, -0.20, -0.62).normalized(), Vector3.UP), Vector3(0.80, 0.80, -0.44))
	hull.add_child(map)
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	for q: Array in Models.json("solids")["sub"]:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = Vector3(float(q[3]), float(q[4]), float(q[5]))
		cs.shape = b
		cs.position = Vector3(float(q[0]), float(q[1]), float(q[2]))
		_body.add_child(cs)
	hull.add_child(_body)
	set_working(working)


func set_working(on: bool) -> void:
	working = on
	for h: Handle in _grips:
		h.live = on
	_gas.handle.live = on
	_out.visible = on
	_light.light_energy = 3.4 if on else 0.0
	_dials[0].text = "0\nm/s" if on else ""
	_dials[1].text = "%d\nm deep" % roundi(-global_position.y) if on else ""


func riding() -> bool:
	return player != null and player.ride == self


func _hold(h: Handle) -> void:
	_from = _seen(h)
	if not riding():
		player.board(self, SEAT)
		Sfx.play("clack", global_position, 0.0, 0.0, 0.7)
		_gas.set_value(1.0)
		_from = _seen(h)
		for p: Paw in player.paws:
			p.reset()


## Where the hand is in your own space: the speed of the boat does not shift it.
func _seen(h: Handle) -> Vector3:
	return player.origin.global_transform.affine_inverse() * h.hand()


func leave() -> void:
	if not riding():
		return
	for p: Paw in player.paws:
		if p.handle != null:
			p.handle.drop()
	player.unboard(Vector3.UP * 2.6)
	player.teleport(global_transform * Vector3(0, 1.95, 0.4))
	player.velocity = Vector3.UP * 1.0
	_gas.set_value(1.0)


func _process(dt: float) -> void:
	if player == null:
		return
	_t += dt
	var far: float = player.head_pos().distance_to(global_position)
	visible = far < 60.0 and world.area_of(world._zone) == "trench"
	if not working or far > 60.0:
		return
	var here: bool = riding()
	var want: Vector2 = Vector2.ZERO
	for h: Handle in _grips:
		if h.paw != null and here:
			var d: Vector3 = global_basis.inverse() * (player.origin.global_basis * (_seen(h) - _from))
			want = Vector2(clampf(d.x / 0.20, -1.0, 1.0), clampf(d.z / 0.17, -1.0, 1.0))
			want.x = signf(want.x) * maxf(0.0, absf(want.x) - 0.12) / 0.88
			want.y = signf(want.y) * maxf(0.0, absf(want.y) - 0.14) / 0.86
			break
	_steer = _steer.lerp(want, 1.0 - exp(-9.0 * dt))
	_wheel.rotation = Vector3(_steer.y * 0.35, 0, -_steer.x * 0.85)
	var gas: float = 1.0 - _gas.value if here else 0.0
	gas = 0.0 if gas < 0.08 else gas
	speed = lerpf(speed, gas * TOP, 1.0 - exp(-(0.9 if gas * TOP > speed else 1.5) * dt))
	_turn = lerpf(_turn, -_steer.x * 1.28, 1.0 - exp(-3.2 * dt))
	_rise = lerpf(_rise, _steer.y * (0.35 + 0.65 * speed / TOP), 1.0 - exp(-2.6 * dt))
	rotation.y += _turn * dt * (0.55 + 0.45 * minf(1.0, speed / 4.0))
	var way: Vector3 = -global_basis.z * speed + Vector3.UP * _rise * 5.5
	if here or way.length() > 0.05:
		_move(way * dt)
	hull.rotation = Vector3(clampf(_rise * 0.30, -0.30, 0.30), 0, _turn * 0.16)
	hull.position.y = 0.03 * sin(_t * 1.1)
	_spin += (2.0 + speed * 3.2) * dt * (1.0 if here or speed > 0.3 else 0.0)
	_prop.rotation.z = _spin
	_noise(here, dt)
	if here:
		_dials[0].text = "%d\nm/s" % roundi(speed)
		_dials[1].text = "%d\nm deep" % roundi(-global_position.y)
		_save -= dt
		if _save <= 0.0:
			_save = 6.0
			var p: Vector3 = global_position
			Game.story["deep"]["at"] = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1), snappedf(rotation.y, 0.01)]
			Game.dirty()


## Slides along rock instead of getting stuck.
func _move(step: Vector3) -> void:
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = ROUND
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	q.exclude = [_body.get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for k: int in 3:      # too close to something already: ease away from it first
		q.transform.origin = global_position + Vector3.UP * 0.45
		var near: Dictionary = space.get_rest_info(q)
		if near.is_empty():
			break
		var deep: float = ROUND - (q.transform.origin - (near["point"] as Vector3)).length()
		global_position += (near["normal"] as Vector3) * clampf(deep + 0.01, 0.01, 0.06)
	for k: int in 3:
		if step.length() < 1e-4:
			break
		q.transform.origin = global_position + Vector3.UP * 0.45
		q.motion = step
		var r: PackedFloat32Array = space.cast_motion(q)
		global_position += step * maxf(0.0, r[0] - 0.001)
		if r[0] >= 1.0:
			break
		q.transform.origin = global_position + Vector3.UP * 0.45 + step * minf(1.0, r[1] + 0.02)
		q.motion = Vector3.ZERO
		var hit: Dictionary = space.get_rest_info(q)
		if hit.is_empty():
			break
		var n: Vector3 = hit["normal"]
		if step.normalized().dot(-n) > 0.5 and speed > 3.0 and _bump <= 0.0:
			_bump = 0.6
			Sfx.play("thud_metal", hit["point"], 0.0)
			for p: Paw in player.paws:
				p.buzz(0.9, 0.1)
		speed *= 1.0 - 0.6 * maxf(0.0, step.normalized().dot(-n)) * 0.3
		step = (step * (1.0 - r[0])).slide(n) + n * 0.004
	_bump -= get_process_delta_time()
	global_position.y = minf(global_position.y, -72.0)


func _noise(here: bool, dt: float) -> void:
	var on: bool = here or speed > 0.4
	if on and _hum == null:
		_hum = Sfx.loop_on(self, "loop_scooter", -14.0)
	if _hum != null:
		_hum.pitch_scale = 0.38 + 0.34 * speed / TOP
		_hum.volume_db = -16.0 + 6.0 * speed / TOP
		if not on:
			_hum.queue_free()
			_hum = null
	if speed > 1.5 and fmod(_t, 0.12) < dt:
		MeshLib.burst(get_parent(), global_transform * Vector3(0, 0.5, 3.0), global_basis.z, 3, Color(0.80, 0.97, 1.0), 0.05, 2.4, -1.2, 1.1)
