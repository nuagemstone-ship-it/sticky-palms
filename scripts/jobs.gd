class_name Jobs
extends Node3D
## The board on the right: three jobs at a time. Each one done brings points and a new one.

const LIST: Array = [
	["3 HEADSHOTS", "shot", {"part": 2}, 3, 60],
	["PUSH ONE OFF THE HIGH BUILDING", "drop", {"height": 15.0}, 1, 100],
	["RIP OFF 2 ARMS", "tear", {"arm": true, "how": "RIPPED OFF"}, 2, 80],
	["BREAK 5 BONES", "break", {}, 5, 80],
	["CUT ONE IN HALF AT THE WAIST", "slice", {"body": true}, 1, 120],
	["OPEN A BODY SO YOU SEE THE BONES", "open", {}, 1, 80],
	["THROW A BLADE INTO ONE", "stab", {"thrown": true}, 1, 120],
	["FINISH 4 DUMMIES", "down", {}, 4, 120],
	["RIP OFF A HEAD", "tear", {"part": 2, "how": "RIPPED OFF"}, 1, 100],
	["ONE BULLET THROUGH TWO DUMMIES", "through", {}, 1, 150],
	["MAKE 3 CUTS", "slice", {}, 3, 100],
	["THROW ONE 15 METRES", "throw", {"far": 15.0}, 1, 120],
	["BLOW UP 3 AT ONCE OR IN A ROW", "blast", {}, 3, 150],
	["NAIL ONE TO SOMETHING", "nailed", {}, 1, 120],
	["PUNCH 10 TIMES", "smack", {"tool": "PUNCH"}, 10, 80],
	["CRUSH ONE IN THE PRESS", "crushed", {}, 1, 120],
	["SHOOT ONE OUT OF THE CANNON", "fired_out", {}, 1, 120],
	["CRASH THE CART WITH ONE ON IT", "crash", {}, 1, 120],
	["HIT ONE WITH THE WRECKING BALL", "wrecked", {}, 1, 120],
	["GET A HEART OUT", "organ", {"organ": 1}, 1, 150],
	["PULL ONE APART IN THE RIP RIG", "rigged", {}, 1, 120],
]

var now: Array[int] = []
var count: Array[int] = []
var _rows: Array[Label3D] = []
var _head: Label3D
var _best: Label3D


func _ready() -> void:
	var s: StaticBody3D = StaticBody3D.new()
	s.collision_layer = 1
	s.collision_mask = 0
	s.add_child(Mat.node("board"))
	Mat.collide(s, "board")
	add_child(s)
	_head = _text("", Vector3(0, 1.96, 0.055), 0.13)
	for i: int in 3:
		_rows.append(_text("", Vector3(0, 1.66 - i * 0.26, 0.055), 0.082))
	_best = _text("", Vector3(0, 0.80, 0.055), 0.066)
	_best.modulate = Color(0.75, 0.72, 0.66)
	Game.event.connect(_seen)
	Game.changed.connect(_show)
	while now.size() < 3:
		_add()
	_show()


func _text(s: String, at: Vector3, h: float) -> Label3D:
	var l: Label3D = Mat.text(s, h)
	l.position = at
	l.visibility_range_end = 20.0
	add_child(l)
	return l


func _add() -> void:
	# the ones done least often come first
	var best: int = -1
	var least: int = 9999
	for i: int in LIST.size():
		if not now.has(i) and int(Game.jobs_done.get(str(i), 0)) < least:
			least = int(Game.jobs_done.get(str(i), 0))
			best = i
	now.append(best)
	count.append(0)


static func fits(j: Array, kind: String, info: Dictionary) -> bool:
	if j[1] != kind:
		return false
	var w: Dictionary = j[2]
	if w.has("part") and int(info.get("part", -1)) != int(w["part"]):
		return false
	if w.has("organ") and int(info.get("organ", -1)) != int(w["organ"]):
		return false
	if w.has("arm") and int(info.get("part", 0)) < 3:
		return false
	if w.has("height") and float(info.get("height", 0.0)) < float(w["height"]):
		return false
	if w.has("far") and float(info.get("far", 0.0)) < float(w["far"]):
		return false
	if w.has("how") and str(info.get("how", "")) != str(w["how"]):
		return false
	if w.has("thrown") and not bool(info.get("thrown", false)):
		return false
	if w.has("tool") and str(info.get("tool", "")) != str(w["tool"]):
		return false
	if w.has("body"):
		var p: Array = info.get("parts", [])
		if not (p.has(0) or p.has(1)):
			return false
	return true


func _seen(kind: String, info: Dictionary) -> void:
	for i: int in range(now.size() - 1, -1, -1):
		var j: Array = LIST[now[i]]
		if not fits(j, kind, info):
			continue
		count[i] += 1
		if count[i] >= int(j[3]):
			Game.jobs_done[str(now[i])] = int(Game.jobs_done.get(str(now[i]), 0)) + 1
			Game.score("JOB DONE", int(j[4]), _rows[i].global_position)
			Sfx.play("job", _rows[i].global_position, 0.0, 0.0)
			now.remove_at(i)
			count.remove_at(i)
			_add()
	_show()


func _show() -> void:
	_head.text = "JOBS          %d POINTS" % Game.points
	for i: int in 3:
		var j: Array = LIST[now[i]]
		_rows[i].text = "%s     %s+%d" % [j[0], ("%d / %d     " % [count[i], j[3]]) if int(j[3]) > 1 else "", j[4]]
	_best.text = "BEST DROP %.0f M      BEST FLIGHT %.0f M" % [float(Game.best.get("drop", 0.0)), float(Game.best.get("throw", 0.0))]
