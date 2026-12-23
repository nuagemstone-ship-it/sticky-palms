class_name ShellPlayer
extends Node3D
## Plays the songs of the music shells you found. They lie on a shelf next to it: tap one to hear it, tap it again to stop.

const SONGS: Array[String] = ["Low Tide", "Kelp Lullaby", "Old Stones", "Whale Road", "The Old Light", "Five Shells"]

var player: Player
var now: int = -1
var _sound: AudioStreamPlayer3D
var _shells: Array[Node3D] = []
var _dark: StandardMaterial3D
var _title: Label3D
var _cool: float = 0.0
var _t: float = 0.0
var _plate: Node3D
var _note: float = 0.0


func _ready() -> void:
	add_child(Models.node("player_box"))
	Boards.solid(self, Vector3(0.74, 0.62, 0.62), Vector3(0, 0.34, 0))
	var wood: Color = Color(0.36, 0.17, 0.06)
	var m: MeshLib = MeshLib.new()
	m.box(MeshLib.at(Vector3(1.22, 0.78, 0)), Vector3(1.50, 0.07, 0.40), wood)
	for x: float in [0.55, 1.89]:
		m.box(MeshLib.at(Vector3(x, 0.38, 0)), Vector3(0.09, 0.76, 0.34), wood * 0.8)
	add_child(m.ink(0.009).node())
	Boards.solid(self, Vector3(1.5, 0.82, 0.40), Vector3(1.22, 0.41, 0))
	_plate = Node3D.new()
	_plate.position = Vector3(-0.06, 0.70, 0)
	add_child(_plate)
	_dark = StandardMaterial3D.new()
	_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dark.albedo_color = Color(0.09, 0.24, 0.28)
	for i: int in 6:
		var n: MeshInstance3D = Models.node("loot_tune_%d" % i, _spot(i))
		n.visibility_range_end = 16.0
		add_child(n)
		_shells.append(n)
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 7.0
	_sound.max_distance = 40.0
	_sound.position = Vector3(-0.1, 1.45, 0)
	_sound.volume_db = -3.0
	add_child(_sound)
	_sound.finished.connect(func() -> void: play((now + 1) % 6))
	_title = MeshLib.text("", 0.095, Color(1, 0.86, 0.46))
	_title.position = Vector3(1.22, 1.28, 0.05)
	_title.visibility_range_end = 16.0
	add_child(_title)
	Game.restarted.connect(_again)
	_show()


func _spot(i: int) -> Vector3:
	return Vector3(0.62 + 0.24 * i, 0.825, 0.02)


static func have() -> Array:
	if not (Game.story["deep"] as Dictionary).has("tunes"):
		Game.story["deep"]["tunes"] = []
	return Game.story["deep"]["tunes"]


static func has_tune(i: int) -> bool:
	for k: Variant in have():
		if int(k) == i:
			return true
	return false


func _again() -> void:
	stop()
	_show()


## You found one: it goes straight to its place here.
func found(i: int) -> void:
	if has_tune(i):
		return
	have().append(i)
	Game.done()
	_show()
	Sfx.play("discover", player.head_pos(), 0.0, 0.0)
	Game.world.hunt.banner("NEW SONG: %s" % SONGS[i].to_upper(), "%d of 6. Hear it at the shell player in camp" % have().size(), Vector3.INF, 4.5)
	if have().size() == 6:
		Game.coins += 1500
		get_tree().create_timer(5.0).timeout.connect(func() -> void: Game.world.hunt.banner("ALL SIX SONGS", "+1500 coins", Vector3.INF, 4.0))


func _show() -> void:
	for i: int in 6:
		_shells[i].visible = true
		(_shells[i] as MeshInstance3D).material_override = null if has_tune(i) else _dark
	_title.text = ("music shells: %d of 6" % have().size()) if now < 0 else SONGS[now]


func play(i: int) -> void:
	for k: int in 6:      # the next one you have
		if has_tune((i + k) % 6):
			i = (i + k) % 6
			break
	if not has_tune(i):
		return
	now = i
	_sound.stream = load("res://audio/song_%d.ogg" % i)
	_sound.play()
	_show()


func stop() -> void:
	now = -1
	_sound.stop()
	_show()


func _process(dt: float) -> void:
	if player == null:
		return
	var far: float = player.head_pos().distance_to(global_position)
	if far > 45.0 and now >= 0:
		stop()
	if far > 18.0:
		return
	_t += dt
	_cool -= dt
	for i: int in 6:
		var at: Vector3 = _spot(i)
		if i == now:
			at = _plate.position + Vector3(0, 0.02 + 0.01 * sin(_t * 4.0), 0)
			_shells[i].rotation.y += dt * 1.6
		_shells[i].position = _shells[i].position.lerp(at, 1.0 - exp(-7.0 * dt))
	if now >= 0:
		_note -= dt
		if _note <= 0.0:
			_note = 0.5
			MeshLib.burst(self, _sound.global_position + global_basis.z * -0.2, Vector3.UP, 1, [Color(1.0, 0.6, 0.7), Color(1.0, 0.85, 0.4), Color(0.5, 0.95, 1.0)].pick_random(), 0.035, 0.6, -0.3, 1.6)
	if _cool > 0.0 or far > 4.0:
		return
	for p: Paw in player.paws:
		for i: int in 6:
			if has_tune(i) and p.pos.distance_to(_shells[i].global_position) < 0.15:
				_cool = 0.9
				p.buzz(0.6, 0.06)
				Sfx.play("click", p.pos, -4.0)
				if i == now:
					stop()
				else:
					play(i)
				return
		for i: int in 6:
			if not has_tune(i) and p.pos.distance_to(_shells[i].global_position) < 0.12:
				_cool = 1.2
				p.say("Not found yet")
				return
