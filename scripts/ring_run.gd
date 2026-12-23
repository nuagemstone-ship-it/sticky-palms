class_name RingRun
extends Node3D
## The Ring Run: press the button at the dock and rings light up all the way round the trench. The clock starts at the first one.
## Take the submarine, a scooter, or your own arms.

const MANY: int = 18
const WIDE: float = 3.0               ## this close to the middle counts

var world: World
var player: Player
var on: bool = false
var next: int = 0
var time: float = 0.0
var length: float = 0.0
var spots: Array[Transform3D] = []
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _button: PushButton
var _board: Label3D
var _text: Label3D
var _was: Vector3 = Vector3.INF
var _idle: float = 0.0
var _spin: float = 0.0


func build(g: Vector3, look: Vector3) -> void:
	var z: Vector3 = Vector3(look.x - g.x, 0, look.z - g.z).normalized()
	var xf: Transform3D = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), g + Vector3.DOWN * 0.1)
	world.built("startpost", xf, 50.0)
	_board = MeshLib.text("", 0.135, Color(0.22, 0.12, 0.10))
	_board.outline_size = 0
	_board.line_spacing = -14.0
	_board.visibility_range_end = 24.0
	add_child(_board)
	_board.global_transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.76, 0.10))
	_button = PushButton.make(0.10, Color(0.30, 0.86, 0.45), "GO")
	add_child(_button)
	_button.global_transform = xf * Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, 1.12, 0.13))
	_button.pressed.connect(press)
	var t: Trench = world.trench
	var from: int = 0
	for i: int in t.path.size():
		if t.path[i].distance_to(g) < t.path[from].distance_to(g):
			from = i
	var n: int = t.path.size()
	for i: int in n:
		length += t.path[i].distance_to(t.path[(i + 1) % n])
	for i: int in MANY:
		var at: float = from + 1.5 + i * float(n - 1) / MANY
		var d: Vector3 = (t.along(at + 0.2) - t.along(at - 0.2)).normalized()
		spots.append(Transform3D(Basis.looking_at(d, Vector3.UP), t.along(at) + Vector3.UP * [0.0, 0.9, -0.7][i % 3]))
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = Models.get_mesh("ring")
	_mm.instance_count = 4      # the next one and the three after it
	_node = MultiMeshInstance3D.new()
	_node.multimesh = _mm
	_node.custom_aabb = AABB(Vector3(-110, -140, -130), Vector3(220, 80, 260))
	_node.visible = false
	world.add_child(_node)
	_text = MeshLib.text("", 0.55, Color(1.0, 0.90, 0.50))
	_text.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_text.visible = false
	world.add_child(_text)
	_write()


## Medal times: gold needs the submarine and a steady hand.
func gold() -> float:
	return length / 11.0 * 1.55


func silver() -> float:
	return length / 11.0 * 2.10


func best() -> float:
	return float((Game.story["deep"] as Dictionary).get("run", 0.0))


func _write() -> void:
	_board.text = "RING\nRUN" if best() <= 0.0 else "BEST\n%.1f" % best()


func press() -> void:
	if on:
		_stop()
		Sfx.play("no", _button.global_position, -4.0)
		return
	on = true
	next = 0
	time = 0.0
	_idle = 0.0
	_was = Vector3.INF
	_node.visible = true
	_text.visible = true
	_show()
	Sfx.play("discover", player.head_pos(), 0.0, 0.0)
	world.hunt.banner("RING RUN", "%d rings. The clock starts at the first one.\nGold: %d seconds" % [MANY, int(gold())], Vector3.INF, 5.0)


func _stop() -> void:
	on = false
	_node.visible = false
	_text.visible = false


func goal() -> Vector3:
	return spots[mini(next, MANY - 1)].origin


func _show() -> void:
	for i: int in 4:
		var k: int = next + i
		_mm.set_instance_transform(i, spots[k] if k < MANY else Transform3D(Basis.from_scale(Vector3.ONE * 0.001), spots[MANY - 1].origin))
		_mm.set_instance_color(i, [Color(1.0, 0.78, 0.20), Color(0.24, 0.92, 0.84), Color(0.20, 0.60, 0.80), Color(0.18, 0.38, 0.62)][i])
	_text.global_position = goal() + Vector3.UP * 2.75


func _process(dt: float) -> void:
	if player == null or not on:
		return
	if next > 0:
		time += dt
	_idle += dt
	_spin += dt
	_text.text = "%d / %d" % [next + 1, MANY] if next == 0 else "%.1f" % time
	_mm.set_instance_transform(0, spots[next] * Transform3D(Basis(Vector3.BACK, _spin * 0.9) * Basis.from_scale(Vector3.ONE * (1.0 + 0.03 * sin(_spin * 6.0))), Vector3.ZERO))
	var p: Vector3 = player.head_pos()
	if _was == Vector3.INF or _was.distance_to(p) > 6.0:
		_was = p
	var l0: Vector3 = spots[next].affine_inverse() * _was
	var l1: Vector3 = spots[next].affine_inverse() * p
	_was = p
	if l0.z * l1.z <= 0.0 and absf(l0.z - l1.z) > 1e-6:
		var at: Vector3 = l0.lerp(l1, absf(l0.z) / absf(l0.z - l1.z))
		if Vector2(at.x, at.y).length() < WIDE:
			_through()
			return
	if _idle > 100.0:
		_stop()
		world.hunt.banner("RING RUN OVER", "press GO at the dock to try again", Vector3.INF, 4.0)


func _through() -> void:
	_idle = 0.0
	var c: Vector3 = goal()
	Sfx.play("ok", player.head_pos(), 0.0, 0.0, 0.75 + 0.045 * next)
	for i: int in 12:
		var a: float = i * TAU / 12.0
		MeshLib.burst(world, c + spots[next].basis * Vector3(cos(a), sin(a), 0) * 2.0, spots[next].basis * Vector3(cos(a), sin(a), 0), 2, Color(1.0, 0.86, 0.36), 0.07, 2.4, -0.2, 1.0)
	for p: Paw in player.paws:
		p.buzz(0.7, 0.08)
	next += 1
	if next < MANY:
		_show()
		return
	_stop()
	var medal: int = 2 if time <= gold() else (1 if time <= silver() else 0)
	var old: float = best()
	var had: int = int((Game.story["deep"] as Dictionary).get("medal", -1))
	var pay: int = 0
	for m: int in range(had + 1, medal + 1):      # every medal pays once
		pay += [400, 800, 1600][m]
	Game.story["deep"]["medal"] = maxi(had, medal)
	if old <= 0.0 or time < old:
		Game.story["deep"]["run"] = snappedf(time, 0.1)
	Game.coins += pay
	_write()
	world.trench.finished("run", "%.1f SECONDS" % time, ["Bronze medal", "Silver medal", "GOLD MEDAL"][medal] + ("   +%d coins" % pay if pay > 0 else ("   new record!" if old > 0.0 and time < old else "   best: %.1f" % best())), Vector3.INF)
