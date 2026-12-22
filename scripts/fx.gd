class_name Fx
extends Node3D
## Quick things you see for a moment: muzzle flashes, bullet trails, holes in walls, sparks and empty cases. Everything is made once and used again.

static var it: Fx = null
const HOLES: int = 40
const CASES: int = 16
var _flash: Array[MeshInstance3D] = []
var _flash_t: PackedFloat32Array = PackedFloat32Array()
var _trail: Array[MeshInstance3D] = []
var _trail_t: PackedFloat32Array = PackedFloat32Array()
var _holes: MultiMesh
var _hole: int = 0
var _puffs: Array[CPUParticles3D] = []
var _puff: int = 0
var _cases: Array[MeshInstance3D] = []
var _case_v: Array[Vector3] = []
var _case_floor: PackedFloat32Array = PackedFloat32Array()
var _case_t: PackedFloat32Array = PackedFloat32Array()
var _case: int = 0
var _wires: MeshInstance3D
var _wire_t: float = 0.0


func _ready() -> void:
	it = self
	var fm: StandardMaterial3D = _glow(Color(1.0, 0.82, 0.36))
	for i: int in 6:
		var f: MeshInstance3D = MeshInstance3D.new()
		f.mesh = _star()
		f.material_override = fm
		f.visible = false
		add_child(f)
		_flash.append(f)
		_flash_t.append(0.0)
	var tm: StandardMaterial3D = _glow(Color(1.0, 0.90, 0.55))
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.010, 0.010, 1.0)
	for i: int in 12:
		var t: MeshInstance3D = MeshInstance3D.new()
		t.mesh = bm
		t.material_override = tm
		t.visible = false
		add_child(t)
		_trail.append(t)
		_trail_t.append(0.0)
	_holes = MultiMesh.new()
	_holes.transform_format = MultiMesh.TRANSFORM_3D
	_holes.mesh = _dent()
	_holes.instance_count = HOLES
	_holes.visible_instance_count = 0
	var hi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	hi.multimesh = _holes
	hi.custom_aabb = AABB(Vector3(-300, -50, -300), Vector3(600, 200, 600))
	add_child(hi)
	for i: int in 8:
		_puffs.append(_bits())
	for i: int in CASES:
		var c: MeshInstance3D = MeshInstance3D.new()
		c.scale = Vector3.ONE * Gear.K
		c.visible = false
		add_child(c)
		_cases.append(c)
		_case_v.append(Vector3.ZERO)
		_case_floor.append(0.0)
		_case_t.append(0.0)
	_wires = MeshInstance3D.new()
	_wires.material_override = _glow(Color(0.70, 0.90, 1.0))
	add_child(_wires)


func _exit_tree() -> void:
	if it == self:
		it = null


static func _glow(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m


## A fat cartoon star that opens towards -Z.
static func _star() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 7:
		var a: float = TAU * k / 7.0
		var b: float = a + TAU / 14.0
		var c: float = a - TAU / 14.0
		var far: float = 0.105 if k % 2 == 0 else 0.070
		for p: Vector3 in [Vector3(0, 0, 0.01), Vector3(cos(c) * 0.026, sin(c) * 0.026, -0.02), Vector3(cos(a) * far, sin(a) * far, -0.055), Vector3(0, 0, 0.01), Vector3(cos(a) * far, sin(a) * far, -0.055), Vector3(cos(b) * 0.026, sin(b) * 0.026, -0.02)]:
			st.add_vertex(p)
	for k: int in 6:   # a tongue of fire straight ahead
		var a: float = TAU * k / 6.0
		var b: float = TAU * (k + 1) / 6.0
		for p: Vector3 in [Vector3(cos(a) * 0.028, sin(a) * 0.028, -0.03), Vector3(cos(b) * 0.028, sin(b) * 0.028, -0.03), Vector3(0, 0, -0.19)]:
			st.add_vertex(p)
	return st.commit()


static func _dent() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[0.030, Color(0.30, 0.29, 0.31)], [0.017, Color(0.06, 0.06, 0.07)]]:
		var r: float = ring[0]
		for k: int in 8:
			for p: Vector3 in [Vector3.ZERO, Vector3(cos(TAU * (k + 1) / 8.0), sin(TAU * (k + 1) / 8.0), 0), Vector3(cos(TAU * k / 8.0), sin(TAU * k / 8.0), 0)]:
				st.set_color(ring[1])
				st.add_vertex(Vector3(p.x * r, p.y * r, 0.004 if r > 0.02 else 0.006))
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


func _bits() -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.022, 0.018, 0.016)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	bm.material = m
	p.mesh = bm
	p.amount = 9
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.45
	p.spread = 48.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.8
	p.angular_velocity_max = 400.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.5
	p.gravity = Vector3(0, -8, 0)
	p.emitting = false
	add_child(p)
	return p


# --- what happens ---------------------------------------------------------------------

static func flash(at: Transform3D, size: float) -> void:
	if it == null:
		return
	var i: int = it._free(it._flash_t)
	var f: MeshInstance3D = it._flash[i]
	f.global_transform = Transform3D(at.basis.orthonormalized() * Basis(Vector3.BACK, randf() * TAU) * Basis.from_scale(Vector3.ONE * size), at.origin)
	f.visible = true
	it._flash_t[i] = 0.05


static func trail(a: Vector3, b: Vector3) -> void:
	if it == null or a.distance_to(b) < 0.4:
		return
	var i: int = it._free(it._trail_t)
	var t: MeshInstance3D = it._trail[i]
	var from: Vector3 = a.lerp(b, 0.08)
	var d: Vector3 = b - from
	var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	t.global_transform = Transform3D(Basis.looking_at(d, up) * Basis.from_scale(Vector3(1, 1, d.length())), (from + b) * 0.5)
	t.visible = true
	it._trail_t[i] = 0.055


func _free(t: PackedFloat32Array) -> int:
	var best: int = 0
	for i: int in t.size():
		if t[i] < t[best]:
			best = i
	return best


static func hole(at: Vector3, n: Vector3) -> void:
	if it == null:
		return
	it._holes.set_instance_transform(it._hole, Transform3D(MeshLib.up_basis(n, randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5), at))
	it._hole = (it._hole + 1) % HOLES
	it._holes.visible_instance_count = mini(HOLES, it._holes.visible_instance_count + 1)


static func puff(at: Vector3, n: Vector3, c: Color) -> void:
	if it == null:
		return
	var p: CPUParticles3D = it._puffs[it._puff]
	it._puff = (it._puff + 1) % it._puffs.size()
	p.global_position = at
	p.direction = n
	p.color = c
	p.restart()


## An empty case jumps out of a gun.
static func case(model: String, at: Transform3D, v: Vector3) -> void:
	if it == null:
		return
	var i: int = it._case
	it._case = (i + 1) % CASES
	it._cases[i].mesh = Models.get_mesh(model)
	it._cases[i].global_transform = at.scaled_local(Vector3.ONE * Gear.K)
	it._cases[i].visible = true
	it._case_v[i] = v
	it._case_t[i] = 5.0
	var h: Dictionary = it.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at.origin, at.origin + Vector3(v.x * 0.35, -3.0, v.z * 0.35), 1))
	it._case_floor[i] = (h["position"] as Vector3).y + 0.006 if not h.is_empty() else -100.0


## The two wires of the taser.
static func wires(a: Vector3, b: Vector3) -> void:
	if it == null:
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-0.012, 0.012]:
		var last: Vector3 = a + Vector3(0, s, 0)
		for k: int in range(1, 9):
			var q: Vector3 = a.lerp(b, k / 8.0) + Vector3(randf_range(-0.03, 0.03), s - 0.10 * sin(PI * k / 8.0) + randf_range(-0.02, 0.02), randf_range(-0.03, 0.03)) * (1.0 if k < 8 else 0.3)
			for w: Vector3 in [Vector3(0, 0.003, 0), Vector3(0.003, 0, 0.003)]:
				for p: Vector3 in [last - w, last + w, q + w, last - w, q + w, q - w]:
					st.add_vertex(p)
			last = q
	it._wires.mesh = st.commit()
	it._wires.visible = true
	it._wire_t = 0.45


func _process(dt: float) -> void:
	for i: int in _flash_t.size():
		if _flash_t[i] > 0.0:
			_flash_t[i] -= dt
			if _flash_t[i] <= 0.0:
				_flash[i].visible = false
	for i: int in _trail_t.size():
		if _trail_t[i] > 0.0:
			_trail_t[i] -= dt
			if _trail_t[i] <= 0.0:
				_trail[i].visible = false
	if _wire_t > 0.0:
		_wire_t -= dt
		if _wire_t <= 0.0:
			_wires.visible = false
	for i: int in CASES:
		if _case_t[i] <= 0.0:
			continue
		_case_t[i] -= dt
		var c: MeshInstance3D = _cases[i]
		if _case_t[i] <= 0.0:
			c.visible = false
			continue
		var v: Vector3 = _case_v[i]
		if v == Vector3.ZERO:
			continue
		v.y -= 9.0 * dt
		c.global_position += v * dt
		c.rotate_object_local(Vector3(0.6, 0.8, 0).normalized(), dt * 22.0)
		if c.global_position.y < _case_floor[i] and v.y < 0.0:
			c.global_position.y = _case_floor[i]
			if v.y < -0.7:
				if v.y < -1.4:
					Sfx.play("casing", c.global_position, -10.0)
				v = Vector3(v.x * 0.5, -v.y * 0.32, v.z * 0.5)
			else:
				v = Vector3.ZERO
		_case_v[i] = v
