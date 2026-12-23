class_name Handle
extends Node3D
## A lever. Grab the knob and move it; value goes 0..1 (or -1..1 with a middle that springs back).

signal moved(value: float)

static var all: Array[Handle] = []

var value: float = 0.0
var spring: bool = false          ## goes back to the middle when you let go
var low: float = 0.0
var length: float = 0.42
var swing: float = 50.0           ## degrees to each side
var by: Paw = null
var arm: Node3D
var _tick: int = 0


static func near(p: Vector3, reach: float) -> Handle:
	var best: Handle = null
	for h: Handle in all:
		if h.is_visible_in_tree() and h.by == null and h.knob().distance_to(p) < reach:
			best = h
			reach = h.knob().distance_to(p)
	return best


static func make(mid: bool, model: String = "lever") -> Handle:
	var h: Handle = Handle.new()
	h.spring = mid
	h.low = -1.0 if mid else 0.0
	h.arm = Mat.node(model)
	h.add_child(h.arm)
	h._pose()
	return h


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func knob() -> Vector3:
	return arm.global_transform * Vector3(0, length, 0)


func point_for(_p: Paw) -> Vector3:
	return knob()


func take(p: Paw) -> void:
	by = p


func drop(_p: Paw) -> void:
	by = null


## Moves the lever as if a hand did (buttons in tests, too).
func set_value(v: float) -> void:
	v = clampf(v, low, 1.0)
	if is_equal_approx(v, value):
		return
	value = v
	_pose()
	moved.emit(v)
	var t: int = roundi(v * 8.0)
	if t != _tick:
		_tick = t
		Sfx.play("ratchet", global_position, -8.0)
		if by != null:
			by.buzz(0.35, 0.02)


func _pose() -> void:
	arm.rotation.x = deg_to_rad(-swing * (value if spring else value * 2.0 - 1.0))


func _process(dt: float) -> void:
	if by != null:
		var l: Vector3 = to_local(by.shown())
		var a: float = clampf(rad_to_deg(atan2(-l.z, maxf(l.y, 0.02))), -swing, swing) / swing
		set_value(a if spring else (a + 1.0) * 0.5)
	elif spring and value != 0.0:
		set_value(move_toward(value, 0.0, dt * 5.0))
