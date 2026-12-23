class_name Motes
extends Node3D
## Life in the water: drifting specks and bubbles around you, bubbles from your hands and your breath, thin strings of them from the sea floor.

const SPECKS: int = 950
const SOFT: int = 46
const BUBBLES: int = 170

var world: World
var player: Player
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _clock: float = 0.0
var _show: float = 0.0
var _trail: Array[CPUParticles3D] = []
var _breath: CPUParticles3D
var _next: float = 3.0
static var _bubble: StandardMaterial3D


func _ready() -> void:
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 11
	for i: int in SPECKS + SOFT + BUBBLES:
		var kind: float = 0.0 if i < SPECKS else (0.5 if i < SPECKS + SOFT else 1.0)
		var p: Vector3 = Vector3(r.randf(), r.randf(), r.randf())
		var col: Color = Color(pow(r.randf(), 1.6), r.randf(), kind, r.randf_range(0.45, 0.95) if kind < 0.25 else (r.randf_range(0.08, 0.17) if kind < 0.75 else r.randf_range(0.50, 0.85)))
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			c.append(col)
			uv.append(q)
		for k: int in [0, 1, 2, 0, 2, 3]:
			idx.append(i * 4 + k)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/motes.gdshader")
	_mesh = MeshInstance3D.new()
	_mesh.mesh = m
	_mesh.material_override = _mat
	_mesh.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	_mesh.sorting_offset = 40.0
	add_child(_mesh)
	for i: int in 2:
		_trail.append(_emitter(16, 1.3, 0.012, 0.35))
	_breath = _emitter(9, 2.6, 0.016, 0.25)
	_breath.one_shot = true
	_breath.explosiveness = 0.55
	_breath.emitting = false


## Little round bubbles that rise and get lost.
static func _emitter_mesh(size: float) -> QuadMesh:
	if _bubble == null:
		var im: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y: int in 32:
			for x: int in 32:
				var p: Vector2 = Vector2(x - 15.5, y - 15.5) / 15.5
				var r: float = p.length()
				var a: float = smoothstep(0.50, 0.84, r) * (1.0 - smoothstep(0.86, 1.0, r)) + 0.14 * (1.0 - smoothstep(0.8, 0.95, r)) + (1.0 - smoothstep(0.10, 0.30, (p - Vector2(-0.34, -0.34)).length()))
				im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		im.generate_mipmaps()
		_bubble = StandardMaterial3D.new()
		_bubble.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bubble.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bubble.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_bubble.albedo_texture = ImageTexture.create_from_image(im)
		_bubble.albedo_color = Color(0.86, 0.99, 1.0, 0.75)
		_bubble.vertex_color_use_as_albedo = true
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * size * 2.0
	q.material = _bubble
	return q


func _emitter(n: int, life: float, size: float, speed: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = _emitter_mesh(size)
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.05
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, 0.45, 0)
	p.damping_min = 0.2
	p.damping_max = 0.5
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	var g: Curve = Curve.new()
	for q: Vector2 in [Vector2(0, 0.3), Vector2(0.15, 1), Vector2(0.8, 0.9), Vector2(1, 0)]:
		g.add_point(q)
	p.scale_amount_curve = g
	p.emitting = false
	add_child(p)
	return p


## A thin string of bubbles that comes out of the sand here.
func vent(at: Vector3) -> void:
	var p: CPUParticles3D = _emitter(12, 5.0, 0.017, 0.5)
	remove_child(p)
	world.add_child(p)
	p.global_position = at
	p.emission_sphere_radius = 0.04
	p.spread = 9.0
	p.gravity = Vector3(0, 0.10, 0)
	p.preprocess = 5.0
	p.emitting = true
	world._group(p, at + Vector3.UP * 1.5, 22.0)


func _process(dt: float) -> void:
	if player == null:
		return
	_clock += dt
	var head: Vector3 = player.head_pos()
	var level: float = world.water_level(head)
	var under: bool = world._under
	_show = move_toward(_show, 1.0 if under else 0.0, dt * 1.5)
	_mesh.visible = _show > 0.01
	if _mesh.visible:
		_mesh.global_position = head
		_mat.set_shader_parameter("mid", head)
		_mat.set_shader_parameter("clock", _clock)
		_mat.set_shader_parameter("level", level if level > -900.0 else 0.0)
		_mat.set_shader_parameter("show", _show)
	for i: int in 2:
		var p: Paw = player.paws[i]
		_trail[i].global_position = p.pos
		_trail[i].emitting = under and p.speed > 1.5
	_next -= dt
	if _next <= 0.0:
		_next = randf_range(4.2, 6.0)
		if under:
			var b: Basis = Basis(Vector3.UP, player.yaw)
			_breath.global_position = head + b * Vector3(0.13 * [-1.0, 1.0].pick_random(), -0.16, -0.20)
			_breath.restart()
