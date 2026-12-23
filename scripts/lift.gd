class_name Lift
extends AnimatableBody3D
## The platform that goes up the building. A lever on it, call buttons at both ends.

const LOW: float = 0.16
var top: float = 24.17
var speed: float = 0.0
var want: float = 0.0            ## -1 down, 0 stay, 1 up
var _auto: float = 0.0
var player: Player


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	add_child(Mat.node("lift"))
	Mat.collide(self, "lift")
	var base: MeshInstance3D = Mat.node("lever_base")
	base.position = Vector3(-0.62, 0, -0.62)
	base.scale = Vector3(0.8, 0.62, 0.8)
	add_child(base)
	var h: Handle = Handle.make(true)
	h.position = Vector3(-0.62, 0.50, -0.62)
	h.rotation.y = PI
	h.scale = Vector3.ONE * 0.8
	add_child(h)
	h.moved.connect(func(v: float) -> void:
		want = signf(v) if absf(v) > 0.3 else 0.0
		_auto = 0.0)
	position.y = LOW


func call_to(up: bool) -> void:
	_auto = 1.0 if up else -1.0


func _physics_process(dt: float) -> void:
	var w: float = want if want != 0.0 else _auto
	speed = lerpf(speed, w * 4.6, 1.0 - exp(-4.0 * dt))
	var to: float = clampf(position.y + speed * dt, LOW, top)
	# ease into both ends
	if (w > 0.0 and top - to < 1.2) or (w < 0.0 and to - LOW < 1.2):
		speed = move_toward(speed, w * maxf(0.4, 3.4 * absf((top if w > 0.0 else LOW) - to)), 40.0 * dt)
	var by: float = to - position.y
	if absf(by) < 0.00001:
		if absf(speed) > 0.05 and (to >= top or to <= LOW):
			speed = 0.0
			_auto = 0.0
			Sfx.play("lift_stop", global_position, -4.0)
		Sfx.loop("lift", "", null, 0.0)
		return
	position.y = to
	Sfx.loop("lift", "loop_lift", self, clampf(absf(speed) * 0.16, 0.0, 0.7), 0.7 + absf(speed) * 0.07)
	if player != null:
		var l: Vector3 = player.body.global_position - global_position
		if absf(l.x) < 1.15 and absf(l.z) < 1.25 and l.y > -0.2 and l.y < 2.6:
			player.carried(Vector3(0, by, 0))
