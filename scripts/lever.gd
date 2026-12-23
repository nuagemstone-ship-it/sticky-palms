class_name Lever
extends Node3D
## A big lever on a box. value goes from 0 (away from you) to 1 (pulled towards you).

signal moved(value: float)
signal pulled                         ## all the way to 1

var value: float = 0.0
var springy: bool = true             ## goes back by itself when you let go
var back: float = 1.4                ## ... this fast
var handle: Handle
var _arm: Node3D
var _fired: bool = false


func _ready() -> void:
	add_child(Models.node("lever_base"))
	_arm = Node3D.new()
	_arm.position = Vector3(0, 0.26, 0)
	add_child(_arm)
	_arm.add_child(Models.node("lever"))
	handle = Handle.new()
	handle.a = Vector3(0, 0.30, 0)
	handle.b = Vector3(0, 0.48, 0)
	handle.reach = 0.19
	_arm.add_child(handle)
	_show()


func set_value(v: float) -> void:
	value = v
	_show()


func _show() -> void:
	_arm.rotation.x = lerpf(-0.85, 0.85, value)


func _process(dt: float) -> void:
	if handle.paw != null:
		var p: Vector3 = to_local(handle.hand()) - _arm.position
		var to: float = clampf(inverse_lerp(-0.85, 0.85, atan2(p.z, maxf(p.y, 0.02))), 0.0, 1.0)
		if absf(to - value) > 0.002:
			var was: int = int(value * 6.0)
			value = lerpf(value, to, 1.0 - exp(-16.0 * dt))
			if int(value * 6.0) != was:
				handle.paw.buzz(0.35, 0.02)
				Sfx.play("click", global_position, -10.0)
			moved.emit(value)
		if value > 0.93 and not _fired:
			_fired = true
			handle.paw.buzz(1.0, 0.12)
			Sfx.play("clack", global_position, 0.0, 0.0, 0.7)
			pulled.emit()
	elif springy:
		value = move_toward(value, 0.0, dt * back)
	if value < 0.5:
		_fired = false
	_show()
