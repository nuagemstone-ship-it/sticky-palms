extends Node
## What the game remembers: points, what is unlocked, your settings. Saves by itself.

signal changed
signal scored(what: String, points: int, at: Vector3)
signal event(kind: String, info: Dictionary)

const TUNE_DEFAULT: Dictionary = {"jump": 1.15, "push": 1.0, "max_speed": 10.0, "gravity": 8.5, "air": 0.35,
	"arm": 1.0, "friction": 4.0, "keep": 0.35, "snap": 0.55, "turn": 0.0, "tilt": 0.0, "hand_reload": 1.0}
## The board in the world changes these in 5 steps.
const STEPS: Dictionary = {
	"speed": {"max_speed": [7.0, 8.5, 10.0, 12.0, 15.0], "push": [0.90, 0.95, 1.0, 1.06, 1.12]},
	"jump": {"jump": [0.9, 1.0, 1.15, 1.35, 1.6]},
	"gravity": {"gravity": [6.0, 7.0, 8.5, 10.0, 12.0]},
	"tilt": {"tilt": [-12.0, -6.0, 0.0, 6.0, 12.0]},
}
const SAVE: String = "user://ragyard.json"

var tune: Dictionary = TUNE_DEFAULT.duplicate()
var step: Dictionary = {"speed": 2, "jump": 2, "gravity": 2, "tilt": 2}
var points: int = 0
var total: int = 0
var unlocked: Dictionary = {}
var free_all: bool = false        ## every weapon open, without earning it
var stats: Dictionary = {}
var jobs_done: Dictionary = {}
var best: Dictionary = {}
var xray: bool = false            ## see the skeletons
var hz: int = 72                 ## pictures and physics steps per second
var saving: bool = true          ## tests switch this off
var _dirty: float = -1.0


func _ready() -> void:
	load_game()


func t(key: String) -> float:
	return tune[key]


func nudge(key: String, by: int) -> void:
	step[key] = clampi(int(step[key]) + by, 0, 4)
	_apply_steps()
	touch()


func set_tune(key: String, v: float) -> void:
	tune[key] = v
	touch()


func _apply_steps() -> void:
	for k: String in STEPS:
		var set_: Dictionary = STEPS[k]
		for what: String in set_:
			tune[what] = set_[what][int(step[k])]


var asleep: bool = false              ## while everything is being prepared nothing counts


func score(what: String, n: int, at: Vector3) -> void:
	if n <= 0 or asleep:
		return
	points += n
	total += n
	scored.emit(what, n, at)
	touch()


func tell(kind: String, info: Dictionary = {}) -> void:
	if asleep:
		return
	stats[kind] = int(stats.get(kind, 0)) + 1
	event.emit(kind, info)


func set_xray(on: bool) -> void:
	xray = on
	RenderingServer.global_shader_parameter_set(&"xray", 1.0 if on else 0.0)
	for d: Dummy in Dummy.all:
		d.look.set_xray(on)
	changed.emit()


## Keeps the highest value ever reached. True if this one is a new best.
func record(key: String, v: float) -> bool:
	if asleep:
		return false
	if v > float(best.get(key, 0.0)):
		best[key] = snappedf(v, 0.01)
		touch()
		return true
	return false


func has(id: String) -> bool:
	return unlocked.has(id)


func unlock(id: String) -> void:
	unlocked[id] = true
	touch()


func touch() -> void:
	changed.emit()
	if _dirty < 0.0:
		_dirty = 1.5


func _process(dt: float) -> void:
	if _dirty >= 0.0:
		_dirty -= dt / maxf(Engine.time_scale, 0.01)
		if _dirty < 0.0:
			save_game()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		save_game()


func save_game() -> void:
	_dirty = -1.0
	if not saving:
		return
	var f: FileAccess = FileAccess.open(SAVE + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"v": 1, "points": points, "total": total, "unlocked": unlocked, "stats": stats, "jobs": jobs_done,
		"best": best, "step": step, "turn": tune["turn"], "hand_reload": tune["hand_reload"], "free_all": free_all}))
	f.close()
	DirAccess.rename_absolute(SAVE + ".new", SAVE)


func load_game() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary:
		return
	points = int(d.get("points", 0))
	total = int(d.get("total", 0))
	unlocked = d.get("unlocked", {})
	stats = d.get("stats", {})
	jobs_done = d.get("jobs", {})
	best = d.get("best", {})
	for k: String in d.get("step", {}):
		if step.has(k):
			step[k] = clampi(int(d["step"][k]), 0, 4)
	tune["turn"] = float(d.get("turn", 0.0))
	tune["hand_reload"] = float(d.get("hand_reload", 1.0))
	free_all = bool(d.get("free_all", false))
	_apply_steps()
