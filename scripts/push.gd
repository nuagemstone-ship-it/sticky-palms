class_name Push
extends Node3D
## A button. Push it with a hand.

signal pressed

static var all: Array[Push] = []

var cap: MeshInstance3D
var label: Label3D
var radius: float = 0.095
var _in: float = 0.0
var _ready_t: float = 0.0
var _armed: bool = true


static func make(text: String, model: String = "button", size: float = 1.0, height: float = 0.050) -> Push:
	var b: Push = Push.new()
	var rim: MeshInstance3D = Mat.node("button_rim")
	rim.material_override = Mat.plain()
	rim.visibility_range_end = 11.0
	b.add_child(rim)
	b.cap = Mat.node(model)
	b.cap.visibility_range_end = 13.0
	b.add_child(b.cap)
	b.scale = Vector3.ONE * size
	b.radius = 0.095 * size
	if text != "":
		b.label = Mat.text(text, height)
		b.label.position = Vector3(0, 0.012, 0.128)
		b.label.rotation.x = -PI / 2.0
		b.label.visibility_range_end = 9.0
		b.add_child(b.label)
	return b


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func press() -> void:
	_in = 1.0
	Sfx.play("button", global_position, -2.0)
	pressed.emit()


func _process(dt: float) -> void:
	_ready_t -= dt / maxf(Engine.time_scale, 0.05)
	var deep: float = 0.0
	var pl: Player = Main.player
	if pl != null and is_visible_in_tree() and not pl.flat:
		for p: Paw in pl.paws:
			var at: Vector3 = p.shown()
			if at.distance_squared_to(global_position) > 0.09:
				continue
			for q: Vector3 in [at, at - p.aim().z * 0.075]:       # the palm or the finger tips
				var l: Vector3 = to_local(q)
				if Vector2(l.x, l.z).length() < 0.11 and l.y < 0.105 and l.y > -0.10:
					var k: float = clampf((0.105 - l.y) / 0.05, 0.0, 1.0)
					deep = maxf(deep, k)
					if k > 0.55 and _armed and _ready_t <= 0.0:
						_armed = false
						_ready_t = 0.30
						p.buzz(0.7, 0.05)
						press()
	if deep < 0.1:
		_armed = true
	_in = lerpf(_in, deep, 1.0 - exp(-20.0 * dt / maxf(Engine.time_scale, 0.05)))
	cap.position.y = -0.026 * _in
