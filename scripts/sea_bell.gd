class_name SeaBell
extends Node3D
## The diving bell: step in, pull the lever, and it takes you down to the Midnight Trench, or back up to camp.

var player: Player
var other: SeaBell
var down: bool = true                 ## where this one goes
var lever: Lever
var _go: float = -1.0
var _lamp: Label3D


func _ready() -> void:
	lever = Lever.new()
	lever.position = Vector3(0.62, 0.52, 0.62)
	lever.rotation.y = 0.78
	add_child(lever)
	lever.pulled.connect(_pulled)
	_lamp = MeshLib.text("MIDNIGHT TRENCH" if down else "HOME COVE", 0.13, Color(1.0, 0.86, 0.46))
	_lamp.position = Vector3(0, 2.18, -1.36)
	_lamp.rotation.y = PI
	add_child(_lamp)
	var t: Label3D = MeshLib.text("step in, pull the lever", 0.062)
	t.position = Vector3(0, 2.05, -1.42)
	t.rotation.y = PI
	add_child(t)


func inside() -> bool:
	var p: Vector3 = to_local(player.head_pos())
	return Vector2(p.x, p.z).length() < 1.25 and p.y > 0.1 and p.y < 2.7


func _pulled() -> void:
	if _go < 0.0 and inside():
		_go = 0.0
		Sfx.play("stone", global_position + Vector3.UP, 2.0, 0.0, 0.8)
		Sfx.play("bubbles", global_position + Vector3.UP, 0.0)


func _process(dt: float) -> void:
	if _go < 0.0:
		return
	_go += dt
	for p: Paw in player.paws:
		p.buzz(0.25, 0.05)
	MeshLib.burst(get_parent(), global_transform * Vector3(randf_range(-1.6, 1.6), 0.1, randf_range(-1.6, 1.6)), Vector3.UP, 3, Color(0.85, 0.98, 1.0), 0.05, 2.0, -2.0, 1.4) if fmod(_go, 0.1) < dt else null
	if _go > 1.2:
		player._fade_a = maxf(player._fade_a, (_go - 1.2) / 0.8)      # dark for a moment while it moves
	if _go > 2.2:
		_go = -1.0
		var l: Vector3 = to_local(player.head_pos())
		lever.set_value(0.0)
		for p: Paw in player.paws:
			if p.handle != null:
				p.handle.drop()
		player.teleport(other.to_global(Vector3(l.x * 0.5, maxf(l.y, 1.0), l.z * 0.5)))
		player.turn(other.global_rotation.y - global_rotation.y)
		player._fade_a = 1.6
		Sfx.play("splash", other.global_position + Vector3.UP, 0.0)
