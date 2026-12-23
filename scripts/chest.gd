class_name Chest
extends Node3D
## A treasure chest. Grip the front of the lid and lift it.

const BACK: float = 900.0      ## seconds until there is something in it again

var zone: String = "wreck"
var key: String = ""           ## chests that belong to the story stay open for good
var player: Player
var open: bool = false
var _lid: Node3D
var _paw: Paw = null
var _a: float = 0.0
var _v: float = 0.0
var _wait: float = 0.0
var _creak: float = 0.0


static func make(z: String, p: Player, k: String = "") -> Chest:
	var c: Chest = Chest.new()
	c.zone = z
	c.player = p
	c.key = k
	return c


## The closed chest whose lid a hand at p could lift.
static func lid_near(tree: SceneTree, p: Vector3) -> Chest:
	for n: Node in tree.get_nodes_in_group("chests"):
		var c: Chest = n
		if c.open or c._paw != null:
			continue
		var l: Vector3 = c.global_transform.affine_inverse() * p
		if absf(l.x) < 0.55 and l.y > 0.10 and l.y < 0.62 and l.z > 0.02 and l.z < 0.52:
			return c
	return null


func _ready() -> void:
	add_to_group("chests")
	var low: MeshInstance3D = Models.node("chest_low")
	low.visibility_range_end = 45.0
	add_child(low)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.27, -0.24)
	add_child(_lid)
	var up: MeshInstance3D = Models.node("chest_up")
	up.visibility_range_end = 45.0
	_lid.add_child(up)
	Boards.solid(self, Vector3(0.76, 0.24, 0.46), Vector3(0, 0.12, 0))
	if key != "" and (Game.story["chests"] as Dictionary).has(key):
		open = true
		_a = 1.9


func lift(p: Paw) -> void:
	_paw = p
	p.buzz(0.5, 0.06)
	Sfx.play("clack", p.pos, -4.0)


func _process(dt: float) -> void:
	if player == null or player.head_pos().distance_to(global_position) > 24.0:
		return
	if _paw != null:
		if not _paw.grip:
			_paw = null
		else:
			var h: Vector3 = global_transform.affine_inverse() * _paw.ctrl.global_position - _lid.position
			var to: float = clampf(atan2(h.y, maxf(h.z, 0.02)), 0.0, 1.4)
			_a = lerpf(_a, to, 1.0 - exp(-14.0 * dt))
			_creak -= dt
			if absf(to - _a) > 0.05 and _creak <= 0.0:
				_creak = 0.35
				Sfx.play("creak", global_position, -8.0, 0.1)
			if _a > 0.62:
				_paw.buzz(1.0, 0.12)
				_paw = null
				_burst_open()
	elif open:
		_v += ((1.9 - _a) * 60.0 - _v * 7.0) * dt
		_a += _v * dt
		if key == "":
			_wait -= dt
			if _wait <= 0.0 and player.head_pos().distance_to(global_position) > 18.0:
				open = false
				_a = 0.0
	else:
		_a = move_toward(_a, 0.0, dt * 2.5)
	_lid.rotation.x = -_a


func _burst_open() -> void:
	open = true
	_wait = BACK
	_v = 2.0
	var at: Vector3 = global_transform * Vector3(0, 0.40, 0)
	Sfx.play("chest", at, 2.0, 0.0)
	MeshLib.burst(get_parent(), at, Vector3.UP, 34, Color(1.0, 0.86, 0.42), 0.040, 3.4, 1.4, 1.5)
	MeshLib.burst(get_parent(), at, Vector3.UP, 18, Color(0.85, 0.98, 1.0), 0.045, 2.0, -1.4, 1.6)
	var got: Array[String] = []
	for i: int in 3:
		got.append(Game.treasure_for(zone, 1 if i == 0 else 0))
	if key != "":
		Game.story["chests"][key] = true
		Game.dirty()
		if key == "captain" and int((Game.story["hearts"] as Dictionary).get("gold", 0)) == 0:
			got[0] = "heart_gold"
	for i: int in got.size():
		var l: Loose = Loose.make(got[i])
		get_parent().add_child(l)
		l.global_position = at + global_basis * Vector3(-0.2 + 0.2 * i, 0.05 * i, 0)
		l.linear_velocity = global_basis * Vector3(-0.5 + 0.5 * i, 2.6 + 0.3 * i, 0.9)
		l.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-3, 3), randf_range(-2, 2))
