class_name Main
extends Node3D
## Starts the headset, builds the yard and puts you in it.

static var player: Player
static var yard: Yard
static var shots: bool = false        ## pictures and tests: no waiting


func _ready() -> void:
	var xr: XRInterface = XRServer.find_interface("OpenXR")
	var vr: bool = xr != null and xr.is_initialized()
	if vr:
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		xr.connect("session_begun", _session.bind(xr))
		xr.connect("pose_recentered", func() -> void: player.go_home())
		xr.connect("session_visible", Game.save_game)
	add_child(Fx.new())
	add_child(Pace.new())
	yard = Yard.new()
	add_child(yard)
	player = Player.new()
	add_child(player)
	yard.begin(player)
	if not shots:
		var w: Warm = Warm.new()
		w.player = player
		add_child(w)
	if not vr and not shots:
		player.enter_flat()


## Ask for 90 Hz pictures only if there is room: 72 that never drop beat 90 that stutter.
func _session(xr: OpenXRInterface) -> void:
	var rates: Array = xr.get_available_display_refresh_rates()
	var want: float = 72.0
	if rates.has(want) or rates.is_empty():
		xr.display_refresh_rate = want
	else:
		want = xr.display_refresh_rate if xr.display_refresh_rate > 0.0 else 72.0
	Game.hz = roundi(want)
	Engine.physics_ticks_per_second = Game.hz
