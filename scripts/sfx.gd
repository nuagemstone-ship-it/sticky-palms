extends Node
## Every sound in the game. Sfx.play("name", where, loudness in dB, how much the pitch may wander, pitch).

const VOICES: int = 26
var _lib: Dictionary = {}                 # "name" -> [streams], from name_0, name_1 ...
var _pool: Array[AudioStreamPlayer3D] = []
var _next: int = 0
var _last: Dictionary = {}
var _loops: Dictionary = {}
var quiet: bool = false
var log_: Dictionary = {}                 ## how often each sound was asked for (tests look here)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DirAccess.dir_exists_absolute("res://audio"):
		for f: String in ResourceLoader.list_directory("res://audio"):
			if not f.ends_with(".res"):
				continue
			var n: String = f.get_basename()
			var cut: int = n.rfind("_")
			if cut > 0 and n.substr(cut + 1).is_valid_int():
				n = n.substr(0, cut)
			if not _lib.has(n):
				_lib[n] = []
			_lib[n].append(load("res://audio/" + f))
	# guns may be louder than everything else without ever crackling
	var lim: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	lim.pre_gain_db = 3.5
	lim.ceiling_db = -0.6
	lim.release = 0.16
	AudioServer.add_bus_effect(0, lim)
	for i: int in VOICES:
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.unit_size = 5.0
		p.max_distance = 140.0
		p.attenuation_filter_cutoff_hz = 9000.0
		p.attenuation_filter_db = -14.0
		p.panning_strength = 1.3
		p.max_polyphony = 1
		add_child(p)
		_pool.append(p)


func has(n: String) -> bool:
	return _lib.has(n)


func play(n: String, at: Vector3, db: float = 0.0, wander: float = 0.06, pitch: float = 1.0) -> void:
	log_[n] = int(log_.get(n, 0)) + 1
	if not _lib.has(n) or quiet:
		return
	var now: int = Time.get_ticks_msec()
	if now - int(_last.get(n, -99)) < 22:      # the same sound twice at once only gets louder, not better
		return
	_last[n] = now
	var list: Array = _lib[n]
	var p: AudioStreamPlayer3D = null
	for i: int in VOICES:
		var q: AudioStreamPlayer3D = _pool[(_next + i) % VOICES]
		if not q.playing:
			p = q
			_next = (_next + i + 1) % VOICES
			break
	if p == null:
		p = _pool[_next]
		_next = (_next + 1) % VOICES
	p.stream = list[randi() % list.size()]
	p.global_position = at
	# close by it is exactly this loud. Without the cap everything in your hands would be as loud as a gun.
	p.volume_db = db
	p.max_db = clampf(db, -24.0, 6.0)
	p.pitch_scale = maxf(0.05, pitch * randf_range(1.0 - wander, 1.0 + wander) * lerpf(0.45, 1.0, clampf(Engine.time_scale, 0.0, 1.0)))
	p.play()


## A gunshot: the crack here, then the same shot coming back from the building and the city.
func shot(n: String, at: Vector3, big: float) -> void:
	play(n, at, 6.0, 0.04)
	play("tail", at, 0.0 + big * 3.0, 0.06, clampf(1.15 - big * 0.18, 0.7, 1.2))
	for e: Array in [[0.14, Vector3(0, 12, -22), -11.0, 0.86], [0.33, Vector3(34, 6, -8), -16.0, 0.74], [0.55, Vector3(-60, 10, -70), -13.0, 0.6]]:
		get_tree().create_timer(e[0], true, false, false).timeout.connect(func() -> void: play("echo", e[1], e[2] + big * 3.0, 0.05, e[3]))


## A sound that keeps running on something: motors, stretching rubber. loud 0 stops it.
func loop(key: String, n: String, on: Node3D, loud: float, pitch: float = 1.0) -> void:
	var p: AudioStreamPlayer3D = _loops.get(key)
	if loud <= 0.01:
		if p != null and is_instance_valid(p):
			p.queue_free()
		_loops.erase(key)
		return
	if p == null or not is_instance_valid(p):
		if not _lib.has(n) or on == null or not on.is_inside_tree():
			return
		p = AudioStreamPlayer3D.new()
		p.stream = _lib[n][0]
		p.unit_size = 4.0
		p.max_distance = 90.0
		on.add_child(p)
		p.play()
		_loops[key] = p
	p.volume_db = linear_to_db(loud)
	p.max_db = clampf(p.volume_db, -24.0, 6.0)
	p.pitch_scale = maxf(0.05, pitch)
