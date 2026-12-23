class_name Trench
extends Node3D
## The Midnight Trench: the second world, far below the Heart of the Sea. Knows its places, builds everything in it and keeps the quests down there.

const ZONES: Array[String] = ["star", "bones", "vents", "hollow", "light", "dock", "abyss", "song"]
const TOP: float = -66.0              ## below this you are in the trench

var world: World
var player: Player
var data: Dictionary
var up_bell: SeaBell
var down_bell: SeaBell
var path: Array[Vector3] = []         ## the round trip through all places, always in open water
var _mid: Array[Vector3] = []
var _size: Array[Vector3] = []
var _hot: Array = []                  # [foot, strength]
var _lid: Array[Node3D] = []
var _lid_solid: CollisionShape3D
var dock: Dock
var light: Lighthouse
var whale: Whale
var song: Singing
var king: King
var run: RingRun
var jellies: Array[BigJelly] = []
var maps: Array[TrenchMap] = []
var shells: ShellPlayer
var tank: Aquarium
var tunes: Array[TuneShell] = []
var _open: float = 0.0
var _t: float = 0.0
var _tick: float = 0.0


## Reads the plan and adds what lies down here to the lists of the world. Called before anything is built.
func plan(w: World) -> void:
	world = w
	data = (load("res://cave/trench.json") as JSON).data
	for z: String in ZONES:
		_mid.append(w.v3(data["zones"][z]["c"]))
		_size.append(w.v3(data["zones"][z]["r"]))
	for p: Array in data["path"]:
		path.append(w.v3(p))
	for k: String in ["ores", "digs", "clams", "chests", "flora", "crystals"]:
		(w.data[k] as Array).append_array(data[k])
	for s: Dictionary in data["smokers"]:
		_hot.append([w.v3(s["p"]), float(s["s"])])


func zone_at(p: Vector3) -> String:
	var best: int = 0
	var d: float = 1e9
	for i: int in ZONES.size():
		var e: float = ((p - _mid[i]) / _size[i]).length()
		if e < d:
			d = e
			best = i
	return ZONES[best]


func site(k: String) -> Vector3:
	return world.v3(data["sites"][k])


## Warm water above the vents pushes you up. Gives back how fast it speeds you up.
func lift(p: Vector3) -> float:
	for h: Array in _hot:
		var f: Vector3 = h[0]
		var s: float = h[1]
		var r: float = Vector2(p.x - f.x, p.z - f.z).length()
		if r < 2.4 * s and p.y > f.y + 3.0 * s and p.y < f.y + 24.0:
			return 15.0 * (1.0 - r / (2.4 * s)) * (1.0 - smoothstep(f.y + 16.0, f.y + 24.0, p.y))
	return 0.0


## The next place to swim to on the way to p: straight if you can see it, along the round trip if not.
func way_to(p: Vector3) -> Vector3:
	var me: Vector3 = player.head_pos()
	if me.distance_to(p) < 16.0:
		return p
	var a: int = 0
	var b: int = 0
	for i: int in path.size():
		if path[i].distance_to(me) < path[a].distance_to(me):
			a = i
		if path[i].distance_to(p) < path[b].distance_to(p):
			b = i
	var n: int = path.size()
	var fwd: int = posmod(b - a, n)
	if fwd == 0:
		return p
	return path[posmod(a + (1 if fwd <= n / 2 else -1) * mini(3, mini(fwd, n - fwd)), n)]


## A place on the round trip, smooth between its points.
func along(t: float) -> Vector3:
	var n: int = path.size()
	var i: int = int(floorf(t))
	return path[posmod(i, n)].cubic_interpolate(path[posmod(i + 1, n)], path[posmod(i - 1, n)], path[posmod(i + 2, n)], t - i)


func build() -> void:
	player = world.player
	_plants()
	_vents()
	_way_down()
	for k: Array in [["ribs", "bones", 7, 9.0], ["vertebra", "bones", 9, 6.0], ["nautilus", "abyss", 5, 7.0], ["nautilus", "bones", 2, 8.0], ["vertebra", "hollow", 3, 7.0]]:
		_strew(k[0], k[1], k[2], k[3])
	world.built("skull", Transform3D(Basis.from_euler(Vector3(0.10, 0.7, 0.05)), site("skull") + Vector3.DOWN * 0.3), 60.0)
	var plaza: Vector3 = site("plaza")
	for i: int in 5:
		var a: float = i * TAU / 5.0 + 0.3
		world.built("column_%d" % [1, 2, 1, 2, 2][i], Transform3D(Basis(Vector3.UP, a), world.ground(plaza + Vector3(cos(a) * 7.5, 5, sin(a) * 7.5), 14.0) + Vector3.DOWN * 0.2), 50.0)
	_bells()
	_quests()
	_music()
	get_tree().create_timer(7.0).timeout.connect(world.hunt.check)      # maybe the hunt you are on was done long ago


const DOOR: Vector3 = Vector3(-66.5, -99.6, 64.5)      ## the round door of the Singing Cave
const INTO: Vector3 = Vector3(-10, 0, 12)


func _quests() -> void:
	dock = Dock.new()
	dock.world = world
	dock.player = player
	world.add_child(dock)
	dock.build(world.ground(site("sub") + Vector3.UP * 3.0, 9.0))
	light = Lighthouse.new()
	light.world = world
	light.player = player
	world.add_child(light)
	var spots: Array[Vector3] = [site("m0"), site("m1"), site("m2")]
	light.build(site("tower"), spots, site("sun"))
	whale = Whale.new()
	whale.world = world
	whale.player = player
	world.add_child(whale)
	whale.build(site("whale"))
	song = Singing.new()
	song.world = world
	song.player = player
	world.add_child(song)
	song.build(site("shells"), DOOR, INTO)
	king = King.new()
	king.world = world
	king.player = player
	world.add_child(king)
	king.build(site("giant"))
	run = RingRun.new()
	run.world = world
	run.player = player
	world.add_child(run)
	var post: Vector3 = dock.global_transform * Vector3(6.6, 3.0, 3.6)
	run.build(world.ground(post, 9.0), dock.global_transform * Vector3(3.0, 0, 0.4))
	_jellies()
	var sun: Vector3 = site("sun") + Vector3(-10.5, 2.0, -1.0)      # the treasure room behind the sun door
	for i: int in 2:
		world.hunt._chest_at(Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.6 * (i * 2 - 1)), world.ground(sun + Vector3(-1.4, 0.0, 2.1 * (i * 2 - 1)), 6.0) + Vector3.DOWN * 0.04), "song")


func _jellies() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 77
	var tints: Array[Color] = [Color(1.0, 0.52, 0.86), Color(0.42, 0.90, 1.0), Color(0.72, 0.56, 1.0), Color(1.0, 0.78, 0.42)]
	for q: Array in [["hollow", 4], ["star", 3], ["abyss", 3], ["light", 2]]:
		var i: int = ZONES.find(q[0])
		var put: int = 0
		for k: int in 400:
			if put >= int(q[1]):
				break
			var a: float = r.randf() * TAU
			var f: float = r.randf_range(0.2, 0.75)
			var g: Vector3 = world.ground(_mid[i] + Vector3(cos(a) * _size[i].x * f, 0, sin(a) * _size[i].z * f), 40.0)
			var p: Vector3 = g + Vector3.UP * r.randf_range(4.2, 6.5)
			if not world.shoals._free(p, 2.6) or not world.shoals._free(p + Vector3.UP * 5.0, 1.5) or path.any(func(o: Vector3) -> bool: return o.distance_to(p) < 6.0) or jellies.any(func(o: BigJelly) -> bool: return o.home.distance_to(p) < 7.0) or whale.global_position.distance_to(p) < 13.0:
				continue
			var j: BigJelly = BigJelly.new()
			j.player = player
			j.home = p
			j.color = tints[jellies.size() % 4]
			world.add_child(j)
			j.global_position = p
			jellies.append(j)
			put += 1


## Six music shells, three up in the old sea and three down here. The shell player and the aquarium stand in camp.
func _music() -> void:
	shells = ShellPlayer.new()
	shells.player = player
	world._put(shells, World.HOME + Vector3(-7.6, 3.2, -5.6), World.HOME + Vector3(0, 0, -1), 0.03)
	tank = Aquarium.new()
	tank.player = player
	world._put(tank, World.HOME + Vector3(11.0, 3.2, 5.4), World.HOME + Vector3(0, 0, -1), 0.03)
	for i: int in 6:
		if not ShellPlayer.has_tune(i):
			_tune(i)
	Game.restarted.connect(func() -> void:
		dock.again()
		light.again()
		whale.again()
		song.again()
		king.again()
		run._stop()
		run._write()
		_open = 0.0
		_show_lid()
		for t: TuneShell in tunes:
			if is_instance_valid(t):
				t.queue_free()
		tunes.clear()
		for i: int in 6:
			_tune(i))


func _tune(i: int) -> void:
	var t: TuneShell = TuneShell.make_tune(i)
	world.add_child(t)
	t.global_position = _tune_spot(i) + Vector3.UP * 0.85
	tunes.append(t)


func _tune_spot(i: int) -> Vector3:
	match i:
		3: return world.ground(site("skull") + Vector3(0, 1.2, 0), 5.0)
		4: return world.ground(site("sun") + Vector3(-10.5, 2.0, -1.0), 8.0) + Vector3.UP * 0.55
		5: return world.ground(_mid[7] + Vector3(1.0, 1.0, 1.0), 12.0)
	var zone: String = ["reef", "kelp", "ruins"][i]
	var from: Array = world.data["digs"].filter(func(d: Dictionary) -> bool: return d["z"] == zone)
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 40 + i
	for k: int in 300:      # some way off from the spots where treasure lies
		var c: Vector3 = world.v3(from[r.randi() % from.size()]["p"])
		var a: float = r.randf() * TAU
		var q: float = r.randf_range(4.0, 11.0)
		var g: Vector3 = world.ground(c + Vector3(cos(a) * q, 5.0, sin(a) * q), 16.0)
		if g.y < c.y + 3.5 and world.zone_at(g + Vector3.UP) == zone and world.shoals._free(g + Vector3.UP * 0.95, 0.60) and world.shoals._free(g + Vector3.UP * 2.4, 0.60):
			return g
	return world.v3(from[0]["p"]) + Vector3(1.5, 0.2, 0)


## A quest down here is done: big words, a fanfare, and the hunt looks whether it was waiting for this.
func finished(_what: String, big: String, small: String, at: Vector3) -> void:
	Game.done()
	Sfx.play("fanfare", player.head_pos() + Vector3.UP * 0.4, -3.0, 0.0)
	world.hunt.banner(big, small, at, 5.0)
	get_tree().create_timer(4.4).timeout.connect(world.hunt.check)


## Where the arrow points for a quest.
func goal(what: String) -> Vector3:
	if tank == null:      # not everything stands yet
		return Vector3.INF
	match what:
		"sub": return dock.now()
		"beam": return light.goal()
		"whale": return whale.global_position
		"song": return song.mouth(2)
		"king": return king.global_position
		"run": return run.goal() if run.on else run._button.global_position
		"tank3": return tank.global_position + Vector3.UP
	return Vector3.INF


func mid(z: String) -> Vector3:
	return _mid[ZONES.find(z)]


## Big things that lie about: along the floor of a place, out of the way of the quests and the round trip.
func _strew(model: String, zone: String, many: int, gap: float) -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = hash(model + zone)
	var i: int = ZONES.find(zone)
	var put: Array[Vector3] = []
	for k: int in many * 30:
		if put.size() >= many:
			return
		var a: float = r.randf() * TAU
		var q: float = sqrt(r.randf()) * 0.82
		var p: Vector3 = _mid[i] + Vector3(cos(a) * _size[i].x * q, -2.0, sin(a) * _size[i].z * q)
		var g: Vector3 = world.ground(p, 40.0)
		var ok: bool = g.y < p.y - 2.5 and not put.any(func(o: Vector3) -> bool: return o.distance_to(g) < gap)
		for s: String in (data["sites"] as Dictionary).keys():
			ok = ok and Vector2(site(s).x - g.x, site(s).z - g.z).length() > 9.0
		if not ok:
			continue
		put.append(g)
		var tilt: Vector3 = Vector3(r.randf_range(-0.12, 0.12), r.randf() * TAU, r.randf_range(-0.12, 0.12))
		if model == "vertebra":
			tilt = Vector3(r.randf_range(-0.6, 0.6), r.randf() * TAU, r.randf_range(-0.9, 0.9))
		world.built(model, Transform3D(Basis.from_euler(tilt), g + Vector3.DOWN * (0.45 if model == "ribs" else 0.22)), 56.0)


func _plants() -> void:
	for k: int in 3:
		var xfs: Array[Transform3D] = []
		var li: Array[Color] = []
		var body: StaticBody3D = StaticBody3D.new()
		world.add_child(body)
		for d: Dictionary in data["lamps"]:
			if int(d["k"]) == k:
				var s: float = float(d["s"])
				xfs.append(Transform3D(Basis(Vector3.UP, float(d["r"])) * Basis.from_scale(Vector3.ONE * s), world.v3(d["p"])))
				li.append(world._light(d))
				world._pillar(body, Transform3D(Basis.IDENTITY, world.v3(d["p"]) + Vector3.UP * 1.0 * s), 0.13 * s, 2.0 * s)
		world._multi(Models.get_mesh("glowtree_%d" % k), xfs, 52.0, li, [], Models.plain("glowtree_%d" % k))
	var stars: Array[Transform3D] = []
	for d: Dictionary in data["worms"]:
		stars.append(Transform3D(Basis(Vector3.UP, float(d["s"]) * 9.0) * Basis.from_scale(Vector3.ONE * float(d["s"])), world.v3(d["p"])))
	world._multi(Models.get_mesh("glowworm"), stars, 46.0)


func _vents() -> void:
	for i: int in (data["smokers"] as Array).size():
		var d: Dictionary = data["smokers"][i]
		var s: float = float(d["s"])
		var p: Vector3 = world.v3(d["p"])
		world.built("smoker_%d" % (i % 2), Transform3D(Basis(Vector3.UP, float(d["r"])) * Basis.from_scale(Vector3.ONE * s), p), 56.0)
		var top: Vector3 = p + Vector3.UP * 4.5 * s
		world._group(_smoke(top, s), top + Vector3.UP * 4.0, 42.0)
		if i % 4 == 0:
			Sfx.place_loop(world, "loop_lava", top, -9.0, 16.0)


## Dark, soft smoke that boils up, with bubbles in it.
func _smoke(at: Vector3, s: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var m: SphereMesh = SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 8
	m.rings = 4
	var mt: StandardMaterial3D = StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.proximity_fade_enabled = false
	m.material = mt
	p.mesh = m
	p.amount = 22
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3.UP
	p.spread = 7.0
	p.initial_velocity_min = 1.7 * s
	p.initial_velocity_max = 2.5 * s
	p.gravity = Vector3(0.05, 0.12, 0.0)
	p.angular_velocity_max = 40.0
	p.scale_amount_min = 0.7 * s
	p.scale_amount_max = 1.2 * s
	var c: Curve = Curve.new()
	c.max_value = 2.0      # first: otherwise the points are cut off at 1
	for q: Vector2 in [Vector2(0, 0.40), Vector2(0.12, 0.62), Vector2(0.45, 1.15), Vector2(1, 1.95)]:
		c.add_point(q)
	p.scale_amount_curve = c
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.62, 0.24, 0.95), Color(0.62, 0.20, 0.13, 0.85), Color(0.115, 0.070, 0.105, 0.80), Color(0.10, 0.065, 0.115, 0.55), Color(0.09, 0.06, 0.12, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.07, 0.17, 0.62, 1.0])
	p.color_ramp = g
	world.add_child(p)
	p.global_position = at
	return p


## The hole in the floor of the Heart of the Sea. Six stone leaves slide away once you have touched the great heart.
func _way_down() -> void:
	var at: Vector3 = world.v3(data["hole"]) + Vector3.UP * 0.25
	var rim: MeshInstance3D = Models.node("hole_rim", at)
	world.add_child(rim)
	world._group(rim, at, 50.0)
	for i: int in 6:
		var l: MeshInstance3D = Models.node("hole_lid", at, Vector3(0, i * TAU / 6.0, 0))
		world.add_child(l)
		_lid.append(l)
	var sb: StaticBody3D = StaticBody3D.new()
	_lid_solid = CollisionShape3D.new()
	var c: CylinderShape3D = CylinderShape3D.new()
	c.radius = 3.3
	c.height = 0.4
	_lid_solid.shape = c
	sb.add_child(_lid_solid)
	world.add_child(sb)
	sb.global_position = at + Vector3.UP * 0.05
	_open = 1.0 if Game.story["won"] else 0.0
	_show_lid()


func _show_lid() -> void:
	var at: Vector3 = world.v3(data["hole"]) + Vector3.UP * 0.25
	var s: float = smoothstep(0.0, 1.0, _open)
	for i: int in 6:
		var a: float = i * TAU / 6.0
		_lid[i].position = at + Vector3(cos(a), 0, -sin(a)) * 3.3 * s + Vector3.DOWN * 0.18 * s
		_lid[i].visible = _open < 1.0
	_lid_solid.set_deferred("disabled", _open > 0.25)


func _bells() -> void:
	up_bell = SeaBell.new()
	up_bell.player = player
	up_bell.down = false
	var g: Vector3 = world.ground(site("bell") + Vector3.UP * 4.0, 12.0)
	_bell(up_bell, g, Vector3(8, g.y, -84), 60.0)
	down_bell = SeaBell.new()
	down_bell.player = player
	var h: Vector3 = world.ground(World.HOME + Vector3(5.0, 4.0, -7.4), 9.0)
	_bell(down_bell, h, World.HOME, 60.0)
	var log_: LogBoard = LogBoard.new()
	log_.player = player
	world._put(log_, World.HOME + Vector3(0.75, 3.2, 6.2), World.HOME + Vector3(0.3, 0, -1), 0.03)
	up_bell.other = down_bell
	down_bell.other = up_bell
	for b: SeaBell in [up_bell, down_bell]:      # a map stands next to each of them
		var side: Vector3 = b.global_transform * Vector3(3.0, 0, -1.2)
		var foot: Vector3 = world.ground(side + Vector3.UP * 3.0, 9.0)
		var to: Vector3 = b.global_transform * Vector3(0.8, 0, -4.2)
		var z: Vector3 = Vector3(to.x - foot.x, 0, to.z - foot.z).normalized()
		var m: TrenchMap = TrenchMap.make(world, player, 1.30, true)
		world.add_child(m)
		m.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), foot + Vector3.UP * 1.22)
		world._group(m, foot + Vector3.UP, 40.0)
		maps.append(m)


func _bell(b: SeaBell, g: Vector3, look: Vector3, reach: float) -> void:
	var z: Vector3 = -Vector3(look.x - g.x, 0, look.z - g.z).normalized()
	var xf: Transform3D = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), g + Vector3.DOWN * 0.06)
	var n: Node3D = world.built("bell", xf, reach)
	n.add_child(b)
	b.global_transform = xf


func _process(dt: float) -> void:
	if player == null or not world.ready_to_play:
		return
	_t += dt
	if _open < 1.0 and Game.story["won"] and (_open > 0.0 or player.head_pos().distance_to(world.v3(data["hole"])) < 40.0):
		if _open == 0.0:
			Sfx.play("gate", world.v3(data["hole"]), 4.0, 0.0)
		_open = minf(1.0, _open + dt / 5.0)
		_show_lid()
