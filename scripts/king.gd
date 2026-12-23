class_name King
extends Node3D
## The King of the Abyss: a fish as big as a boat. Spear it and it drags you through the dark. Hold on with both hands until it is tired.

const TIRED: float = 15.0

var world: World
var player: Player
var beaten: bool = false
var gun: Gear = null                 ## the speargun that holds it right now
var tired: float = 0.0
var _mid: Vector3
var _node: MeshInstance3D
var _mat: ShaderMaterial
var _clock: float = 0.0
var _a: float = 0.0
var _vel: Vector3 = Vector3.FORWARD
var _fear: float = 0.0
var _say: float = 0.0
var _bow: float = -1.0


func build(g: Vector3) -> void:
	_mid = g + Vector3(0, 13.0, 0)
	beaten = bool((Game.story["deep"] as Dictionary).get("king", false))
	_node = MeshInstance3D.new()
	var mm: MultiMeshInstance3D = MultiMeshInstance3D.new()      # the same shader as every other fish
	var m: MultiMesh = MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = Models.get_mesh("loot_f_king")
	m.instance_count = 1
	m.set_instance_transform(0, Transform3D.IDENTITY)
	m.set_instance_color(0, Color.WHITE)
	m.set_instance_custom_data(0, Color(0, 0, 0, 0.07))
	mm.multimesh = m
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/fish.gdshader")
	_mat.set_shader_parameter("len", 3.3)
	_mat.set_shader_parameter("amp", 0.0)
	_mat.set_shader_parameter("beat", 4.6)
	mm.material_override = _mat
	mm.custom_aabb = AABB(Vector3.ONE * -2.5, Vector3.ONE * 5.0)
	mm.scale = Vector3.ONE * 1.35
	add_child(mm)
	global_position = _mid + Vector3(14, 0, 0)


## Somebody started the whole game over.
func again() -> void:
	_free()
	beaten = false
	_bow = -1.0


## Did the spear hit it on its way from a to b?
func hit(a: Vector3, b: Vector3) -> bool:
	if beaten or gun != null or not visible:
		return false
	var c: Vector3 = Geometry3D.get_closest_point_to_segment(global_position, a, b)
	var l: Vector3 = global_transform.affine_inverse() * c
	return Vector3(l.x / 0.95, l.y / 1.20, l.z / 2.1).length() < 1.0


func hook(g: Gear) -> void:
	gun = g
	tired = 0.0
	_fear = 1.0
	Sfx.play("whale", global_position, 6.0, 0.0, 0.55)
	Sfx.play("spear_hit", global_position, 4.0, 0.0, 0.6)
	world.hunt.banner("HOLD ON!", "both hands on the speargun", Vector3.INF, 3.0)


func _both_hands() -> bool:
	if gun == null or gun.paw == null:
		return false
	var o: Paw = gun.paw.other
	return o.grip and o.gear == null and o.pos.distance_to(gun.paw.pos) < 0.60


func _process(dt: float) -> void:
	if player == null:
		return
	var head: Vector3 = player.head_pos()
	var far: float = head.distance_to(global_position)
	visible = world.area_of(world._zone) == "trench" and far < 70.0
	if not visible and gun == null:
		return
	_clock += dt * (1.0 + 1.6 * _fear)
	_fear = maxf(0.0, _fear - dt * (0.0 if gun != null else 0.3))
	if gun != null and (not is_instance_valid(gun) or gun.state != Gear.HAND or gun.hook_state != 4):
		_free()
	var goal: Vector3
	var fast: float
	if _bow >= 0.0:      # it gives up, comes over and bows to you
		_bow += dt
		goal = head + (global_position - head).normalized() * 3.6
		fast = 3.0
		if _bow > 2.2 and _bow - dt <= 2.2:
			_gift()
		if _bow > 6.0:
			_bow = -1.0
	else:
		_a += dt * (0.22 if gun == null else 0.62)
		goal = _mid + Vector3(cos(_a) * 19.0, sin(_a * 1.7) * 4.0, sin(_a) * 14.0)
		fast = 3.2 if gun == null else 9.0
	var to: Vector3 = goal - global_position
	_vel = _vel.lerp(to.limit_length(1.0) * fast, 1.0 - exp(-1.6 * dt))
	global_position += _vel * dt
	var look: Vector3 = head - global_position if _bow >= 0.0 else _vel
	if look.length() > 0.2:
		global_basis = global_basis.orthonormalized().slerp(Basis.looking_at(look.normalized(), Vector3.UP), 1.0 - exp(-2.4 * dt)).orthonormalized()
		if _bow > 0.6 and _bow < 3.0:
			global_basis = global_basis.rotated(global_basis.x.normalized(), -0.5 * dt * sin(_bow * 2.6))
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("key_color", world._key)
	_mat.set_shader_parameter("shade_color", world._shade)
	if gun != null:
		_drag(dt)


## You fly behind it on the line.
func _drag(dt: float) -> void:
	var both: bool = _both_hands()
	tired += dt * (1.0 if both else 0.45)
	var p: Paw = gun.paw
	var d: Vector3 = global_position - p.pos
	if d.length() > 4.0:
		player.velocity = player.velocity.lerp(d.normalized() * clampf(d.length() * 1.5, 3.0, 11.0), 1.0 - exp(-3.2 * dt))
	p.buzz(0.7 + 0.3 * sin(_clock * 20.0), 0.04)
	if both:
		p.other.buzz(0.6, 0.04)
	_say -= dt
	if _say <= 0.0:
		_say = 2.2
		p.say("%d%%" % int(100.0 * tired / TIRED) if both else "Both hands!", 1.6)
		Sfx.play("creak", p.pos, -8.0, 0.1, 1.4)
	if tired >= TIRED:
		beaten = true
		Game.story["deep"]["king"] = true
		_free()
		_bow = 0.0
		Sfx.play("whale", global_position, 4.0, 0.0, 0.7)
		world.trench.finished("king", "THE KING GIVES UP", "it has never met anyone like you", Vector3.INF)


func _free() -> void:
	if gun != null and is_instance_valid(gun) and gun.hook_state == 4:
		gun.hook_state = 3
	gun = null
	_fear = 0.6


func _gift() -> void:
	var l: Loose = Loose.make("kingscale")
	world.add_child(l)
	l.global_position = global_transform * Vector3(0, -0.2, -2.6)
	l.linear_velocity = (player.head_pos() - l.global_position).limit_length(1.0) * 1.2
	Sfx.play("found", l.global_position, 2.0, 0.0, 0.8)
	MeshLib.burst(world, l.global_position, Vector3.UP, 26, Color(1.0, 0.80, 0.40), 0.04, 3.0, 0.4, 1.6)
