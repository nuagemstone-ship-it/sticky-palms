extends Node3D
## Starts VR and builds the city around you. Without a headset it still runs, for the tests.

var world: City
var player: Player
var map: WristMap                 ## over your left wrist
var fps_now: float = 0.0          ## pictures per second right now
var fps_low: float = 999.0        ## the worst second of the last minute
var _lows: Array[float] = []
var _xr: XRInterface
var _rates: Array[float] = []
var _rate: float = 90.0
var _slow: int = 0
var _t: float = 0.0
var _frames: int = 0


func _ready() -> void:
	add_to_group("main")
	player = Player.new()
	world = City.new()
	world.player = player
	player.world = world
	add_child(world)
	add_child(player)
	Game.player = player
	# you always go on exactly where you stopped, with the same stars; only a new game starts in the hideout
	var h: Array = Game.here
	if h.size() == 4:
		player.start_at(Vector3(float(h[0]), float(h[1]) + 0.04, float(h[2])), float(h[3]))
	else:
		player.start_at(City.HOME, City.HOME_FACING)
	for p: Hand in player.hands:
		p.add_to_group("hands")
	map = WristMap.make(player, world)
	add_child(map)
	_warm_up.call_deferred()
	_xr = XRServer.find_interface("OpenXR")
	if _xr != null and _xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if _xr.has_signal("session_begun"):
			_xr.connect("session_begun", _session)


## Draws everything that can turn up later once, while your eyes are still closed. Otherwise the first shot or the first person you see would make the picture stutter.
func _warm_up() -> void:
	var f: Folk = world.crowd.folk
	var ids: Array[int] = []
	for i: int in 3:
		ids.append(f.add(Looks.someone("street")))
	for n: String in ["loot_cash", "loot_coins", "loot_soda", "loot_chips", "loot_candy", "loot_coconut", "loot_shades", "loot_radio", "loot_mag_pistol", "loot_mag_smg", "loot_mag_rifle", "loot_mag_shotgun", "casing", "casing_shell", "till", "till_drawer", "camera", "siren", "alarm_button", "gun_pistol", "gun_pistol_slide"]:
		Models.get_mesh(n)
	for k: int in 12:
		player.dim(1.0)
		var c: Transform3D = player.cam.global_transform
		var ahead: Vector3 = -c.basis.z
		for i: int in 3:
			f.at[ids[i]] = Transform3D(Basis.IDENTITY, c.origin + ahead * float([1.4, 12.0, 32.0][i]) + Vector3.DOWN * 0.5)
			f.pose(ids[i], 0.0, 0.0, 0.0)
		if k == 3:   # far away behind the walls, so you never see them
			var at: Vector3 = c.origin + ahead * 30.0
			Fx.flash(Transform3D(c.basis, at), 0.3)
			Fx.trail(at, at + c.basis.x * 0.5)
			Fx.puff(at, -ahead, Color(0.8, 0.8, 0.8))
			Fx.wires(at, at + c.basis.x * 0.3)
			Fx.hole(Vector3(0, -45, 0), Vector3.UP)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	for i: int in ids:
		f.remove(i)


func _session() -> void:
	for r: Variant in _xr.call("get_available_display_refresh_rates"):
		if float(r) >= 72.0 and float(r) <= 120.5:
			_rates.append(float(r))
	_rates.sort()
	if _xr.has_method("set_cpu_level"):   # ask the headset for steady high speed
		_xr.call("set_cpu_level", 2)
		_xr.call("set_gpu_level", 2)
	_set_rate(90.0 if 90.0 in _rates else (_rates[-1] if not _rates.is_empty() else float(_xr.call("get_display_refresh_rate"))))


func _set_rate(r: float) -> void:
	_rate = r if r > 30.0 else 90.0
	_xr.call("set_display_refresh_rate", _rate)
	Engine.physics_ticks_per_second = roundi(_rate)
	_slow = 0


## Counts pictures for the screen in the hideout, and steps the headset down (90, 80, 72) if it can't hold the speed.
func _process(dt: float) -> void:
	_t += dt
	_frames += 1
	if _t < 1.0:
		return
	fps_now = _frames / _t
	_t = 0.0
	_frames = 0
	if Time.get_ticks_msec() < 8000 or fps_now < 20.0:   # still loading, or the headset is off
		return
	_lows.append(fps_now)
	if _lows.size() > 60:
		_lows.pop_front()
	fps_low = _lows.min()
	if _xr == null or _rates.is_empty():
		return
	_slow = _slow + 1 if fps_now < _rate * 0.94 else maxi(0, _slow - 1)
	if _slow >= 6:
		var i: int = _rates.find(_rate)
		if i > 0:
			_set_rate(_rates[i - 1])
		else:
			_slow = 0


func screen_rate() -> int:
	return roundi(_rate)
