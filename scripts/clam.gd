class_name Clam
extends Node3D
## A giant clam that breathes: open, closed, open. While it is open you can reach in and take its pearl. It only tickles.

const BACK: float = 260.0

var player: Player
var phase: float = 0.0
var pearl: Loose = null
var _up: Node3D
var _open: float = 0.0
var _t: float = 0.0
var _wait: float = 0.0
var _fright: float = 0.0
var _was_shut: bool = true


static func make(p: Player, ph: float) -> Clam:
	var c: Clam = Clam.new()
	c.player = p
	c.phase = ph
	return c


func _ready() -> void:
	add_to_group("clams")
	var low: MeshInstance3D = Models.node("clam_low", Vector3(0, 0.26, 0))
	low.visibility_range_end = 40.0
	add_child(low)
	_up = Node3D.new()
	_up.position = Vector3(0, 0.27, 0.03)
	add_child(_up)
	var u: MeshInstance3D = Models.node("clam_up", Vector3(0, 0, -0.03))
	u.visibility_range_end = 40.0
	_up.add_child(u)
	_new_pearl()


func _new_pearl() -> void:
	pearl = Loose.make("pearl")
	pearl.freeze = true
	add_child(pearl)
	pearl.position = Vector3(0, 0.24, 0.34)
	pearl.gone.connect(func() -> void: _lost())
	pearl.remove_from_group("loose")


func _lost() -> void:
	pearl = null
	_wait = BACK


func _process(dt: float) -> void:
	if player == null:
		return
	if pearl == null:
		_wait -= dt
		if _wait <= 0.0:
			_new_pearl()
	elif pearl.in_hand or not pearl.freeze:      # somebody has it
		pearl.reparent(get_parent())
		_lost()
	if player.head_pos().distance_to(global_position) > 14.0:
		return
	_t += dt
	_fright = maxf(0.0, _fright - dt)
	var want: float = 1.0 if sin(_t * 0.9 + phase) > -0.35 and _fright <= 0.0 else 0.0
	_open = move_toward(_open, want, dt * (0.9 if want > 0.5 else 2.2))
	_up.rotation.x = -(0.05 + 1.05 * smoothstep(0.0, 1.0, _open))
	var shut: bool = _open < 0.06
	if shut and not _was_shut:
		Sfx.play("clam", global_position, -4.0)
	if not shut and _was_shut:
		MeshLib.burst(get_parent(), global_position + Vector3.UP * 0.4, Vector3.UP, 6, Color(0.85, 0.98, 1.0), 0.045, 1.2, -1.4, 1.6)
		Sfx.play("bubbles", global_position, -9.0)
	_was_shut = shut
	if pearl != null:
		if _open > 0.55 and not pearl.is_in_group("loose"):
			pearl.add_to_group("loose")
		elif _open <= 0.55 and pearl.is_in_group("loose"):
			pearl.remove_from_group("loose")
	for p: Paw in player.paws:      # it gets a fright when you move too fast near it
		if p.speed > 2.4 and p.pos.distance_to(global_position + Vector3.UP * 0.35) < 0.75 and _open > 0.3:
			_fright = 1.6
			p.buzz(0.5, 0.06)
