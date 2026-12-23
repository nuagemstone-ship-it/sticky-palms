class_name Screens
extends RefCounted
## The touch screens in the hideout. The pictures on them are drawn by tools/screens.py; numbers and buttons are added here.

const CORAL: Color = Color(1.0, 0.42, 0.34)
const CYAN: Color = Color(0.26, 0.83, 1.0)
const INK: Color = Color(0.95, 0.965, 0.98)
const GREY: Color = Color(0.58, 0.63, 0.71)
const OFF: Color = Color(0.165, 0.21, 0.275)
const FRONT: float = 0.0205   ## where the picture is, in front of the screen's middle


static func box_on(body: Node3D, size: Vector3, p: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = p
	body.add_child(cs)


static func solid(parent: Node3D, size: Vector3, p: Vector3, turn: float = 0.0) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	box_on(sb, size, Vector3.ZERO)
	sb.position = p
	sb.rotation.y = turn
	parent.add_child(sb)
	return sb


## A flat screen on a wall. Its middle is at the origin, it faces +Z.
static func screen(model: String, picture: String, w: float, h: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(Models.node(model))
	solid(root, Vector3(w + 0.03, h + 0.03, 0.05), Vector3(0, 0, -0.005))
	var q: MeshInstance3D = MeshInstance3D.new()
	var m: QuadMesh = QuadMesh.new()
	m.size = Vector2(w, h)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = load("res://city/screen_%s.res" % picture)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.material = mat
	q.mesh = m
	q.position.z = FRONT
	root.add_child(q)
	return root


## A dark panel without a picture, for a few words and buttons.
static func plain(w: float, h: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(MeshLib.new().gloss(0.4).box(MeshLib.at(Vector3(0, 0, 0.010)), Vector3(w + 0.05, h + 0.05, 0.030), Color(0.05, 0.055, 0.07)).node())
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(w, h)
	mi.mesh = q
	mi.material_override = Watch.flat_mat(Color(0.045, 0.062, 0.088))
	mi.position.z = 0.0262
	root.add_child(mi)
	return root


## Calls f now and whenever something about you changes, for as long as this screen exists.
static func _listen(root: Node, f: Callable) -> void:
	Game.changed.connect(f)
	root.tree_exiting.connect(func() -> void: Game.changed.disconnect(f))
	f.call()


static func say(f: Node3D, s: String, size: float, p: Vector3, c: Color = INK, weight: int = 700) -> Label3D:
	var l: Label3D = Fonts.label(s, size, c, weight)
	l.position = p
	f.add_child(l)
	return l


## How to move, climb and carry, how to open the map, and what the stars mean.
static func help() -> Node3D:
	return screen("screen_big", "help", 1.60, 0.90)


## Your size, speed, jump, gravity and turning, five steps each. The middle one feels like real life. Locked while you have stars.
static func tuning() -> Node3D:
	var root: Node3D = screen("screen_mid", "move", 1.50, 0.84)
	var keys: Array[String] = ["size", "speed", "jump", "gravity", "turn"]
	for i: int in 5:
		var key: String = keys[i]
		var mid: Vector3 = Vector3(-0.562 + 0.278 * i, 0.0, FRONT)
		if key == "turn":
			var two: Array[PushButton] = []
			for s: int in 2:
				var b: PushButton = PushButton.make_touch(0.22, 0.145, OFF, ["Snap", "Smooth"][s], 0.050)
				b.position = mid + Vector3(0, -0.045 - 0.175 * s, 0)
				b.name = "Turn_%d" % s
				root.add_child(b)
				two.append(b)
				b.pressed.connect(func() -> void: Game.set_turning(s == 1))
			var show_turn: Callable = func() -> void:
				for s: int in 2:
					two[s].tint((GREY if Game.wanted() else CORAL) if (Game.t("turn") > 0.5) == (s == 1) else OFF)
			_listen(root, show_turn)
			continue
		var bars: Array[PushButton] = []
		for s: int in 5:
			var h: float = 0.10 + 0.058 * s
			var b: PushButton = PushButton.make_touch(0.038, h, OFF, "", 0.05)
			b.position = mid + Vector3(-0.094 + 0.047 * s, -0.310 + h * 0.5, 0)
			b.name = "Feel_%s_%d" % [key, s]
			root.add_child(b)
			bars.append(b)
			b.pressed.connect(func() -> void: Game.set_feel(key, s))
		var show_bars: Callable = func() -> void:
			var now: int = Game.feel(key)
			for s: int in 5:
				bars[s].tint((GREY if Game.wanted() else CORAL) if s <= now else (Color(0.30, 0.38, 0.50) if s == 2 else OFF))
		_listen(root, show_bars)
	var lock: Label3D = say(root, "", 0.028, Vector3(0.68, 0.300, FRONT + 0.001), CORAL)
	lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_lock: Callable = func() -> void: lock.text = "locked while you have stars" if Game.wanted() else ""
	_listen(root, show_lock)
	return root


## The number to tell Claude: pictures per second, now and at its worst in the last minute.
static func fps(main: Node) -> Node3D:
	var root: Node3D = screen("screen_small", "fps", 0.72, 0.42)
	var now: Label3D = say(root, "--", 0.150, Vector3(-0.17, -0.005, FRONT + 0.001))
	var low: Label3D = say(root, "--", 0.150, Vector3(0.17, -0.005, FRONT + 0.001), CYAN)
	var hz: Label3D = say(root, "", 0.030, Vector3(0, -0.175, FRONT + 0.001), GREY, 500)
	var tick: Timer = Timer.new()
	tick.wait_time = 0.5
	tick.autostart = true
	root.add_child(tick)
	tick.timeout.connect(func() -> void:
		if main == null or not root.is_visible_in_tree():
			return
		now.text = str(roundi(main.get("fps_now")))
		low.text = str(roundi(main.get("fps_low"))) if float(main.get("fps_low")) < 900.0 else "--"
		hz.text = "your screen runs at %d Hz" % int(main.call("screen_rate")))
	return root
