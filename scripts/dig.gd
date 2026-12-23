class_name Dig
extends Node3D
## Something buried in the sand. A small mound gives it away from close by, a detector from further.
## Scoop the sand away with your hands: five scoops and out it comes.

const SCOOPS: int = 5
const BACK: float = 420.0        ## seconds until the tide has buried something new

var zone: String = "reef"
var player: Player
var buried: bool = true
var marked: bool = false         ## the red X of the hunt you are on
var _left: int = SCOOPS
var _cool: float = 0.0
var _wait: float = 0.0
var _mound: MeshInstance3D
var _hole: MeshInstance3D
var _x: MeshInstance3D


static func make(z: String, p: Player) -> Dig:
	var d: Dig = Dig.new()
	d.zone = z
	d.player = p
	return d


func _ready() -> void:
	add_to_group("digs")
	_mound = Models.node("mound")
	_mound.visibility_range_end = 15.0
	add_child(_mound)
	_hole = Models.node("hole")
	_hole.visibility_range_end = 18.0
	_hole.visible = false
	add_child(_hole)


func mark(on: bool) -> void:
	marked = on
	if on and _x == null:
		_x = Models.node("xmark", Vector3(0, 0.12, 0))
		add_child(_x)
	elif not on and _x != null:
		_x.queue_free()
		_x = null
	if on and not buried:
		_bury()


func _bury() -> void:
	buried = true
	_left = SCOOPS
	_mound.visible = true
	_mound.scale = Vector3.ONE
	_hole.visible = false


func _process(dt: float) -> void:
	if player == null:
		return
	if not buried:
		_wait -= dt
		if _wait <= 0.0 and player.head_pos().distance_to(global_position) > 20.0:
			_bury()
		return
	if player.head_pos().distance_to(global_position) > 3.0:
		return
	_cool -= dt
	if _x != null:
		_x.position.y = 0.12 + 0.02 * sin(Time.get_ticks_msec() * 0.004)
	for p: Paw in player.paws:
		if p.gear == null and p.held == null and p.pos.distance_to(global_position) < 0.80:
			p.dig_t = 0.10
		if _cool <= 0.0 and p.speed > 0.7 and p.pos.distance_to(global_position + Vector3.UP * 0.05) < 0.58:
			scoop(p)


func scoop(p: Paw) -> void:
	_cool = 0.24
	_left -= 1
	var at: Vector3 = global_position + Vector3.UP * 0.12
	MeshLib.burst(get_parent(), at, Vector3.UP + p.hand_vel.normalized() * 0.8, 12, Color(0.93, 0.82, 0.58), 0.055, 2.2, 2.2, 0.9)
	Sfx.play("dig", at, 0.0, 0.10, 0.9 + 0.08 * (SCOOPS - _left))
	p.buzz(0.7, 0.07)
	_mound.scale = Vector3(1.0 + 0.06 * (SCOOPS - _left), maxf(0.25, 1.0 - 0.18 * (SCOOPS - _left)), 1.0 + 0.06 * (SCOOPS - _left))
	if _left <= 0:
		_open()


func _open() -> void:
	buried = false
	_wait = BACK
	_mound.visible = false
	_hole.visible = true
	var was: bool = marked
	var at: Vector3 = global_position + Vector3.UP * 0.30
	var id: String = Game.treasure_for(zone, 1 if was else 0)
	var l: Loose = Loose.make(id)
	get_parent().add_child(l)
	l.global_position = at
	l.linear_velocity = Vector3(randf_range(-0.3, 0.3), 2.4, randf_range(-0.3, 0.3))
	l.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-3, 3), randf_range(-2, 2))
	Sfx.play("found", at, 1.0, 0.0, 1.0 + 0.10 * int(Game.ITEMS[id]["rare"]))
	Sfx.play("bubbles", at, -3.0)
	MeshLib.burst(get_parent(), at, Vector3.UP, 26, Color(1.0, 0.86, 0.42), 0.035, 3.0, 1.0, 1.3)
	MeshLib.burst(get_parent(), at, Vector3.UP, 16, Color(0.80, 0.97, 1.0), 0.040, 1.8, -1.6, 1.4)
	if was:
		mark(false)
		Game.world.hunt.dug(self)
