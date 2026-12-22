class_name WristMap
extends Node3D
## The map over your wrist. Tap your watch with a finger of the other hand: a small see-through model of the real city floats above it.
## It closes when you tap the watch again, lower your arm, or use that hand to run or climb. The game goes on while it is open.
## The model is made once, from the city's own plan. It lies the way the city lies, so left on the map is left in the street.

const WIDE: float = 0.30                      ## metres, from the west to the east of the city
const SIZE: float = WIDE / 254.0              ## how small everything is
const TALL: float = 1.35                      ## houses are drawn a bit taller, so they are easier to tell apart
const MID: Vector2 = Vector2(-0.5, -6.0)      ## the middle of the map, in the city
const HALF: Vector2 = Vector2(127.0, 108.0)
const SIGNS: Dictionary = {"hideout": 0, "corner": 1, "gas": 2, "jewels": 3, "guns": 4, "clothes": 5, "bank": 6, "police": 7}
const CAR: int = 8
const BAG: int = 9
const PIN: int = 10
const COP: int = 11
const MANY: int = 24                          ## the most signs at once
const QUIET: float = 0.50                     ## both hands must have been in the air this long, so running never opens it

var open: bool = false
var goal: Vector3 = Vector3.INF               ## where you want to go
var path: PackedVector2Array = PackedVector2Array()
var player: Player
var city: City
var streets: Streets
var _grow: float = 0.0
var _model: MeshInstance3D
var _mat: ShaderMaterial
var _me: MeshInstance3D
var _line: MeshInstance3D
var _signs: MultiMeshInstance3D
var _zones: MultiMeshInstance3D
var _air: float = 0.0                         # seconds since a hand touched something
var _low: float = 0.0
var _cool: float = 0.0
var _was_out: bool = true
var _over: float = 1.0                        # how high the finger was over the map
var _from: Vector3 = Vector3.INF
var _place: Dictionary = {}


static func make(p: Player, c: City) -> WristMap:
	var m: WristMap = WristMap.new()
	m.player = p
	m.city = c
	return m


func _ready() -> void:
	top_level = true
	visible = false
	process_priority = 20   # after the hands
	streets = Streets.new(city.data["ax"], city.data["sz"])
	for d: Dictionary in city.data["doors"]:
		_place[d["at"]] = city.v3(d["p"])
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/holo.gdshader")
	_mat.render_priority = 1
	_model = MeshInstance3D.new()
	_model.mesh = _city_model()
	_model.material_override = _mat
	add_child(_model)
	_me = MeshInstance3D.new()
	_me.mesh = _arrow(0.0135)
	_me.material_override = _plain(Color(1.0, 0.46, 0.10), 4)
	add_child(_me)
	_line = MeshInstance3D.new()
	_line.material_override = _plain(Color(1.0, 0.86, 0.16), 3)
	add_child(_line)
	_zones = _many(_disc(), _zone_mat(), 8)
	var im: ShaderMaterial = ShaderMaterial.new()
	im.shader = load("res://scripts/icon.gdshader")
	im.set_shader_parameter("art", load("res://city/screen_icons.res"))
	im.render_priority = 5
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE
	_signs = _many(q, im, MANY)


func _many(m: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-0.3, -0.1, -0.3), Vector3(0.6, 0.4, 0.6))
	add_child(mi)
	return mi


static func _plain(c: Color, order: int) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.render_priority = order
	return m


static func _zone_mat() -> StandardMaterial3D:
	var m: StandardMaterial3D = _plain(Color(1.0, 0.10, 0.12, 0.42), 2)
	return m


# --- places in the city and on the map -------------------------------------------

static func to_map(p: Vector3, high: float = 0.0) -> Vector3:
	return Vector3((p.x - MID.x) * SIZE, high, (p.z - MID.y) * SIZE)


static func to_city(m: Vector3) -> Vector3:
	return Vector3(m.x / SIZE + MID.x, 0.0, m.z / SIZE + MID.y)


## The whole city as one simple model: a dark plate, bright streets, glowing blocks with bright edges.
func _city_model() -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var lv: PackedVector3Array = PackedVector3Array()
	var lc: PackedColorArray = PackedColorArray()
	var quad: Callable = func(a: Vector3, b: Vector3, d: Vector3, e: Vector3, k: Color) -> void:
		for q: Vector3 in [a, b, d, a, d, e]:
			v.append(q)
			c.append(k)
	var flat: Callable = func(x0: float, z0: float, x1: float, z1: float, y: float, k: Color) -> void:
		var a: Vector3 = to_map(Vector3(x0, 0, z0), y)
		var b: Vector3 = to_map(Vector3(x1, 0, z1), y)
		quad.call(Vector3(a.x, y, a.z), Vector3(b.x, y, a.z), Vector3(b.x, y, b.z), Vector3(a.x, y, b.z), k)
	var l: Array = city.data["land"]
	# the plate, seen from both sides
	var sea: Color = Color(0.02, 0.10, 0.20, 0.86)
	flat.call(MID.x - HALF.x, MID.y - HALF.y, MID.x + HALF.x, MID.y + HALF.y, -0.0012, sea)
	var lo: Vector3 = to_map(Vector3(MID.x - HALF.x, 0, MID.y - HALF.y), -0.0014)
	var hi: Vector3 = to_map(Vector3(MID.x + HALF.x, 0, MID.y + HALF.y), -0.0014)
	quad.call(Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), sea)
	flat.call(l[0], l[1], l[2], l[3], 0.0, Color(0.03, 0.07, 0.13, 0.92))
	flat.call(l[0], l[3], l[2], float(l[3]) + 21.0, 0.0, Color(0.42, 0.36, 0.20, 0.90))   # the beach
	for g: Array in city.data["grass"]:
		flat.call(g[0], g[1], g[2], g[3], 0.0003, Color(0.10, 0.34, 0.18, 0.92))
	var road: Color = Color(0.62, 0.92, 1.0, 0.95)
	for x: float in city.data["ax"]:
		flat.call(x - 1.5, float(city.data["sz"][0]) - 1.5, x + 1.5, float(city.data["sz"][-1]) + 1.5, 0.0007, road)
	for z: float in city.data["sz"]:
		flat.call(float(city.data["ax"][0]) - 1.5, z - 1.5, float(city.data["ax"][-1]) + 1.5, z + 1.5, 0.0007, road)
	flat.call(41.6, 53.0, 46.4, 98.0, 0.0005, Color(0.60, 0.42, 0.24, 0.95))   # the pier
	var special: Dictionary = {}
	for n: String in SIGNS.keys():
		special[n] = _place.get(n, Vector3.INF)
	for b: Array in city.data["nav"]:
		var h: float = maxf(float(b[4]), 1.2)
		if float(b[2]) - float(b[0]) < 3.5 or float(b[4]) <= 0.0:
			continue
		var k: Color = Color(0.16, 0.62, 0.95, 0.70)
		for n: String in special.keys():
			var s: Vector3 = special[n]
			if s.x > float(b[0]) - 0.6 and s.x < float(b[2]) + 0.6 and s.z > float(b[1]) - 0.6 and s.z < float(b[3]) + 0.6:
				k = {"hideout": Color(1.0, 0.35, 0.62, 0.85), "police": Color(0.20, 0.42, 1.0, 0.90), "bank": Color(1.0, 0.76, 0.20, 0.88)}.get(n, Color(0.30, 0.95, 0.62, 0.85))
		var a: Vector3 = to_map(Vector3(b[0], 0, b[1]), 0.001)
		var e: Vector3 = to_map(Vector3(b[2], 0, b[3]), h * SIZE * TALL)
		var p: Array[Vector3] = [Vector3(a.x, a.y, e.z), Vector3(e.x, a.y, e.z), Vector3(e.x, a.y, a.z), Vector3(a.x, a.y, a.z)]
		var t: Array[Vector3] = []
		for q: Vector3 in p:
			t.append(Vector3(q.x, e.y, q.z))
		for i: int in 4:   # walls, clockwise from outside
			var j: int = (i + 1) % 4
			quad.call(p[i], t[i], t[j], p[j], k.darkened(0.18 + 0.14 * (i % 2)))
			for w: Vector3 in [t[i], t[j], p[i], t[i]]:
				lv.append(w)
				lc.append(Color(minf(k.r + 0.55, 1.0), minf(k.g + 0.45, 1.0), minf(k.b + 0.35, 1.0), 1.0))
		quad.call(t[3], t[2], t[1], t[0], k)
	var m: ArrayMesh = ArrayMesh.new()
	for s: int in 2:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v if s == 0 else lv
		arr[Mesh.ARRAY_COLOR] = c if s == 0 else lc
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES if s == 0 else Mesh.PRIMITIVE_LINES, arr)
	return m


## A fat arrow lying flat, pointing north (-Z).
static func _arrow(r: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(0, 0, -1.0), Vector3(0.72, 0, 0.80), Vector3(0, 0, 0.38), Vector3(0, 0, -1.0), Vector3(0, 0, 0.38), Vector3(-0.72, 0, 0.80)]:
		st.add_vertex(p * r)
	return st.commit()


static func _disc() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 28:
		var a: float = TAU * i / 28.0
		var b: float = TAU * (i + 1) / 28.0
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b)), Vector3(cos(a), 0, sin(a)) * 0.90, Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b)), Vector3(cos(a), 0, sin(a)) * 0.90, Vector3(cos(b), 0, sin(b)), Vector3(cos(b), 0, sin(b)) * 0.90]:
			st.add_vertex(p)
	return st.commit()


# --- opening and closing ---------------------------------------------------------

## How the left controller is held when you read your watch: arm across your chest, palm down, the watch towards your eyes.
## at = where the watch is, seen from your eyes. For the tests and pictures.
static func reading_pose(at: Vector3) -> Transform3D:
	var mine: Basis = Basis(HandModel.FWD.normalized(), -HandModel.SIDE.normalized(), Vector3(-1, 0, 0))
	var seen: Basis = Basis(Vector3(1, 0, 0), Vector3(0, 0.8, -0.6), Vector3(0, 0.6, 0.8))
	var b: Basis = (seen * mine.transposed()).orthonormalized()
	var d: Array = Models.json("watch")["at"]
	return Transform3D(b, (at - b * Vector3(float(d[0]), float(d[1]), float(d[2]))) * Game.m)


func _wrist() -> Transform3D:
	return player.hands[0].watch.global_transform


func finger() -> Vector3:
	return player.hands[1].fingertip()


func set_open(on: bool) -> void:
	if on == open:
		return
	open = on
	_low = 0.0
	_over = -1.0
	Sfx.play("click", _wrist().origin, -4.0 if on else -9.0)
	player.hands[0].buzz(0.35, 0.03)
	player.hands[1].buzz(0.35, 0.03)
	if on:
		visible = true
		_hover(1.0)


## Only a real tap counts: your wrist held up in front of you, both hands in the air for a moment, and a finger that comes from outside.
func _tapped(dt: float) -> bool:
	_cool -= dt
	for h: Hand in player.hands:
		if h.state != Hand.FREE:
			_air = 0.0
	_air += dt
	var w: Transform3D = _wrist()
	var at: Vector3 = w.affine_inverse() * finger()
	var on: bool = absf(at.x) < 0.034 and absf(at.y) < 0.038 and at.z < 0.020 and at.z > -0.050
	var hit: bool = on and _was_out and _cool <= 0.0
	_was_out = _was_out and not on or at.length() > 0.055
	if not hit or _air < QUIET:
		return false
	var head: Vector3 = player.head_pos()
	if not open and (w.basis.z.normalized().dot((head - w.origin).normalized()) < 0.30 or w.origin.y < head.y - 0.46 * Game.m):
		return false
	_cool = 0.45
	return true


func _physics_process(dt: float) -> void:
	if player.hands.is_empty() or player.hands[0].watch == null:
		return
	if _tapped(dt):
		set_open(not open)
	if open:
		var w: Transform3D = _wrist()
		_low = _low + dt if w.origin.y < player.head_pos().y - 0.50 * Game.m or w.basis.z.normalized().dot((player.head_pos() - w.origin).normalized()) < -0.25 else 0.0
		if player.hands[0].state != Hand.FREE or player.hands[0].gear != null or _low > 0.35:
			set_open(false)
		else:
			_touch()
	_guide()


## A finger that comes down on the map picks the place you want to go to.
func _touch() -> void:
	var m: Vector3 = global_transform.affine_inverse() * finger()
	var inside: bool = absf(m.x) < HALF.x * SIZE and absf(m.z) < HALF.y * SIZE
	if inside and _over > 0.030 and m.y < 0.012 and m.y > -0.03 and _grow > 0.9:
		choose(to_city(m))
		_over = 0.0
	elif not inside or m.y > 0.030:
		_over = 1.0 if m.y > 0.0 else -1.0


## Sets the place to go to. Close to a sign it takes that place; the same place once more clears it.
func choose(p: Vector3) -> void:
	var best: float = 13.0
	var at: Vector2 = Vector2(p.x, p.z)
	for n: String in _place.keys():
		var d: float = at.distance_to(Vector2((_place[n] as Vector3).x, (_place[n] as Vector3).z))
		if d < best:
			best = d
			p = _place[n]
	if goal != Vector3.INF and Vector2(goal.x, goal.z).distance_to(Vector2(p.x, p.z)) < 11.0:
		clear()
	else:
		goal = p
		_from = Vector3.INF
	player.hands[1].buzz(0.5, 0.04)
	Sfx.play("click", finger(), -5.0)


func clear() -> void:
	goal = Vector3.INF
	path = PackedVector2Array()
	_line.mesh = null
	player.hands[0].watch.point(Vector3.ZERO, 0.0)


## Keeps the way up to date and turns the small arrow on the watch.
func _guide() -> void:
	if goal == Vector3.INF:
		return
	var h: Vector3 = player.head_pos()
	if Vector2(h.x, h.z).distance_to(Vector2(goal.x, goal.z)) < 5.0:
		clear()
		player.hands[0].buzz(0.8, 0.15)
		Sfx.play("coin", _wrist().origin, -8.0)
		return
	if _from == Vector3.INF or h.distance_to(_from) > 4.0:
		_from = h
		path = streets.way(h, goal)
		_line.mesh = _ribbon()
	var next: Vector2 = path[-1]
	for p: Vector2 in path.slice(1):
		if p.distance_to(Vector2(h.x, h.z)) > 5.0:
			next = p
			break
	player.hands[0].watch.point(Vector3(next.x - h.x, 0, next.y - h.z), Streets.long(path))


func _ribbon() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in path.size() - 1:
		var a: Vector3 = to_map(Vector3(path[i].x, 0, path[i].y), 0.0022)
		var b: Vector3 = to_map(Vector3(path[i + 1].x, 0, path[i + 1].y), 0.0022)
		if a.distance_to(b) < 0.0002:
			continue
		var f: Vector3 = (b - a).normalized() * 0.0021
		var s: Vector3 = Vector3(-f.z, 0, f.x)
		for p: Vector3 in [a - f - s, a - f + s, b + f + s, a - f - s, b + f + s, b + f - s]:
			st.add_vertex(p)
	return st.commit()


# --- showing it ------------------------------------------------------------------

## Floats over the watch, lies the way the city lies, and leans towards your eyes.
func _hover(k: float) -> void:
	var w: Vector3 = _wrist().origin
	var head: Vector3 = player.head_pos()
	var away: Vector3 = (w - head) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.05 else -player.cam.global_basis.z
	var at: Vector3 = w + (Vector3.UP * 0.135 + away * 0.07) * Game.m
	var to_eye: Vector3 = (head - at).normalized()
	var axis: Vector3 = Vector3.UP.cross(to_eye)
	var lean: Basis = Basis(axis.normalized(), minf(Vector3.UP.angle_to(to_eye) * 0.62, 0.85)) if axis.length() > 0.01 else Basis.IDENTITY
	global_transform = Transform3D(Basis(global_basis.orthonormalized().get_rotation_quaternion().slerp(lean.get_rotation_quaternion(), k)).scaled(Vector3.ONE * Game.m), global_position.lerp(at, k))


func _process(dt: float) -> void:
	if player.hands.is_empty():
		return
	_grow = move_toward(_grow, 1.0 if open else 0.0, dt * 5.0)
	visible = _grow > 0.0
	if not visible:
		return
	_hover(1.0 - exp(-18.0 * dt))
	_mat.set_shader_parameter("grow", 1.0 - pow(1.0 - _grow, 3.0))
	var head: Vector3 = player.head_pos()
	var f: Vector3 = -player.cam.global_basis.z
	if absf(f.y) > 0.94:   # looking straight down: the top of your head points forward
		f = player.cam.global_basis.y * -signf(f.y)
	_me.position = to_map(head, 0.0060 + maxf(0.0, head.y) * SIZE * TALL)
	_me.rotation = Vector3(0, atan2(-f.x, -f.z), 0)
	_me.scale = Vector3.ONE * (1.0 + 0.10 * sin(Time.get_ticks_msec() * 0.006)) * maxf(_grow, 0.01)
	_line.visible = _grow > 0.8 and goal != Vector3.INF
	_draw_zones()
	_draw_signs()


## Red where the cops are searching, and where it is still too hot to show your face.
func _draw_zones() -> void:
	var mm: MultiMesh = _zones.multimesh
	var n: int = mini(Game.zones.size(), mm.instance_count)
	for i: int in n:
		var z: Dictionary = Game.zones[i]
		var r: float = float(z["r"]) * SIZE * _grow
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1, r)), to_map(z["at"], 0.0016 + 0.0002 * i)))
	mm.visible_instance_count = n


func _draw_signs() -> void:
	var mm: MultiMesh = _signs.multimesh
	var n: int = 0
	var eye: Basis = global_basis.orthonormalized().inverse() * player.cam.global_basis
	var put: Callable = func(p: Vector3, which: int, high: float, size: float, k: int) -> int:
		if k >= mm.instance_count:
			return k
		mm.set_instance_transform(k, Transform3D(eye.scaled(Vector3.ONE * size * maxf(_grow, 0.01)), to_map(p, high)))
		mm.set_instance_custom_data(k, Color(which % 4, which / 4, smoothstep(0.5, 1.0, _grow), 0))
		return k + 1
	for w: String in SIGNS.keys():
		if _place.has(w):
			n = put.call(_place[w], SIGNS[w], 0.021, 0.0205, n)
	for g: Node in get_tree().get_nodes_in_group("gear"):
		if g is Gear and (g as Gear).kind == "bag" and (g as Gear).state == Gear.LOOSE:
			n = put.call((g as Gear).global_position, BAG, 0.013, 0.0185, n)
	if Game.car != null and is_instance_valid(Game.car):
		n = put.call(Game.car.global_position, CAR, 0.013, 0.0185, n)
	for p: Vector3 in Game.spotted:
		n = put.call(p, COP, 0.011, 0.0150, n)
	if goal != Vector3.INF:
		n = put.call(goal, PIN, 0.034, 0.0230, n)
	mm.visible_instance_count = n
