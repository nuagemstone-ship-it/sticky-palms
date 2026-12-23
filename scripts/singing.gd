class_name Singing
extends Node3D
## Five shells that sing. They play a tune, you play it back by tapping them. After three tunes the round door high up in the wall rolls away.

const NOTES: Array[float] = [0.5, 0.594604, 0.667420, 0.793701, 0.890899]      ## how high each shell sings
const COLORS: Array[Color] = [Color(1.0, 0.48, 0.54), Color(1.0, 0.70, 0.30), Color(1.0, 0.90, 0.36), Color(0.36, 0.90, 0.66), Color(0.42, 0.66, 1.0)]

var world: World
var player: Player
var won: bool = false
var round_: int = 0
var tune: Array[int] = []
var _shells: Array[Node3D] = []
var _bob: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _cool: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _play: int = -1                  # which note of the tune sounds next, -1 = it is your turn
var _next: float = 2.0
var _you: int = 0
var _quiet: float = 0.0
var _door: Node3D
var _roll: float = 0.0
var _side: Vector3
var _door_at: Vector3
var _sign: Label3D


func build(mid: Vector3, door: Vector3, into: Vector3) -> void:
	won = bool((Game.story["deep"] as Dictionary).get("song", false))
	var z: Vector3 = Vector3(into.x, 0, into.z).normalized()
	_door_at = door
	_door = world.built("songdoor", Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), door), 60.0)
	_side = Vector3.UP.cross(z)
	_roll = 1.0 if won else 0.0
	for i: int in 5:
		var a: float = lerpf(-0.95, 0.95, i / 4.0)
		var p: Vector3 = world.ground(mid + Basis(Vector3.UP, a) * (z * 1.75) + Vector3.UP * 3.0, 8.0)
		var n: Node3D = world.built("songshell_%d" % i, Transform3D(Basis(Vector3.UP, a + atan2(-z.x, -z.z)), p + Vector3.DOWN * 0.05), 40.0)
		_shells.append(n)
	_sign = MeshLib.text("listen, then play it back", 0.24, Color(1.0, 0.86, 0.94))
	_sign.visibility_range_end = 24.0
	add_child(_sign)
	_sign.global_transform = Transform3D(Basis(-Vector3.UP.cross(z), Vector3.UP, -z), mid + z * 3.0 + Vector3.UP * 2.2)
	_new_tune()
	_place()


## Somebody started the whole game over.
func again() -> void:
	won = false
	round_ = 0
	_roll = 0.0
	_place()
	_new_tune()


func _new_tune() -> void:
	tune = []
	for i: int in 3 + round_:
		var k: int = randi() % 5
		while not tune.is_empty() and tune[-1] == k:
			k = randi() % 5
		tune.append(k)
	_play = 0
	_next = 1.6
	_you = 0


func mouth(i: int) -> Vector3:
	return _shells[i].global_position + Vector3.UP * 1.05


func ring(i: int, loud: float = 2.0) -> void:
	_bob[i] = 1.0
	Sfx.play("sing", mouth(i), loud, 0.0, NOTES[i] * 1.6)
	MeshLib.burst(world, mouth(i) + Vector3.UP * 0.3, Vector3.UP, 9, COLORS[i], 0.030, 1.8, -0.4, 1.2)


func _tap(i: int, p: Paw) -> void:
	_cool[i] = 0.35
	p.buzz(0.8, 0.08)
	ring(i)
	_quiet = 0.0
	if won or _play >= 0:
		return
	if tune[_you] == i:
		_you += 1
		if _you >= tune.size():
			round_ += 1
			Sfx.play("ok", mouth(2), 0.0)
			if round_ >= 3:
				_win()
				return
			world.hunt.banner("YES!", "%d more" % (3 - round_), mouth(2) + Vector3.UP * 1.1, 1.8)
			_new_tune()
			_next = 2.4
	else:
		Sfx.play("no", mouth(i), -4.0)
		_play = 0
		_next = 1.8
		_you = 0


func _win() -> void:
	won = true
	Game.story["deep"]["song"] = true
	Sfx.play("gate", _door_at, 5.0, 0.0, 1.3)
	for i: int in 5:
		get_tree().create_timer(0.12 * i).timeout.connect(ring.bind(i, 0.0))
	world.trench.finished("song", "THEY LIKE YOUR SONG", "the round door up in the wall is open", mouth(2) + Vector3.UP * 1.4)


func _place() -> void:
	var s: float = smoothstep(0.0, 1.0, _roll)
	_door.global_position = _door_at + _side * 6.4 * s
	_door.rotation.z = -s * 1.8


func _process(dt: float) -> void:
	if player == null:
		return
	if won and _roll < 1.0:
		_roll = minf(1.0, _roll + dt / 5.0)
		_place()
	var head: Vector3 = player.head_pos()
	var far: float = head.distance_to(_shells[2].global_position)
	if far > 26.0:
		return
	for i: int in 5:
		_cool[i] -= dt
		_bob[i] = maxf(0.0, _bob[i] - dt * 1.6)
		var v: Node3D = _shells[i].get_child(0)
		var k: float = _bob[i] * sin(_bob[i] * 26.0) * 0.10
		v.scale = Vector3(1.0 - k, 1.0 + k, 1.0 - k)
		for p: Paw in player.paws:
			if _cool[i] <= 0.0 and p.speed > 0.55 and p.handle == null and p.pos.distance_to(mouth(i)) < 0.50:
				_tap(i, p)
	if won or far > 11.0:
		return
	if _play >= 0:
		_next -= dt
		if _next <= 0.0:
			ring(tune[_play], 4.0)
			_play += 1
			_next = 0.62
			if _play >= tune.size():
				_play = -1
				_quiet = 0.0
	else:
		_quiet += dt
		if _quiet > 9.0:      # forgotten how it went? It plays again
			_play = 0
			_next = 0.4
			_you = 0
