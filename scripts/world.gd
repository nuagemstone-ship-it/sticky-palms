class_name World
extends Node3D
## The sea: rock, plants, light and colour of every zone. Made by tools/worldgen.py.

## how the water looks in each zone: straight ahead, up, down, how thick, music
const LOOK: Dictionary = {
	"reef": [Color(0.020, 0.300, 0.440), Color(0.16, 0.78, 0.86), Color(0.010, 0.105, 0.220), 0.0185],
	"meadow": [Color(0.030, 0.360, 0.450), Color(0.22, 0.86, 0.86), Color(0.020, 0.150, 0.230), 0.0180],
	"kelp": [Color(0.035, 0.210, 0.190), Color(0.26, 0.62, 0.36), Color(0.012, 0.075, 0.090), 0.0240],
	"wreck": [Color(0.014, 0.170, 0.300), Color(0.09, 0.52, 0.66), Color(0.006, 0.055, 0.140), 0.0215],
	"ruins": [Color(0.018, 0.160, 0.310), Color(0.12, 0.50, 0.70), Color(0.010, 0.055, 0.150), 0.0205],
	"grotto": [Color(0.012, 0.150, 0.230), Color(0.06, 0.46, 0.56), Color(0.012, 0.060, 0.130), 0.0230],
	"crystal": [Color(0.075, 0.034, 0.170), Color(0.15, 0.07, 0.30), Color(0.040, 0.016, 0.105), 0.0225],
	"glow": [Color(0.008, 0.105, 0.105), Color(0.02, 0.20, 0.17), Color(0.005, 0.045, 0.070), 0.0230],
	"ember": [Color(0.125, 0.028, 0.026), Color(0.10, 0.030, 0.050), Color(0.260, 0.050, 0.018), 0.0220],
	"vault": [Color(0.090, 0.058, 0.040), Color(0.13, 0.08, 0.06), Color(0.050, 0.028, 0.035), 0.0260],
	"heart": [Color(0.030, 0.050, 0.180), Color(0.06, 0.10, 0.34), Color(0.050, 0.022, 0.120), 0.0165],
	"blue": [Color(0.006, 0.120, 0.300), Color(0.05, 0.44, 0.68), Color(0.002, 0.026, 0.100), 0.0190],
}
const CAVES: Array[String] = ["grotto", "crystal", "glow", "ember", "vault", "heart"]
const FLORA_FAR: float = 46.0
var data: Dictionary
var player: Player
var zone: String = "reef"
var home: Vector3 = Vector3(0, -9.6, 5.5)
var _mid: Color
var _up: Color
var _down: Color
var _thick: float = 0.02
var _deep: MeshInstance3D
var _surface: MeshInstance3D
var _light: PackedByteArray
var _glow_map: ImageTexture3D
var _first: bool = true
var _t: float = 0.0


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://world/world.json"))
	var n: Array = data["light"]["n"]
	_light = (load("res://world/light.res") as Resource).get_meta("bytes")
	var layers: Array[Image] = []
	var size: int = int(n[0]) * int(n[2]) * 4
	for y: int in int(n[1]):
		layers.append(Image.create_from_data(int(n[0]), int(n[2]), false, Image.FORMAT_RGBA8, _light.slice(y * size, (y + 1) * size)))
	var t: ImageTexture3D = ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, int(n[0]), int(n[2]), int(n[1]), false, layers)
	_glow_map = t
	RenderingServer.global_shader_parameter_set("sea_light", t)
	RenderingServer.global_shader_parameter_set("sea_caustic", load("res://world/caustic.res"))
	var rock: ShaderMaterial = ShaderMaterial.new()
	rock.shader = load("res://scripts/rock.gdshader")
	rock.set_shader_parameter("ground", load("res://world/ground.res"))
	if OS.has_environment("NOSEA"):
		return
	var sea: Node3D = (load("res://world/sea.scn") as PackedScene).instantiate()
	for c: Node in sea.get_children():
		(c as MeshInstance3D).material_override = rock
		(c as MeshInstance3D).visibility_range_end = 100.0
	add_child(sea)
	_flora()
	_water()
	_lava()


## Corals and plants, in groups that switch off when they are too far away to see.
func _flora() -> void:
	var at: PackedFloat32Array = (load("res://world/flora.res") as Resource).get_meta("at")
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://scripts/flora.gdshader")
	var i: int = 0
	for g: Array in data["flora"]:
		var n: int = int(g[1])
		var name_: String = g[0]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Models.raw_mesh(name_)
		mm.instance_count = n
		for k: int in n:
			var o: int = (i + k) * 11
			var up: Vector3 = Vector3(at[o + 3], at[o + 4], at[o + 5])
			if name_ in ["kelp", "grass", "coral_table"] or name_.begins_with("magma"):
				up = Vector3.UP
			elif not name_ in ["coral_fan", "coral_plate", "glowvine"] and not name_.begins_with("crys"):
				up = (up + Vector3.UP * 0.8).normalized()
			var b: Basis = MeshLib.up_basis(up, at[o + 6]) if name_ != "coral_plate" else _shelf(up)
			mm.set_instance_transform(k, Transform3D(b * Basis.from_scale(Vector3.ONE * at[o + 7]), Vector3(at[o], at[o + 1], at[o + 2])))
			mm.set_instance_color(k, Color(at[o + 8], at[o + 9], at[o + 10]))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.visibility_range_end = (30.0 if name_ == "grass" else FLORA_FAR) + 18.0
		add_child(mi)
		i += n


static func _shelf(n: Vector3) -> Basis:   # plates stick out of a wall and stay level
	var out: Vector3 = Vector3(n.x, 0, n.z)
	out = out.normalized() if out.length() > 0.1 else Vector3.BACK
	return Basis(out.cross(Vector3.UP).normalized() * -1.0, out, Vector3.UP * -1.0).orthonormalized()


func _shader(n: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/%s.gdshader" % n)
	return m


func _many(mesh: Mesh, n: int, mat: Material) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i: int in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 200, 800))
	add_child(mi)


func _water() -> void:
	seed(5)
	_deep = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 190.0
	s.height = 380.0
	s.radial_segments = 32
	s.rings = 16
	_deep.mesh = s
	_deep.material_override = _shader("deep")
	_deep.extra_cull_margin = 500.0
	_deep.sorting_offset = -500.0
	add_child(_deep)
	_surface = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(340, 340)
	p.subdivide_width = 60
	p.subdivide_depth = 60
	_surface.mesh = p
	_surface.material_override = _shader("surface")
	_surface.extra_cull_margin = 10.0
	add_child(_surface)
	var card: QuadMesh = QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	_many(card, 26, _shader("rays"))
	_many(QuadMesh.new(), 420, _shader("motes"))
	seed(Time.get_ticks_usec())


func _lava() -> void:
	var mat: ShaderMaterial = _shader("lava")
	var mi: MeshInstance3D = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(56, 44)
	mi.mesh = p
	mi.material_override = mat
	mi.position = Vector3(0, float(data["lava"]), 86)
	add_child(mi)
	for f: Dictionary in data["falls"]:   # down the wall: follow the rock
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top: Vector3 = v3(f["p"])
		var out: Vector3 = v3(f["d"])
		var side: Vector3 = Vector3.UP.cross(out).normalized()
		var rows: Array[Vector3] = []
		var y: float = top.y + 1.2
		while y > float(data["lava"]) - 0.6:
			rows.append(Vector3(top.x, y, top.z))
			y -= 0.7
		f["rows"] = rows
		f["mi"] = mi
		_fall.call_deferred(st, rows, out, side, mat)


func _fall(st: SurfaceTool, rows: Array[Vector3], out: Vector3, side: Vector3, mat: Material) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	# where the wall sticks out most, smoothed, so it runs down over the ledges in one piece
	var far: Array[float] = []
	for r: int in rows.size():
		var best: float = 99.0
		for k: float in [-0.7, 0.0, 0.7]:
			var a: Vector3 = rows[r] + side * k + out * 8.0
			var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - out * 14.0, 1))
			best = minf(best, 14.0 if h.is_empty() else a.distance_to(h["position"]))
		far.append(best)
	var soft: Array[float] = []
	for r: int in rows.size():
		var m: float = 99.0
		for q: int in range(maxi(0, r - 2), mini(rows.size(), r + 3)):
			m = minf(m, far[q])
		soft.append(m)
	var last: Array[Vector3] = []
	for r: int in rows.size():
		var d: float = 0.0
		var n: int = 0
		for q: int in range(maxi(0, r - 2), mini(rows.size(), r + 3)):
			d += soft[q]
			n += 1
		var line: Array[Vector3] = []
		for k: int in 7:
			var u: float = (k - 3) / 3.0
			line.append(rows[r] + side * u * (1.25 + 0.16 * sin(r * 0.6) + 0.5 * r / rows.size()) + out * (8.0 - d / n + 0.10 + 0.42 * (1.0 - u * u) - 0.5 * absf(u)))
		if not last.is_empty():
			for k: int in 6:
				for v: Array in [[last[k], k, r - 1], [last[k + 1], k + 1, r - 1], [line[k + 1], k + 1, r], [last[k], k, r - 1], [line[k + 1], k + 1, r], [line[k], k, r]]:
					st.set_uv(Vector2(float(v[1]) / 3.0, float(v[2]) * 0.7))
					st.set_uv2(Vector2(1, 0))
					st.add_vertex(v[0])
		last = line
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


static func v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## Which part of the sea a point belongs to.
func zone_at(p: Vector3) -> String:
	for c: String in CAVES:
		var z: Dictionary = data["zones"][c]
		var r: Vector3 = v3(z["r"])
		if ((p - v3(z["c"])) / (r + Vector3.ONE * 2.5)).length() < 1.0:
			return c
	var best: String = "blue"
	var d: float = 1.0
	for o: String in ["reef", "meadow", "kelp", "wreck", "ruins"]:
		var z: Dictionary = data["zones"][o]
		var e: float = Vector2(p.x - float(z["c"][0]), p.z - float(z["c"][2])).length() / (float(z["r"][0]) * 1.12)
		if e < d:
			d = e
			best = o
	return best


func water_level(_p: Vector3) -> float:
	return 0.0


## Colours glide from zone to zone as you swim.
func show_zone(eye: Vector3, dt: float) -> void:
	zone = zone_at(eye)
	var l: Array = LOOK[zone]
	var k: float = 1.0 if _first else 1.0 - exp(-0.9 * dt)
	_first = false
	_mid = _mid.lerp(l[0], k)
	_up = _up.lerp(l[1], k)
	_down = _down.lerp(l[2], k)
	_thick = lerpf(_thick, l[3], k)
	for a: Array in [["sea_mid", _mid], ["sea_up", _up], ["sea_down", _down]]:
		RenderingServer.global_shader_parameter_set(a[0], Vector3((a[1] as Color).r, (a[1] as Color).g, (a[1] as Color).b))
	RenderingServer.global_shader_parameter_set("sea_density", _thick)
	RenderingServer.global_shader_parameter_set("sea_above", 1.0 if eye.y > 0.05 else 0.0)
	_deep.global_position = eye
	_surface.global_position = Vector3(roundf(eye.x / 5.0) * 5.0, 0, roundf(eye.z / 5.0) * 5.0)


func _process(dt: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		show_zone(cam.global_position, dt)
