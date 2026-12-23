class_name ScrollRock
extends Ore
## A pale boulder with a treasure scroll stuck in it. Any pickaxe breaks it.

const AGAIN: float = 600.0      ## seconds until the sea has jammed a new one in

var zone: String = "reef"
var player: Player


static func make_rock(z: String, p: Player) -> ScrollRock:
	var r: ScrollRock = ScrollRock.new()
	r.zone = z
	r.player = p
	r.id = "scrollrock"
	return r


func reach() -> float:
	return 0.60


func _ready() -> void:
	add_to_group("ores")
	add_to_group("scrollrocks")
	collision_layer = 1
	collision_mask = 0
	hp = full_hp()
	out = Vector3.UP
	_vis = Models.node("scrollrock")
	_vis.visibility_range_end = 48.0
	add_child(_vis)
	var s: MeshInstance3D = Models.node("loot_scroll", Vector3(0.06, 0.62, 0.12), Vector3(0.25, 0.5, 0.85), Vector3.ONE * 1.75)
	s.visibility_range_end = 48.0
	_vis.add_child(s)
	_shape = CollisionShape3D.new()
	var b: SphereShape3D = SphereShape3D.new()
	b.radius = 0.42
	_shape.shape = b
	_shape.position.y = 0.18
	add_child(_shape)
	set_process(false)


func shatter() -> void:
	broken = true
	_back = AGAIN
	_flash = 0.0
	_vis.visible = false
	_shape.set_deferred("disabled", true)
	set_process(true)
	var mid: Vector3 = global_position + Vector3.UP * 0.30
	Sfx.play("break_rock", mid, 3.0, 0.05)
	Sfx.play("found", mid, -1.0)
	Sfx.play("bubbles", mid, -4.0)
	MeshLib.burst(get_parent(), mid, Vector3.UP, 20, Color(0.80, 0.70, 0.54), 0.075, 3.0, 5.0, 1.0)
	MeshLib.burst(get_parent(), mid, Vector3.UP, 14, Color(1.0, 0.90, 0.60), 0.024, 3.0, 1.0, 1.3)
	var l: Scroll = Scroll.make_map(0, zone)
	get_parent().add_child(l)
	l.global_position = mid + Vector3.UP * 0.12
	l.linear_velocity = Vector3.UP * 1.4
	l.angular_velocity = Vector3(0.6, 2.0, 0.4)


func _process(dt: float) -> void:
	if _flash > 0.0:
		if _white == null:
			_white = MeshLib.material().duplicate()
			_white.set_shader_parameter("flash", 0.75)
		_flash -= dt * 14.0
		_vis.material_override = _white if _flash > 0.0 else null
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 5.5)
		_vis.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.05 * _shake * _shake
	if broken:
		_back -= dt
		if _back <= 0.0 and player.head_pos().distance_to(global_position) > 20.0:
			broken = false
			hp = full_hp()
			_vis.visible = true
			_shape.disabled = false
	elif _shake <= 0.0 and _flash <= 0.0:
		_vis.position = Vector3.ZERO
		set_process(false)
