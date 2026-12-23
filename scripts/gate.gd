class_name Gate
extends Node3D
## The round door in the Sunken City. Four stones stand around it. When all four hearts lie on them, it slides away.

const COLORS: Array[String] = ["gold", "green", "violet", "red"]
const REACH: float = 0.55

var player: Player
var world: World
var _door: Node3D
var _spots: Dictionary = {}       # colour -> [stone, heart that lies on it]
var _slide: float = 0.0
var _opening: bool = false
var _rumble: float = 0.0
var _t: float = 0.0
var _great: MeshInstance3D
var _great_at: Vector3
var _won_t: float = -1.0


func build(c: Vector3) -> void:
	_door = world.built("gate", Transform3D(Basis.IDENTITY, c + Vector3.DOWN * 0.12), 60.0)
	for i: int in 4:
		var a: float = PI * 0.25 + i * PI * 0.5
		var p: Vector3 = world.ground(c + Vector3(cos(a) * 6.6, 5, sin(a) * 6.6), 12.0)
		world.built("altar", Transform3D(Basis(Vector3.UP, a), p), 48.0)
		var h: MeshInstance3D = Models.node("loot_heart_" + COLORS[i], p + Vector3.UP * 1.34, Vector3.ZERO, Vector3.ONE * 1.7)
		h.visible = int((Game.story["hearts"] as Dictionary).get(COLORS[i], 0)) == 2
		add_child(h)
		_spots[COLORS[i]] = [p + Vector3.UP * 1.25, h]
	if Game.story["gate"]:
		_slide = 1.0
	# the great heart hangs over its own stone, deep under the door
	var f: Vector3 = world.ground(Vector3(c.x, -44, c.z - 13.5), 14.0)
	world.built("altar", Transform3D(Basis.from_scale(Vector3.ONE * 1.3), f), 48.0)
	_great_at = f + Vector3.UP * 2.5
	_great = Models.node("seaheart", _great_at, Vector3.ZERO, Vector3.ONE * 6.0)
	add_child(_great)


func spot(color: String) -> Vector3:
	return _spots[color][0]


func all_in() -> bool:
	for c: String in COLORS:
		if int((Game.story["hearts"] as Dictionary).get(c, 0)) != 2:
			return false
	return true


func _place(l: Loose, c: String) -> void:
	for p: Paw in player.paws:
		if p.held == l:
			p.held = null
			p.buzz(1.0, 0.15)
	Game.story["hearts"][c] = 2
	(_spots[c][1] as Node3D).visible = true
	var at: Vector3 = _spots[c][0]
	Sfx.play("heart", at, 2.0, 0.0, 0.8 + 0.12 * COLORS.find(c))
	MeshLib.burst(self, at, Vector3.UP, 40, Game.color_of("heart_" + c), 0.05, 4.0, -0.6, 1.8)
	l.collect()
	Game.done()
	if all_in():
		get_tree().create_timer(1.6).timeout.connect(func() -> void:
			_opening = true
			Game.story["gate"] = true
			Game.done()
			Sfx.play("gate", _door.global_position, 6.0, 0.0))


func _process(dt: float) -> void:
	if player == null or _door == null:
		return
	_t += dt
	if _opening:
		_slide = minf(1.0, _slide + dt / 7.0)
		_rumble -= dt
		if _rumble <= 0.0:
			_rumble = 0.14
			var a: float = randf() * TAU
			MeshLib.burst(self, _spots["gold"][0] * Vector3(0, 0, 0) + _door.global_position + Vector3(cos(a) * 3.6, 0.3, sin(a) * 3.6), Vector3.UP, 6, Color(0.90, 0.82, 0.62), 0.09, 1.8, 0.6, 1.6)
			for p: Paw in player.paws:
				p.buzz(0.4, 0.1)
		if _slide >= 1.0:
			_opening = false
	var c: Vector3 = Vector3(8, _door.position.y, -78)
	var s: float = smoothstep(0.0, 1.0, _slide)
	_door.position = Vector3(c.x + 7.1 * s, c.y, c.z)
	_door.rotation = Vector3(0, s * 1.4, -0.06 * s)
	var head: Vector3 = player.head_pos()
	if head.distance_to(_door.global_position) < 40.0:
		for k: String in COLORS:
			var h: Node3D = _spots[k][1]
			h.position.y = (_spots[k][0] as Vector3).y + 0.14 + 0.05 * sin(_t * 1.7 + (_spots[k][0] as Vector3).x)
			h.rotation.y += dt
		for n: Node in get_tree().get_nodes_in_group("loose"):
			var l: Loose = n
			if l.id.begins_with("heart_") and not l.is_queued_for_deletion():
				for k: String in COLORS:
					if l.global_position.distance_to(_spots[k][0]) < REACH and int((Game.story["hearts"] as Dictionary).get(l.id.trim_prefix("heart_"), 0)) != 2:
						_place(l, l.id.trim_prefix("heart_"))
						return
	if head.distance_to(_great_at) < 45.0:
		_great.rotation.y += dt * 0.5
		var beat: float = pow(maxf(0.0, sin(_t * 2.6)), 8.0)
		_great.scale = Vector3.ONE * (6.0 + 0.55 * beat)
		_great.position.y = _great_at.y + 0.12 * sin(_t * 0.9)
		if not Game.story["won"]:
			for p: Paw in player.paws:
				if p.pos.distance_to(_great.position) < 0.85:
					_win(p)
					break
	if _won_t >= 0.0:      # a firework of light, all around the hall
		_won_t += dt
		_rumble -= dt
		if _rumble <= 0.0:
			_rumble = 0.28
			var at: Vector3 = _great_at + Vector3(randf_range(-9, 9), randf_range(1, 7), randf_range(0, 18))
			MeshLib.burst(self, at, Vector3.UP, 26, [Color(1.0, 0.80, 0.30), Color(0.40, 1.0, 0.62), Color(0.76, 0.52, 1.0), Color(1.0, 0.42, 0.28), Color(0.45, 0.85, 1.0)].pick_random(), 0.10, 4.5, 1.4, 1.8)
			Sfx.play("pop", at, -4.0, 0.2, 0.7)
		if _won_t > 9.0:
			_won_t = -1.0


func _win(p: Paw) -> void:
	Game.story["won"] = true
	p.buzz(1.0, 0.5)
	_won_t = 0.0
	Sfx.play("fanfare", _great_at, 4.0, 0.0)
	Sfx.play("heart", _great_at, 4.0, 0.0, 0.6)
	var l: Loose = Loose.make("crown")
	get_parent().add_child(l)
	l.global_position = _great_at + Vector3(0, -0.6, 0.9)
	Game.done()
	world.hunt.check()
