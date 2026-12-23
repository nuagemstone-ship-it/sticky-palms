class_name HeartOre
extends Ore
## A heart of the sea, grown into crystal on its own stone. Break the crystal and it is yours.

const SHELL: Dictionary = {"green": "crys_opal", "violet": "crys_violet", "red": "crys_star"}
var tone: String = "green"
var _core: MeshInstance3D
var _t: float = 0.0


static func at_stone(c: String) -> HeartOre:
	var h: HeartOre = HeartOre.new()
	h.tone = c
	h.id = "heart_" + c
	return h


func full_hp() -> float:
	return float(Game.ORES[id]["hp"])


func reach() -> float:
	return 0.62


func _ready() -> void:
	add_to_group("ores")
	collision_layer = 1
	collision_mask = 0
	hp = full_hp()
	out = Vector3.UP
	_vis = MeshInstance3D.new()
	add_child(_vis)
	for i: int in 3:
		var a: float = i * TAU / 3.0
		_vis.add_child(Models.node(SHELL[tone], Vector3(cos(a) * 0.10, -0.12, sin(a) * 0.10), Vector3(sin(a) * 0.62, a * 1.7, -cos(a) * 0.62), Vector3.ONE * 0.44))
	_core = Models.node("loot_" + id, Vector3(0, 0.34, 0), Vector3.ZERO, Vector3.ONE * 1.5)
	add_child(_core)
	_shape = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.30
	_shape.shape = s
	_shape.position.y = 0.18
	add_child(_shape)
	if int((Game.story["hearts"] as Dictionary).get(tone, 0)) > 0:
		_gone()


func _gone() -> void:
	broken = true
	_vis.visible = false
	_core.visible = false
	_shape.set_deferred("disabled", true)


func shatter() -> void:
	var mid: Vector3 = global_position + Vector3.UP * 0.3
	_gone()
	_flash = 0.0
	Game.story["hearts"][tone] = 1
	Sfx.play("break_glass", mid, 3.0, 0.03, 0.8)
	Sfx.play("chest", mid, 2.0, 0.0, 1.1)
	MeshLib.burst(get_parent(), mid, Vector3.UP, 40, Game.color_of(id), 0.055, 4.6, 5.0, 1.2)
	MeshLib.burst(get_parent(), mid, Vector3.UP, 16, Color(1.0, 0.95, 0.9), 0.030, 5.5, 5.0, 1.0)
	var l: Loose = Loose.make(id)
	get_parent().add_child(l)
	l.global_position = mid
	l.linear_velocity = Vector3.UP * 2.2
	Game.done()


func _process(dt: float) -> void:
	_t += dt
	_core.rotation.y += dt * 0.8
	_core.position.y = 0.34 + 0.03 * sin(_t * 1.6)
	_core.scale = Vector3.ONE * (1.5 + 0.10 * sin(_t * 2.4))
	if _flash > 0.0:
		_flash -= dt * 14.0
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 5.5)
		_vis.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.06 * _shake * _shake
