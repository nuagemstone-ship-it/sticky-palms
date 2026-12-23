class_name Fx
extends Node3D
## Chips, dust, smoke, tracers, flashes of light and the soft shadows. Each kind is drawn in one go.

const BITS: int = 220
const SMOKES: int = 70
const STREAKS: int = 24
const BLOBS: int = 150

signal shocked(at: Vector3, strong: float)

static var me: Fx

var _bits: Array[Dictionary] = []
var _smoke: Array[Dictionary] = []
var _streak: Array[Dictionary] = []
var _bit_mm: MultiMesh
var _smoke_mm: MultiMesh
var _streak_mm: MultiMesh
var _blob_mm: MultiMesh
var _flash: Vector4 = Vector4.ZERO
var _flash_sent: bool = false
var _turn: int = 0
var _ground: Dictionary = {}


var _holes_mm: MultiMesh
var _hole_n: int = 0
var _cases: Array[RigidBody3D] = []
var _case_n: int = 0
var _nails: Array = []


func _init() -> void:
	me = self


## A crooked splinter: three edges and two uneven points.
static func _splinter() -> ArrayMesh:
	var ring: Array[Vector3] = [Vector3(-0.42, -0.10, 0.18), Vector3(0.40, -0.18, 0.05), Vector3(0.06, 0.34, -0.20)]
	var ends: Array[Vector3] = [Vector3(0.16, 0.05, 1.05), Vector3(-0.22, -0.06, -0.62)]
	var v: PackedVector3Array = []
	var n: PackedVector3Array = []
	for e: int in 2:
		for i: int in 3:
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % 3]
			var up: Vector3 = (b - a).cross(ends[e] - a).normalized()
			if up.dot(a + b + ends[e]) < 0.0:
				up = -up
			var clockwise: bool = (b - a).cross(ends[e] - a).dot(up) < 0.0
			v.append_array([a, b, ends[e]] if clockwise else [b, a, ends[e]])
			n.append_array([up, up, up])
	var l: Array = []
	l.resize(Mesh.ARRAY_MAX)
	l[Mesh.ARRAY_VERTEX] = v
	l[Mesh.ARRAY_NORMAL] = n
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l)
	return m


func _ready() -> void:
	_bit_mm = _make(_splinter(), BITS, "bit")
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(2, 2)
	_smoke_mm = _make(q, SMOKES, "smoke")
	var beam: PlaneMesh = PlaneMesh.new()
	beam.size = Vector2(1, 1)
	_streak_mm = _make(beam, STREAKS, "streak")
	var flat: PlaneMesh = PlaneMesh.new()
	flat.size = Vector2(2, 2)
	_blob_mm = _make(flat, BLOBS, "blob")
	_holes_mm = _make(flat, 90, "hole")
	for i: int in 16:
		var r: RigidBody3D = RigidBody3D.new()
		r.collision_layer = 0
		r.collision_mask = 1
		r.mass = 0.03
		r.angular_damp = 0.8
		var cs: CollisionShape3D = CollisionShape3D.new()
		var c: CylinderShape3D = CylinderShape3D.new()
		c.radius = 0.008
		c.height = 0.03
		cs.shape = c
		cs.rotation.x = PI / 2.0
		r.add_child(cs)
		var m: MeshInstance3D = Mat.node("casing")
		m.name = "m"
		r.add_child(m)
		r.visible = false
		r.freeze = true
		add_child(r)
		_cases.append(r)


func _make(mesh: Mesh, n: int, shader: String) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-90, -60, -90), Vector3(180, 150, 180))
	var i: MultiMeshInstance3D = MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = Mat.fresh(shader) if not shader in ["streak", "blob", "hole"] else ShaderMaterial.new()
	if shader in ["streak", "blob", "hole"]:
		(i.material_override as ShaderMaterial).shader = load("res://shaders/%s.gdshader" % shader)
		(i.material_override as ShaderMaterial).render_priority = 1 if shader == "streak" else (-1 if shader == "blob" else -2)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return mm


## Small solid chips that fly and fall. glow > 0: sparks.
static func puff(at: Vector3, dir: Vector3, n: int, color: Color, size: float, speed: float, glow: float = 0.0, life: float = 0.7) -> void:
	if me == null:
		return
	for i: int in ceili(n * Pace.bits):
		if me._bits.size() >= BITS:
			me._bits.pop_front()
		var v: Vector3 = (dir.normalized() * randf_range(0.4, 1.1) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * 0.65) * speed
		me._bits.append({"p": at, "v": v, "t": life * randf_range(0.6, 1.2), "l": life, "s": size * randf_range(0.5, 1.4), "c": color, "g": glow,
			"b": Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), "w": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(4, 16)})


static func smoke(at: Vector3, vel: Vector3, size: float, color: Color, life: float, grow: float = 2.5) -> void:
	if me == null:
		return
	if me._smoke.size() >= SMOKES:
		me._smoke.pop_front()
	me._smoke.append({"p": at, "v": vel, "t": life, "l": life, "s": size, "c": color, "g": grow})


static func dust(at: Vector3, big: float) -> void:
	for i: int in 5:
		var a: float = TAU * (i + randf()) / 5.0
		smoke(at + Vector3(cos(a), 0, sin(a)) * 0.12 * big, Vector3(cos(a) * 0.9, 0.35, sin(a) * 0.9) * big, 0.13 * big, Color(0.80, 0.66, 0.56, 0.38), 0.9, 2.4)


static func tracer(a: Vector3, b: Vector3) -> void:
	if me == null or a.distance_to(b) < 1.0:
		return
	if me._streak.size() >= STREAKS:
		me._streak.pop_front()
	me._streak.append({"a": a, "b": b, "t": 0.0, "d": a.distance_to(b)})


static func flash(at: Vector3, strong: float) -> void:
	if me != null and strong > me._flash.w * 0.6:
		me._flash = Vector4(at.x, at.y, at.z, strong)


static func casing(at: Vector3, v: Vector3, model: String) -> void:
	if me == null:
		return
	var r: RigidBody3D = me._cases[me._case_n]
	me._case_n = (me._case_n + 1) % me._cases.size()
	(r.get_node("m") as MeshInstance3D).mesh = Mat.model(model)
	r.visible = true
	r.freeze = false
	r.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf() * TAU, randf())), at)
	r.linear_velocity = v
	r.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 24.0
	me.get_tree().create_timer(0.42).timeout.connect(func() -> void: Sfx.play("casing", r.global_position, -9.0, 0.12, 0.7 if model == "shell" else 1.0))


static func bullet_hole(at: Vector3, n: Vector3, size: float) -> void:
	if me == null:
		return
	var x: Vector3 = n.cross(Vector3(0.31, 0.22, 0.92)).normalized()
	me._holes_mm.set_instance_transform(me._hole_n, Transform3D(Basis(x * size * 2.4, n, x.cross(n) * size * 2.4), at + n * 0.004))
	me._holes_mm.set_instance_custom_data(me._hole_n, Color(randf(), 0, 0, 1))
	me._hole_n = (me._hole_n + 1) % 90
	me._holes_mm.visible_instance_count = maxi(me._holes_mm.visible_instance_count, me._hole_n if me._hole_n > 0 else 90)


## A nail you can see, stuck in whatever it hit.
static func stick_nail(on: Node3D, at: Vector3, dir: Vector3) -> void:
	if me == null or on == null:
		return
	var m: MeshInstance3D = Mat.node("nail")
	on.add_child(m)
	m.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT), at - dir * 0.018)
	me._nails.append(m)
	if me._nails.size() > 40:
		var o: Variant = me._nails.pop_front()
		if is_instance_valid(o) and o is Node:
			(o as Node).queue_free()


static func keep_nail(h: Hold) -> void:
	me._nails.append(h)


static func clear_nails() -> void:
	for o: Variant in me._nails:
		if not is_instance_valid(o):
			continue
		if o is Hold:
			(o as Hold).let_go()
		else:
			(o as Node).queue_free()
	me._nails.clear()


## Hands close to something violent feel it.
static func shock(at: Vector3, strong: float) -> void:
	if me != null:
		me.shocked.emit(at, strong)


static func boom(at: Vector3, big: float) -> void:
	flash(at + Vector3.UP * 0.4, 14.0 * big)
	puff(at, Vector3.UP, 26, Color(1.0, 0.62, 0.22), 0.035 * big, 7.0 * big, 1.0, 0.55)
	puff(at, Vector3.UP, 16, Color(0.30, 0.27, 0.30), 0.05 * big, 5.5 * big, 0.0, 1.1)
	for i: int in 9:
		var d: Vector3 = Vector3(randf_range(-1, 1), randf_range(0.1, 1.2), randf_range(-1, 1))
		smoke(at + d * 0.25 * big, d * 2.2 * big, 0.34 * big, Color(1.0, 0.66, 0.34, 0.85) if i < 4 else Color(0.32, 0.29, 0.33, 0.70), 0.35 if i < 4 else 1.7, 2.4)


func _process(dt: float) -> void:
	var n: int = 0
	for i: int in range(_bits.size() - 1, -1, -1):
		var b: Dictionary = _bits[i]
		b["t"] -= dt
		if b["t"] <= 0.0:
			_bits.remove_at(i)
			continue
		b["v"] += Vector3.DOWN * 9.0 * dt
		b["p"] += b["v"] * dt
		b["b"] = Basis(b["w"].normalized(), b["w"].length() * dt) * b["b"]
		var s: float = b["s"] * minf(1.0, b["t"] / b["l"] * 3.0)
		_bit_mm.set_instance_transform(n, Transform3D(b["b"].scaled(Vector3.ONE * s), b["p"]))
		_bit_mm.set_instance_custom_data(n, Color(b["c"].r, b["c"].g, b["c"].b, b["g"]))
		n += 1
	_bit_mm.visible_instance_count = n
	n = 0
	for i: int in range(_smoke.size() - 1, -1, -1):
		var b: Dictionary = _smoke[i]
		b["t"] -= dt
		if b["t"] <= 0.0:
			_smoke.remove_at(i)
			continue
		b["v"] *= exp(-2.6 * dt)
		b["p"] += (b["v"] + Vector3.UP * 0.12) * dt
		var k: float = 1.0 - b["t"] / b["l"]
		var s2: float = b["s"] * (1.0 + (b["g"] - 1.0) * sqrt(k))
		_smoke_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * s2), b["p"]))
		_smoke_mm.set_instance_custom_data(n, Color(b["c"].r, b["c"].g, b["c"].b, b["c"].a * (1.0 - k) * minf(1.0, k * 12.0 + 0.4)))
		n += 1
	_smoke_mm.visible_instance_count = n
	n = 0
	for i: int in range(_streak.size() - 1, -1, -1):
		var b: Dictionary = _streak[i]
		b["t"] += dt
		var head: float = b["t"] * 220.0
		if head - 7.0 > b["d"]:
			_streak.remove_at(i)
			continue
		var d: Vector3 = (b["b"] - b["a"]).normalized()
		var p0: Vector3 = b["a"] + d * clampf(head - 7.0, 0.3, b["d"])
		var p1: Vector3 = b["a"] + d * clampf(head, 0.3, b["d"])
		var mid: Vector3 = (p0 + p1) * 0.5
		var cam: Camera3D = get_viewport().get_camera_3d()
		var x: Vector3 = d.cross((cam.global_position if cam else Vector3.UP) - mid).normalized()
		_streak_mm.set_instance_transform(n, Transform3D(Basis(x * 0.028, x.cross(d), d * maxf(0.05, p0.distance_to(p1))), mid))
		_streak_mm.set_instance_custom_data(n, Color(1, 1, 1, 1.4))
		n += 1
	_streak_mm.visible_instance_count = n
	if _flash.w > 0.0:
		RenderingServer.global_shader_parameter_set(&"flash_at", _flash)
		_flash.w = _flash.w * exp(-26.0 * dt / maxf(Engine.time_scale, 0.05)) - 0.01
		_flash_sent = true
	elif _flash_sent:
		_flash_sent = false
		RenderingServer.global_shader_parameter_set(&"flash_at", Vector4.ZERO)
	_shadows()


## A soft round shadow below every moving thing. The height of the ground is looked up in turns, it rarely changes.
func _shadows() -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var n: int = 0
	_turn = (_turn + 1) % 3
	var k: int = 0
	for d: Dummy in Dummy.all:
		for b: int in Dummy.N:
			if n >= BLOBS:
				break
			if d.parts[b] == null:
				continue
			k += 1
			n = _blob(space, d.parts[b], [0.20, 0.20, 0.19, 0.12, 0.11, 0.10, 0.12, 0.11, 0.10][b] * d.size, n, k % 3 == _turn)
	for i: Item in Item.all:
		if n >= BLOBS:
			break
		k += 1
		if not i.sleeping or i.visible:
			n = _blob(space, i, i.shadow, n, k % 3 == _turn)
	_blob_mm.visible_instance_count = n


func _blob(space: PhysicsDirectSpaceState3D, b: Node3D, size: float, n: int, look: bool) -> int:
	var id: int = b.get_instance_id()
	var p: Vector3 = b.global_position
	if look or not _ground.has(id):
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.05, p + Vector3.DOWN * 9.0, 1)
		var h: Dictionary = space.intersect_ray(q)
		_ground[id] = [h["position"].y, h["normal"]] if not h.is_empty() else [-INF, Vector3.UP]
		if _ground.size() > 400:
			_ground.clear()
			return n
	var g: Array = _ground[id]
	var high: float = p.y - float(g[0])
	if high > 7.0 or high < -0.3:
		return n
	var up: Vector3 = g[1]
	var x: Vector3 = up.cross(Vector3(0, 0, 1)).normalized() if absf(up.z) < 0.9 else Vector3.RIGHT
	var s: float = size * (1.25 + high * 0.35)
	_blob_mm.set_instance_transform(n, Transform3D(Basis(x * s, up, x.cross(up) * s), Vector3(p.x, float(g[0]), p.z) + up * (0.006 + 0.00004 * n)))
	_blob_mm.set_instance_custom_data(n, Color(0, 0, 0, 0.62 / (1.0 + high * 1.6)))
	return n + 1
