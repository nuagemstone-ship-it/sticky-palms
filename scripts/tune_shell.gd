class_name TuneShell
extends Loose
## A music shell. You hear its song from far away: follow it. Take it in your hand and it goes to the shell player in camp.

var number: int = 0
var _song: AudioStreamPlayer3D
var _spin: float = 0.0
var _note: float = 0.0


static func make_tune(i: int) -> TuneShell:
	var t: TuneShell = TuneShell.new()
	t.number = i
	t.id = "tune_%d" % i
	t.freeze = true
	return t


func _ready() -> void:
	super._ready()
	freeze = true
	(get_child(0) as MeshInstance3D).scale = Vector3.ONE * 1.5
	_song = AudioStreamPlayer3D.new()
	_song.stream = load("res://audio/song_%d.ogg" % number)
	_song.unit_size = 2.6
	_song.max_distance = 26.0
	_song.volume_db = -5.0
	add_child(_song)
	_song.finished.connect(_song.play)


func take() -> void:
	super.take()
	Game.world.trench.shells.found(number)
	MeshLib.burst(get_parent(), global_position, Vector3.UP, 26, Game.color_of(id), 0.035, 2.0, -0.6, 1.4)
	collect()


func _process(dt: float) -> void:
	var far: float = Game.world.player.head_pos().distance_to(global_position)
	if (far < 28.0) != _song.playing:
		if far < 28.0:
			_song.play(randf() * 20.0)
		else:
			_song.stop()
	if far > 28.0:
		return
	_spin += dt
	(get_child(0) as Node3D).rotation.y = _spin * 0.8
	(get_child(0) as Node3D).position.y = 0.05 * sin(_spin * 1.6)
	_note -= dt
	if _note <= 0.0:
		_note = 0.7
		MeshLib.burst(get_parent(), global_position + Vector3.UP * 0.15, Vector3.UP, 1, Game.color_of(id), 0.040, 0.7, -0.4, 1.8)
