class_name Settings
extends Node3D
## The board on the left: speed, jump, gravity in five steps, and how guns lie in your hand.

const ROWS: Array = [["SPEED", "speed"], ["JUMP", "jump"], ["GRAVITY", "gravity"], ["GUN ANGLE", "tilt"]]
var _dots: Dictionary = {}
var _extra: Array[Label3D] = []
var _rate: Label3D
var _wait: float = 0.0


func _ready() -> void:
	var s: StaticBody3D = StaticBody3D.new()
	s.collision_layer = 1
	s.collision_mask = 0
	s.add_child(Mat.node("board"))
	Mat.collide(s, "board")
	add_child(s)
	_text("YOUR SETTINGS", Vector3(0, 1.97, 0.055), 0.13)
	for i: int in ROWS.size():
		var y: float = 1.73 - i * 0.225
		_text(ROWS[i][0], Vector3(-0.78, y, 0.055), 0.085)
		var d: Label3D = _text("", Vector3(0.36, y, 0.055), 0.12)
		_dots[ROWS[i][1]] = d
		for k: int in 2:
			var b: Push = Push.make("", "button" if k == 1 else "button_grey", 1.05)
			b.position = Vector3(-0.12 if k == 0 else 0.86, y, 0.050)
			b.rotation.x = PI / 2.0
			add_child(b)
			_text("-" if k == 0 else "+", Vector3(-0.27 if k == 0 else 1.01, y, 0.055), 0.12)
			b.pressed.connect(Game.nudge.bind(ROWS[i][1], -1 if k == 0 else 1))
	var x: Array = [-0.86, 0.0, 0.86]
	var acts: Array[Callable] = [
		func() -> void: Game.set_tune("turn", 0.0 if Game.t("turn") > 0.5 else 1.0),
		func() -> void: Game.set_tune("hand_reload", 0.0 if Game.t("hand_reload") > 0.5 else 1.0),
		func() -> void:
			Game.free_all = not Game.free_all
			Game.touch()]
	for i: int in 3:
		var b: Push = Push.make("", "button_grey", 1.05)
		b.position = Vector3(x[i] - 0.27, 0.74, 0.050)
		b.rotation.x = PI / 2.0
		add_child(b)
		b.pressed.connect(acts[i])
		var l: Label3D = _text("", Vector3(x[i] + 0.10, 0.74, 0.055), 0.066)
		_extra.append(l)
	_rate = _text("", Vector3(0.93, 1.99, 0.055), 0.060)
	Game.changed.connect(_show)
	_show()


## The real picture rate, so problems on the headset can be seen without any tools.
func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 1.0
	_rate.text = "FPS %d\nLOWEST %d%s" % [roundi(Pace.now), roundi(Pace.low), ["", "  (-)", "  (--)"][Pace.cut]] if Pace.now > 0.0 else "FPS"


func _text(s: String, at: Vector3, h: float) -> Label3D:
	var l: Label3D = Mat.text(s, h)
	l.position = at
	l.visibility_range_end = 15.0
	add_child(l)
	return l


func _show() -> void:
	for k: String in _dots:
		var t: String = ""
		for i: int in 5:
			t += "■ " if i == int(Game.step[k]) else "· "
		(_dots[k] as Label3D).text = t
	_extra[0].text = "TURNING\n" + ("SMOOTH" if Game.t("turn") > 0.5 else "IN STEPS")
	_extra[1].text = "RELOAD\n" + ("BY HAND" if Game.t("hand_reload") > 0.5 else "QUICK (A / X)")
	_extra[2].text = "WEAPONS\n" + ("ALL FREE" if Game.free_all else "EARN THEM")
