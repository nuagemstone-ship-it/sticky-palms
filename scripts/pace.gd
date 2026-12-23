class_name Pace
extends Node
## Watches the real picture rate. If the headset cannot keep up, small things go first: sharpness at the
## edge of the view, chips and old pieces, then smooth edges. It never goes back up in the same session.

static var now: float = 0.0           ## pictures per second, measured over the last second
static var low: float = 0.0           ## the slowest second so far
static var cut: int = 0               ## how much was given up: 0 nothing, 1 small things, 2 smooth edges too
static var bits: float = 1.0          ## share of the chips that still fly
static var spare: int = 0             ## so many old pieces less

var _t: float = 0.0
var _n: int = 0
var _bad: int = 0
var _skip: float = 8.0                ## the first seconds are loading


func _ready() -> void:
	now = 0.0
	low = 0.0
	_set_cut(0)
	set_process(not Main.shots)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_RESUMED:
		_skip = maxf(_skip, 3.0)
		_t = 0.0
		_n = 0


func _process(_dt: float) -> void:
	var us: int = Time.get_ticks_usec()
	if _last > 0:
		feed((us - _last) / 1000000.0)
	_last = us


var _last: int = 0


func feed(dt: float) -> void:
	if _skip > 0.0:
		_skip -= dt
		return
	_t += dt
	_n += 1
	if _t < 1.0:
		return
	now = _n / _t
	low = now if low == 0.0 else minf(low, now)
	_bad = _bad + 1 if now < Game.hz * 0.965 else maxi(0, _bad - 1)
	_t = 0.0
	_n = 0
	if _bad >= 3 and cut < 2:
		_bad = 0
		_skip = 2.0
		_set_cut(cut + 1)


func _set_cut(k: int) -> void:
	cut = k
	bits = [1.0, 0.5, 0.35][k]
	spare = [0, 3, 5][k]
	var xr: OpenXRInterface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr != null and xr.is_initialized():
		xr.foveation_level = 2 if k == 0 else 3
	if k == 2 and is_inside_tree():
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
