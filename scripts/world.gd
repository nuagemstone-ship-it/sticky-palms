class_name World
extends Node3D
## The sea, the island and the caves: puts everything in its place, knows where water and air are, and paints the fog of every place.

const STONE_RESPAWN: float = 120.0
const SEAS: Array[String] = ["reef", "meadow", "kelp", "wreck", "ruins", "blue"]
## Which places can be seen from which. Everything else is not drawn. The open sea counts as one place.
const NEXT: Dictionary = {"sea": ["cove"], "cove": ["sea", "falls", "glow"], "falls": ["cove", "crystal"], "glow": ["cove", "ember"], "crystal": ["falls", "ember", "vault"], "ember": ["crystal", "glow"], "vault": ["crystal"], "heart": ["sea", "trench"], "trench": ["heart"]}
const NAMES: Dictionary = {"reef": "Coral Gardens", "meadow": "Seagrass Meadow", "kelp": "Kelp Forest", "wreck": "The Wreck", "ruins": "Sunken City", "blue": "The Big Blue", "cove": "Home Cove", "falls": "Echo Falls", "glow": "Glow Grotto",
	"crystal": "Crystal Hall", "ember": "Ember Deep", "vault": "Smuggler's Hole", "heart": "Heart of the Sea",
	"star": "The Star Roof", "bones": "Bone Garden", "vents": "The Chimneys", "hollow": "Whale Hollow", "light": "Drowned Lighthouse", "dock": "The Old Dock", "abyss": "The Abyss", "song": "Singing Cave"}
const HOME: Vector3 = Vector3(0, 0.9, 61)      ## the middle of the camp, on the beach of Home Cove

var data: Dictionary
var player: Player
var env: Environment
var chute: Chute
var shop: Shop
var hunt: Hunt
var shoals: Shoals
var motes: Motes
var trench: Trench
var ready_to_play: bool = false
var wreck_front: Node3D
var wreck_back: Node3D
var gate_y: float = -27.2
var _zone: String = ""
var _under: bool = false
var _specks: CPUParticles3D
var _speck_mat: StandardMaterial3D
var _hz: Label3D
var _camp_buttons: Array[Node] = []
var _camp_root: Node3D
var _chunks: Array[MeshInstance3D] = []
var _cull_t: float = 0.0
var _groups: Array = []                # [node, middle, reach, place]
var _t: float = 0.0
var _haze: Array[Color] = [Color.BLACK, Color.BLACK, Color.BLACK]
var _thick: float = 0.03
var _key: Vector3 = Vector3(1.10, 0.90, 0.68)
var _shade: Vector3 = Vector3(0.46, 0.37, 0.42)
var _bodies: PackedByteArray
var _bn: Array[int] = []
var _blo: Vector3
var _bcell: float
var _levels: Dictionary = {}
var _deep: MeshInstance3D
var _sea_top: MeshInstance3D
var _paint: Texture2D
var _solids: Dictionary = {}
## in the air: fog, lit side, shaded side, speck colour, how the specks move, how thick
const MOOD: Dictionary = {
	"cove": [Color(0.46, 0.32, 0.24), Vector3(1.10, 0.92, 0.70), Vector3(0.46, 0.38, 0.42), Color(1.0, 0.86, 0.58), -0.03, 0.016],
	"falls": [Color(0.28, 0.56, 0.66), Vector3(0.86, 1.02, 1.02), Vector3(0.32, 0.50, 0.62), Color(0.70, 1.0, 1.0), 0.02, 0.019],
	"glow": [Color(0.15, 0.44, 0.48), Vector3(0.66, 1.02, 0.94), Vector3(0.26, 0.46, 0.60), Color(0.40, 1.0, 0.80), 0.10, 0.019],
	"crystal": [Color(0.40, 0.33, 0.62), Vector3(0.98, 0.88, 1.08), Vector3(0.44, 0.38, 0.66), Color(0.90, 0.75, 1.0), 0.04, 0.019],
	"ember": [Color(0.46, 0.20, 0.14), Vector3(1.24, 0.78, 0.52), Vector3(0.50, 0.26, 0.28), Color(1.0, 0.56, 0.18), 0.22, 0.019],
	"vault": [Color(0.44, 0.31, 0.24), Vector3(1.10, 0.90, 0.72), Vector3(0.36, 0.26, 0.36), Color(1.0, 0.86, 0.50), 0.02, 0.016],
	"heart": [Color(0.24, 0.27, 0.60), Vector3(0.84, 0.92, 1.16), Vector3(0.34, 0.32, 0.66), Color(0.65, 0.80, 1.0), 0.06, 0.016],
	"sea": [Color(0.60, 0.82, 0.92), Vector3(1.20, 1.12, 0.98), Vector3(0.52, 0.60, 0.74), Color(1.0, 1.0, 1.0), 0.0, 0.006],
}
## under water: straight ahead, up, down, lit side, shaded side, how thick
const WATER: Dictionary = {
	"reef": [Color(0.030, 0.350, 0.510), Color(0.18, 0.72, 0.84), Color(0.014, 0.170, 0.330), Vector3(0.96, 1.06, 1.02), Vector3(0.32, 0.50, 0.62), 0.029],
	"meadow": [Color(0.045, 0.410, 0.530), Color(0.24, 0.80, 0.86), Color(0.030, 0.230, 0.360), Vector3(0.98, 1.06, 1.00), Vector3(0.34, 0.54, 0.62), 0.029],
	"kelp": [Color(0.050, 0.290, 0.270), Color(0.24, 0.58, 0.40), Color(0.020, 0.130, 0.160), Vector3(0.84, 1.00, 0.76), Vector3(0.24, 0.42, 0.42), 0.036],
	"wreck": [Color(0.030, 0.260, 0.410), Color(0.10, 0.52, 0.66), Color(0.012, 0.110, 0.230), Vector3(0.76, 0.92, 0.98), Vector3(0.26, 0.40, 0.56), 0.033],
	"ruins": [Color(0.040, 0.240, 0.430), Color(0.14, 0.50, 0.70), Color(0.018, 0.100, 0.250), Vector3(0.80, 0.92, 1.04), Vector3(0.28, 0.38, 0.60), 0.031],
	"blue": [Color(0.014, 0.190, 0.390), Color(0.07, 0.46, 0.66), Color(0.004, 0.050, 0.150), Vector3(0.74, 0.90, 1.00), Vector3(0.20, 0.34, 0.54), 0.040],
	"cove": [Color(0.060, 0.370, 0.440), Color(0.22, 0.62, 0.64), Color(0.030, 0.190, 0.260), Vector3(0.82, 0.96, 0.90), Vector3(0.30, 0.44, 0.52), 0.045],
	"falls": [Color(0.050, 0.370, 0.500), Color(0.18, 0.62, 0.70), Color(0.024, 0.180, 0.300), Vector3(0.72, 0.96, 1.02), Vector3(0.26, 0.44, 0.60), 0.045],
	"glow": [Color(0.030, 0.310, 0.310), Color(0.10, 0.54, 0.48), Color(0.014, 0.140, 0.180), Vector3(0.62, 1.00, 0.90), Vector3(0.22, 0.42, 0.52), 0.050],
	"star": [Color(0.022, 0.056, 0.190), Color(0.06, 0.12, 0.38), Color(0.008, 0.016, 0.070), Vector3(0.84, 0.90, 1.18), Vector3(0.30, 0.32, 0.66), 0.032],
	"bones": [Color(0.032, 0.120, 0.200), Color(0.08, 0.25, 0.38), Color(0.010, 0.040, 0.090), Vector3(0.90, 1.00, 1.08), Vector3(0.32, 0.42, 0.60), 0.032],
	"vents": [Color(0.100, 0.034, 0.070), Color(0.06, 0.04, 0.16), Color(0.260, 0.080, 0.028), Vector3(1.18, 0.86, 0.76), Vector3(0.50, 0.30, 0.42), 0.027],
	"hollow": [Color(0.016, 0.090, 0.200), Color(0.05, 0.22, 0.44), Color(0.005, 0.024, 0.080), Vector3(0.80, 0.98, 1.12), Vector3(0.26, 0.38, 0.62), 0.028],
	"light": [Color(0.024, 0.130, 0.150), Color(0.08, 0.30, 0.30), Color(0.007, 0.040, 0.060), Vector3(0.96, 1.06, 0.96), Vector3(0.30, 0.48, 0.52), 0.030],
	"dock": [Color(0.044, 0.086, 0.130), Color(0.10, 0.18, 0.26), Color(0.014, 0.030, 0.052), Vector3(1.06, 0.96, 0.86), Vector3(0.36, 0.40, 0.52), 0.033],
	"abyss": [Color(0.040, 0.017, 0.125), Color(0.08, 0.05, 0.27), Color(0.012, 0.004, 0.044), Vector3(0.92, 0.80, 1.18), Vector3(0.34, 0.24, 0.60), 0.032],
	"song": [Color(0.110, 0.034, 0.120), Color(0.22, 0.09, 0.26), Color(0.044, 0.012, 0.056), Vector3(1.12, 0.86, 1.10), Vector3(0.48, 0.30, 0.56), 0.042],
	"heart": [Color(0.060, 0.170, 0.460), Color(0.16, 0.40, 0.76), Color(0.040, 0.080, 0.280), Vector3(0.74, 0.86, 1.14), Vector3(0.28, 0.30, 0.64), 0.042],
}


func v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ready() -> void:
	Game.world = self
	data = ((load("res://cave/props.json") as JSON).data as Dictionary).duplicate()
	data["flora"] = (data["flora"] as Array) + ((load("res://cave/patches.json") as JSON).data as Array)      # small patches on bare sand (tests/patches.tscn finds the places)
	for k: String in ["ores", "digs", "clams", "chests", "flora", "crystals"]:
		data[k] = (data[k] as Array).duplicate()
	trench = Trench.new()
	trench.plan(self)
	add_child(trench)
	_solids = Models.json("solids")
	_bodies = (load("res://cave/bodies.res") as Resource).get_meta("bytes")
	var b: Dictionary = data["bodies"]
	for i: int in 3:
		_bn.append(int(b["n"][i]))
	_blo = v3(b["lo"])
	_bcell = float(b["cell"])
	for r: String in (data["rooms"] as Dictionary).keys():
		_levels[r] = float(data["rooms"][r]["level"]) if float(data["rooms"][r]["level"]) > -900.0 else -INF
	_paint = load("res://cave/paint.res")
	_camp_root = Node3D.new()
	add_child(_camp_root)
	var rock: ShaderMaterial = _shader("cave")
	rock.set_shader_parameter("caustic", load("res://cave/caustic.res"))
	for part: String in ["cave", "trench"]:
		var cave: Node = (load("res://cave/%s.scn" % part) as PackedScene).instantiate()
		for c: Node in cave.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).material_override = rock
				_chunks.append(c)
		var hold: Node3D = Node3D.new()
		hold.add_child(cave)      # both are called Cave: that is how ground() knows rock
		add_child(hold)
	_environment()
	for o: Dictionary in data["ores"]:
		var ore: Ore = Ore.new()
		ore.id = o["t"]
		ore.big = int(o["b"]) == 1
		ore.out = v3(o["n"])
		add_child(ore)
		ore.global_transform = Transform3D(MeshLib.up_basis(ore.out, randf() * TAU), v3(o["p"]) - ore.out * 0.03)
	for s: Dictionary in data["stones"]:
		_stone(s["t"], v3(s["p"]))
	seed(7)      # plants stand the same way every time
	_lanterns()
	_scatter("shrooms", ["shroom_0", "shroom_1", "shroom_2"], 48.0)
	_shroom_solids()
	_crystals()
	_scatter("plants", ["plant_0", "plant_1", "plant_2", "plant_3"], 30.0)
	_scatter("basalt", ["basalt"], 48.0)
	_upright("basalt", 0.40, 0.80)
	_flora()
	_ropes()
	_water()
	_sea()
	_old_things()
	randomize()
	Game.restarted.connect(_restart)
	_camp()


func _shader(n: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/%s.gdshader" % n)
	m.set_shader_parameter("paint", _paint)
	return m


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.3, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.fog_enabled = true      # the colour and thickness come from scripts/haze.gdshaderinc
	env.fog_density = 0.0
	env.fog_sky_affect = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_deep = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 170.0
	s.height = 340.0
	s.radial_segments = 24
	s.rings = 12
	_deep.mesh = s
	_deep.material_override = _shader("deep")
	_deep.extra_cull_margin = 500.0
	_deep.sorting_offset = -500.0
	add_child(_deep)
	# a few drifting specks around you: pollen, plankton, spores or sparks
	_specks = CPUParticles3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	_speck_mat = StandardMaterial3D.new()
	_speck_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_speck_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_speck_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_speck_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_speck_mat.albedo_color = Color(1, 0.85, 0.5, 0.45)
	_speck_mat.disable_fog = true
	q.material = _speck_mat
	_specks.mesh = q
	_specks.amount = 26
	_specks.lifetime = 7.0
	_specks.preprocess = 6.0
	_specks.local_coords = false
	_specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_specks.emission_box_extents = Vector3(6, 3, 6)
	_specks.gravity = Vector3.ZERO
	_specks.direction = Vector3(1, 0.3, 0)
	_specks.spread = 180.0
	_specks.initial_velocity_min = 0.04
	_specks.initial_velocity_max = 0.16
	var grow: Curve = Curve.new()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.2, 1), Vector2(0.8, 1), Vector2(1, 0)]:
		grow.add_point(p)
	_specks.scale_amount_curve = grow
	add_child(_specks)


func _stone(id: String, p: Vector3) -> void:
	var l: Loose = Loose.make(id)
	l.freeze = true
	add_child(l)
	l.global_position = p + Vector3.UP * 0.05
	l.rotation.y = randf() * TAU
	l.gone.connect(func() -> void:
		get_tree().create_timer(STONE_RESPAWN).timeout.connect(_stone.bind(id, p)))


## Many copies in few draw calls. Split into areas so far-away ones are skipped. lights = the light at each copy, tints = its colour.
func _multi(m: Mesh, xfs: Array[Transform3D], reach: float = 48.0, lights: Array[Color] = [], tints: Array[Color] = [], far: Mesh = null) -> void:
	var cells: Dictionary = {}
	for i: int in xfs.size():
		var k: Vector3i = Vector3i((xfs[i].origin / 18.0).floor())
		if not cells.has(k):
			cells[k] = []
		(cells[k] as Array).append(i)
	for k: Vector3i in cells.keys():
		var list: Array = cells[k]
		var mid: Vector3 = Vector3.ZERO
		for i: int in list:
			mid += xfs[i].origin / list.size()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = not lights.is_empty()
		mm.mesh = m
		mm.instance_count = list.size()
		for j: int in list.size():
			var xf: Transform3D = xfs[list[j]]
			xf.origin -= mid
			mm.set_instance_transform(j, xf)
			mm.set_instance_color(j, Color.WHITE if tints.is_empty() else tints[list[j]])
			if not lights.is_empty():
				mm.set_instance_custom_data(j, lights[list[j]])
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		add_child(mi)
		if far == null:
			_group(mi, mid, reach)
			continue
		var mf: MultiMesh = MultiMesh.new()
		mf.transform_format = MultiMesh.TRANSFORM_3D
		mf.use_colors = true
		mf.use_custom_data = mm.use_custom_data
		mf.mesh = far
		mf.instance_count = mm.instance_count
		var all: PackedFloat32Array = mm.buffer
		if not all.is_empty():
			mf.buffer = all
		var mi2: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi2.multimesh = mf
		mi2.position = mid
		add_child(mi2)
		_group(mi, mid, reach, mi2)


func _group(n: Node3D, mid: Vector3, reach: float, far: Node3D = null) -> void:
	_groups.append([n, mid, reach, area_of(zone_at(mid)), far])


func _light(d: Dictionary) -> Color:
	var l: Array = d.get("l", [0.8, 0.8, 0.8])
	return Color(float(l[0]), float(l[1]), float(l[2]), 1.0)


func _scatter(list: String, kinds: Array, reach: float) -> void:
	for kind: int in kinds.size():
		var xfs: Array[Transform3D] = []
		var li: Array[Color] = []
		for d: Dictionary in data[list]:
			if int(d.get("k", 0)) == kind:
				var lean: Vector3 = Vector3(randf_range(-0.07, 0.07), randf() * TAU, randf_range(-0.07, 0.07))
				xfs.append(Transform3D(Basis.from_euler(lean) * Basis.from_scale(Vector3.ONE * float(d["s"])), v3(d["p"])))
				li.append(_light(d))
		if not xfs.is_empty():
			_multi(Models.get_mesh(kinds[kind]), xfs, reach, li)


## Corals, sponges, seagrass and kelp. The big ones are solid, so you can hold on to them.
func _flora() -> void:
	var kinds: Dictionary = {}
	for d: Dictionary in data["flora"]:
		var n: Vector3 = v3(d["n"])
		var m: String = _kind(d["m"], v3(d["p"]))
		if not kinds.has(m):
			kinds[m] = [[] as Array[Transform3D], [] as Array[Color], [] as Array[Color]]
		var up: Vector3 = Vector3.UP if m in ["kelp", "seagrass", "coral_table"] else (n if m in ["coral_shelf", "starfish"] else (n + Vector3.UP * 0.8).normalized())
		var b: Basis = MeshLib.up_basis(up, float(d["y"])) if m != "coral_shelf" else _shelf(n)
		(kinds[m][0] as Array[Transform3D]).append(Transform3D(b * Basis.from_scale(Vector3.ONE * float(d["s"])), v3(d["p"]) - n * 0.02))
		(kinds[m][1] as Array[Color]).append(_light(d))
		var c: Color = Color(d["t"])
		(kinds[m][2] as Array[Color]).append(Color(pow(c.r, 0.72), pow(c.g, 0.72), pow(c.b, 0.72)))
	for m: String in kinds.keys():
		_multi(Models.get_mesh(m), kinds[m][0], {"kelp": 50.0, "seagrass": 24.0, "coral_table": 46.0, "starfish": 20.0, "anemone": 28.0}.get(m, 36.0), kinds[m][1], kinds[m][2], Models.get_mesh(m + "_far"))


## The generator only says "a branching coral": which kind grows there is decided here, so no two patches look the same.
const MIXED: Dictionary = {"coral_branch": ["coral_branch", "coral_finger", "coral_branch", "coral_soft", "coral_finger"], "coral_brain": ["coral_brain", "coral_bubble", "coral_brain"], "sponge_tube": ["sponge_tube", "sponge_tube", "sponge_barrel"],
	"coral_fan": ["coral_fan", "coral_fan", "coral_rose"], "anemone": ["anemone", "anemone", "coral_rose", "urchin"]}


static func _kind(m: String, p: Vector3) -> String:
	if not MIXED.has(m):
		return m
	var list: Array = MIXED[m]
	return list[posmod(roundi(sin(p.x * 0.55 + p.z * 0.31) * 3.1 + cos(p.z * 0.47) * 2.3 + p.x * 7.3 + p.z * 3.7), list.size())]


static func _shelf(n: Vector3) -> Basis:   # shelves stick out of a wall and stay level
	var out: Vector3 = Vector3(n.x, 0, n.z)
	out = out.normalized() if out.length() > 0.1 else Vector3.BACK
	return Basis(out.cross(Vector3.UP).normalized() * -1.0, out, Vector3.UP * -1.0).orthonormalized()


## Upright things you can bump into and climb.
func _upright(list: String, radius: float, height: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for d: Dictionary in data[list]:
		var k: float = float(d["s"])
		_pillar(body, Transform3D(Basis.IDENTITY, v3(d["p"]) + Vector3.UP * height * 0.5 * k), radius * k, height * k)


func _pillar(body: StaticBody3D, xf: Transform3D, r: float, h: float) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	cs.shape = cy
	body.add_child(cs)
	cs.transform = xf


func _lanterns() -> void:
	var xfs: Array[Transform3D] = []
	for l: Dictionary in data["lanterns"]:
		var n: Vector3 = v3(l["n"])
		var z: Vector3 = Vector3(n.x, 0, n.z).normalized()
		xfs.append(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), v3(l["p"]) - z * 0.05))
	_multi(Models.get_mesh("lantern"), xfs)


func _shroom_solids() -> void:   # climb the stems, jump on the caps
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for s: Dictionary in data["shrooms"]:
		var k: float = float(s["s"])
		if k > 0.8:
			var tall: float = [1.0, 0.82, 1.15][int(s["k"])]
			var wide: float = [1.0, 1.2, 0.8][int(s["k"])]
			_pillar(body, Transform3D(Basis.IDENTITY, v3(s["p"]) + Vector3(0.03, 0.83 * tall, 0) * k), 0.48 * wide * k, 0.26 * k)
			_pillar(body, Transform3D(Basis.IDENTITY, v3(s["p"]) + Vector3(0.03, 0.36 * tall, 0) * k), 0.10 * k, 0.80 * tall * k)


func _crystals() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: String in ["frost", "opal", "star", "violet"]:
		var xfs: Array[Transform3D] = []
		var li: Array[Color] = []
		for d: Dictionary in data["crystals"]:
			if d["c"] == kind:
				var k: float = float(d["s"])
				var b: Basis = MeshLib.up_basis(v3(d["n"]), randf() * TAU)
				xfs.append(Transform3D(b * Basis.from_scale(Vector3.ONE * k), v3(d["p"])))
				li.append(_light(d))
				if k > 0.8:
					_pillar(body, Transform3D(b, v3(d["p"]) + b.y * 0.45 * k), 0.17 * k, 1.15 * k)
		if not xfs.is_empty():
			_multi(Models.get_mesh("crys_" + kind), xfs, 48.0, li)


## Ropes and vines hanging from the roof. Grip them to climb.
func _ropes() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: int in 2:
		var part: Array[Transform3D] = []
		var tops: Array[Transform3D] = []
		var ends: Array[Transform3D] = []
		for r: Dictionary in data["ropes"]:
			if int(r["v"]) != kind:
				continue
			var top: Vector3 = v3(r["t"])
			var h: float = float(r["h"])
			for i: int in int(ceilf(h)):
				part.append(Transform3D(Basis(Vector3.UP, i * 1.3) * Basis.from_scale(Vector3(1, minf(1.0, h - i), 1)), top + Vector3.DOWN * i))
			tops.append(Transform3D(Basis(Vector3.UP, randf() * TAU), top))
			ends.append(Transform3D(Basis(Vector3.UP, randf() * TAU), top + Vector3.DOWN * h))
			_pillar(body, Transform3D(Basis.IDENTITY, top + Vector3.DOWN * h * 0.5), 0.035, h)
		var n: String = "rope" if kind == 0 else "vine"
		_multi(Models.get_mesh(n), part)
		_multi(Models.get_mesh(n + "_top"), tops)
		_multi(Models.get_mesh(n + "_end"), ends)


func _water() -> void:
	var tint: Dictionary = {"falls": [Vector3(0.36, 0.90, 0.84), Vector3(0.05, 0.32, 0.54)], "glow": [Vector3(0.30, 0.95, 0.72), Vector3(0.05, 0.36, 0.42)], "heart": [Vector3(0.46, 0.80, 1.0), Vector3(0.12, 0.24, 0.66)], "lava": [Vector3.ONE, Vector3.ONE]}
	for i: int in (data["water"] as Array).size():
		var w: Dictionary = data["water"][i]
		var lava: bool = int(w["lava"]) == 1
		var mt: ShaderMaterial = _shader("lava" if lava else "water")
		if not lava:
			mt.set_shader_parameter("shallow", tint[w["name"]][0])
			mt.set_shader_parameter("deep", tint[w["name"]][1])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = load("res://cave/water%d.res" % i)
		mi.material_override = mt
		add_child(mi)
		_group(mi, v3(w["c"]), 60.0)
		if lava:
			Sfx.place_loop(self, "loop_lava", Vector3(float(w["c"][0]), float(w["y"]) + 0.5, float(w["c"][2])), -5.0, 18.0)
	for f: Dictionary in data["falls"]:
		_fall(f, int(f["lava"]) == 1)


## The surface of the open sea, which is also the water of Home Cove. Moves along with you in big steps.
func _sea() -> void:
	_sea_top = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(300, 300)
	p.subdivide_width = 74
	p.subdivide_depth = 74
	_sea_top.mesh = p
	var m: ShaderMaterial = _shader("sea")
	var s: Dictionary = data["shore"]
	m.set_shader_parameter("shore", load("res://cave/shore.res"))
	m.set_shader_parameter("map", Vector4(float(s["x0"]), float(s["z0"]), float(s["w"]), float(s["d"])))
	_sea_top.material_override = m
	_sea_top.extra_cull_margin = 4.0
	add_child(_sea_top)
	# the pillar of water in the Heart of the Sea: swim up through it to leave
	var c: Array = data["pillar"]
	var mt: ShaderMaterial = _shader("waterfall")
	mt.set_shader_parameter("height", 17.0)
	mt.set_shader_parameter("up", -0.6)
	var cm: MeshInstance3D = MeshInstance3D.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 20:
		for y: int in 6:
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var a: float = TAU * (i + q.x) / 20.0
				var v: float = (y + q.y) / 6.0
				var r: float = float(c[2]) * (0.86 + 0.42 * pow(absf(v - 0.5) * 2.0, 3.0))
				st.set_uv(Vector2(0.25 + 0.5 * absf(((i + q.x) / 20.0) * 2.0 - 1.0) , v * 0.8))
				st.set_normal(Vector3(cos(a), 0, sin(a)))
				st.add_vertex(Vector3(cos(a) * r, -17.4 * v, sin(a) * r))
	cm.mesh = st.commit()
	cm.material_override = mt
	cm.position = Vector3(float(c[0]), -35.8, float(c[1]))
	add_child(cm)
	_group(cm, cm.position + Vector3.DOWN * 8.0, 60.0)
	Sfx.place_loop(self, "loop_fall", cm.position + Vector3.DOWN * 14.0, -10.0, 26.0)


## A waterfall (or lava) that comes out of the rock, bends over the lip, and ends in a ring of foam.
func _fall(f: Dictionary, lava: bool) -> void:
	var top: Vector3 = v3(f["p"])
	var h: float = top.y - float(f["b"])
	var d: Vector3 = v3(f["d"]).normalized()
	var wide: float = float(f["w"])
	var side: Vector3 = Vector3.UP.cross(d).normalized()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at: Callable = func(u: float, v: float) -> Vector3:
		var bulge: float = (0.42 if lava else 0.20) * cos((u - 0.5) * 2.8)
		if v < 0.0:   # inside the rock, running to the edge
			return side * (u - 0.5) * wide * 1.15 - d * float(f["k"]) * (-v) + Vector3.UP * (0.10 - 0.10 * (1.0 + v)) + d * bulge * (1.0 + v)
		if lava:      # thick and slow: wider at the foot, where it runs into the pool
			return side * (u - 0.5) * wide * (1.10 - 0.25 * sin(minf(1.0, v * 1.25) * PI) + 1.1 * maxf(0.0, v - 0.7) * 2.2) + d * (sqrt(v) * 0.45 + bulge + 2.2 * pow(maxf(0.0, v - 0.72) / 0.28, 2.0) * 0.55) + Vector3.DOWN * (h + 0.10) * v
		return side * (u - 0.5) * wide * (1.15 - 0.30 * minf(1.0, v * 5.0) + 0.42 * v) + d * (sqrt(v) * 0.60 + bulge) + Vector3.DOWN * h * v
	for y: int in range(-3, 14):
		for x: int in 6:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var v: float = (y + c.y) / (3.0 if y < 0 else 14.0)
				st.set_uv(Vector2((x + c.x) / 6.0, (v if v >= 0.0 else v * 0.10) * (h if lava else 1.0)))
				st.set_uv2(Vector2(1, 0))
				st.set_normal(d)
				st.add_vertex(at.call((x + c.x) / 6.0, v))
	var mt: ShaderMaterial = _shader("lava" if lava else "waterfall")
	if not lava:
		mt.set_shader_parameter("height", h)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	mi.position = top
	add_child(mi)
	_group(mi, top, 60.0)
	if lava:
		return
	var foot: Vector3 = Vector3(top.x, float(f["b"]) + 0.06, top.z) + d * 0.72
	var ring: SurfaceTool = SurfaceTool.new()   # foam
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 20:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var a: float = TAU * (i + c.x) / 20.0
			ring.set_uv(Vector2((i + c.x) / 20.0, c.y))
			ring.set_normal(Vector3.UP)
			ring.add_vertex((side * cos(a) * (wide * 0.62 + 0.75 * c.y) + d * sin(a) * (0.35 + 0.80 * c.y)) * (0.3 + 0.7 * c.y))
	var fi: MeshInstance3D = MeshInstance3D.new()
	fi.mesh = ring.commit()
	fi.material_override = _shader("foam")
	fi.position = foot
	add_child(fi)
	_group(fi, foot, 45.0)
	var spray: CPUParticles3D = CPUParticles3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.10
	sm.height = 0.20
	sm.radial_segments = 6
	sm.rings = 3
	var spm: StandardMaterial3D = StandardMaterial3D.new()
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.albedo_color = Color(0.90, 1.0, 1.0)
	sm.material = spm
	spray.mesh = sm
	spray.amount = int(10 + wide * 6)
	spray.lifetime = 0.8
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(absf(side.x) * wide * 0.55 + 0.1, 0.03, absf(side.z) * wide * 0.55 + 0.1)
	spray.direction = Vector3.UP + d * 0.5
	spray.spread = 40.0
	spray.initial_velocity_min = 0.7
	spray.initial_velocity_max = 2.0
	spray.gravity = Vector3(0, -6, 0)
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0, 0.4))
	shrink.add_point(Vector2(0.3, 1))
	shrink.add_point(Vector2(1, 0))
	spray.scale_amount_curve = shrink
	spray.position = foot
	add_child(spray)
	_group(spray, foot, 40.0)
	Sfx.place_loop(self, "loop_fall", foot + Vector3.UP * 0.5, -3.0 if wide > 2.0 else -13.0, 28.0 if wide > 2.0 else 10.0)
	_shaft(top + Vector3.UP * 0.4 + d * 1.6, h, 0.5, 2.2, Vector3(0.62, 0.90, 1.0))


# --- water, air and places ------------------------------------------------------

func _body(p: Vector3) -> int:
	var i: int = roundi((p.x - _blo.x) / _bcell)
	var j: int = roundi((p.y - _blo.y) / _bcell)
	var k: int = roundi((p.z - _blo.z) / _bcell)
	if i < 0 or j < 0 or k < 0 or i >= _bn[0] or j >= _bn[1] or k >= _bn[2]:
		return 255
	return _bodies[(i * _bn[1] + j) * _bn[2] + k]


## The place a point belongs to.
func zone_at(p: Vector3) -> String:
	if p.y < Trench.TOP:
		return trench.zone_at(p)
	var b: int = _body(p)
	if b == 254:
		return "heart" if p.y < -33.0 else "ruins"
	return "blue" if b == 255 else str(data["zones"][b])


## The five parts of the open sea count as one place when it comes to what is drawn.
func area_of(zone: String) -> String:
	return "sea" if zone in SEAS else ("trench" if zone in Trench.ZONES else zone)


## How high the water stands at p, or -INF where there is none.
func water_level(p: Vector3) -> float:
	var b: int = _body(p)
	if b >= 254:
		return 0.0
	return float(_levels.get(str(data["zones"][b]), 0.0))


func lava_level(p: Vector3) -> float:
	if p.y < -62.5 or p.y > -54.0 or p.z < 0.0:
		return -INF
	for w: Dictionary in data["water"]:
		if int(w["lava"]) == 1:
			var i: int = roundi((p.x - float(w["x0"])) / float(w["st"]))
			var j: int = roundi((p.z - float(w["z0"])) / float(w["st"]))
			if i >= 0 and j >= 0 and i < int(w["nx"]) and j < int(w["nz"]) and float(w["d"][i * int(w["nz"]) + j]) > 0.05:
				return float(w["y"])
	return -INF


func ground_sound(p: Vector3) -> String:
	if p.y < water_level(p):
		return "step_soil"
	return "step_soil" if _zone in ["cove", "glow"] or area_of(_zone) == "sea" else "step_rock"


func _shaft(top: Vector3, h: float, r0: float, r1: float, tint: Vector3) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 16:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var a: float = TAU * (i + c.x) / 16.0
			var r: float = lerpf(r0, r1, c.y)
			st.set_uv(Vector2((i + c.x) / 16.0, c.y))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a) * r - 0.30 * h * c.y * float(top.y > 0.0), -h * c.y, sin(a) * r - 0.22 * h * c.y * float(top.y > 0.0)))
	var mt: ShaderMaterial = _shader("shaft")
	mt.set_shader_parameter("tint", tint)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	mi.position = top
	add_child(mi)
	_group(mi, top + Vector3.DOWN * h * 0.6, 46.0)


# --- things people left behind ----------------------------------------------------

## A model that is solid the way models/solids.json says.
func built(model: String, xf: Transform3D, reach: float = 60.0) -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(Models.node(model))
	var sb: StaticBody3D = StaticBody3D.new()
	for q: Array in _solids.get(model, []):
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = Vector3(float(q[3]), float(q[4]), float(q[5]))
		cs.shape = b
		cs.transform = Transform3D(Basis(Vector3.UP, float(q[6])) * Basis(Vector3.BACK, float(q[7])), Vector3(float(q[0]), float(q[1]), float(q[2])))
		sb.add_child(cs)
	n.add_child(sb)
	add_child(n)
	n.global_transform = xf
	_group(n, xf.origin + Vector3.UP * 2.0, reach)
	return n


func _yaw(p: Vector3, turn: float, tilt: float = 0.0, roll: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(tilt, turn, roll)), p)


## The wreck, the sunken city and the island.
func _old_things() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var w: Vector3 = ground(Vector3(66, -10, -12), 30.0)
	wreck_front = built("wreck_front", _yaw(w + Vector3(-1.5, -0.5, -4.2), 0.35, 0.10, 0.16), 64.0)
	wreck_back = built("wreck_back", _yaw(w + Vector3(2.8, -0.7, 2.6), -0.18, -0.06, -0.14), 64.0)
	for i: int in 7:
		var a: float = i * 0.9 + 0.4
		var p: Vector3 = ground(w + Vector3(cos(a) * (7.0 + 0.8 * (i % 3)), 8, sin(a) * (8.0 + 0.9 * (i % 2))), 20.0)
		if i % 3 == 2:
			built("cannon", _yaw(p + Vector3.DOWN * 0.10, a * 2.0, 0.1), 34.0)
		elif i % 3 == 1:
			built("barrel", _yaw(p + Vector3.UP * 0.22, a, PI * 0.5 - 0.1), 34.0)
		else:
			_props([["plank_%d" % (i % 3), p, a]], 34.0)
	gate_y = ground(Vector3(12.6, -22, -78), 12.0).y
	var c: Vector3 = Vector3(8, gate_y, -78)
	built("gate_rim", _yaw(c, 0.0), 60.0)
	for i: int in 10:
		var a: float = i * TAU / 10.0 + 0.31
		var p: Vector3 = ground(c + Vector3(cos(a) * 10.6, 7, sin(a) * 10.6), 16.0) + Vector3.DOWN * 0.15
		built("column_%d" % [0, 0, 1, 0, 0, 2, 0, 1, 0, 0][i], _yaw(p, -a), 64.0)
		if i in [0, 3, 8]:      # lintels lie across two whole columns
			var b: float = a + TAU / 10.0
			var q: Vector3 = ground(c + Vector3(cos(b) * 10.6, 7, sin(b) * 10.6), 16.0) + Vector3.DOWN * 0.15
			built("lintel", Transform3D(Basis(Vector3((q - p).x, 0, (q - p).z).normalized(), Vector3.UP, Vector3((q - p).x, 0, (q - p).z).normalized().cross(Vector3.UP)), (p + q) * 0.5 + Vector3.UP * 5.66), 64.0)
	for s: Array in [["whaletail", Vector3(-6, 0, -66), 2.6], ["whaletail", Vector3(24, 0, -92), -0.6], ["wall", Vector3(22, 0, -68), 0.8], ["wall", Vector3(-9, 0, -84), 1.9], ["wall", Vector3(-3, 0, -95), 0.2], ["steps", Vector3(8, 0, -63), 0.0], ["column_1", Vector3(27, 0, -78), 0.3], ["column_2", Vector3(-12, 0, -74), 0.9], ["column_0", Vector3(18, 0, -99), 0.2]]:
		built(s[0], _yaw(ground((s[1] as Vector3) + Vector3(0, -14, 0), 24.0) + Vector3.DOWN * 0.25, float(s[2]), 0.0, 0.08 if s[0] == "whaletail" else 0.0), 60.0)
	for q: Dictionary in data["palms"]:
		built("palmtree", Transform3D(Basis(Vector3.UP, float(q["r"])) * Basis.from_scale(Vector3.ONE * float(q["s"])), v3(q["p"]) + Vector3.DOWN * 0.12), 90.0)


func _props(list: Array, reach: float) -> void:
	for a: Array in list:
		var n: MeshInstance3D = Models.node(a[0], a[1], Vector3(0, float(a[2]), 0))
		add_child(n)
		_group(n, a[1], reach)


## The rock floor under p, looking through mushrooms, ropes and boards.
func ground(p: Vector3, down: float = 8.0) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * down, 1)
	var skip: Array[RID] = []
	for i: int in 6:
		q.exclude = skip
		var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty():
			break
		if (h["collider"] as Node).name == "Cave":
			return h["position"]
		skip.append(h["rid"])
	return p


## Stands n on the floor below p, facing look.
func _put(n: Node3D, p: Vector3, look: Vector3, sink: float = 0.05) -> Node3D:
	var g: Vector3 = ground(p)
	if in_camp(p):
		for i: int in range(1, 25):   # on top of a boulder? step aside until it stands on the floor
			if g.y > 0.35 and g.y < 1.7:
				break
			g = ground(p + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.4 * sqrt(float(i)))
	(_camp_root if in_camp(p) else self).add_child(n)
	var z: Vector3 = Vector3(look.x - g.x, 0, look.z - g.z).normalized()
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), g - Vector3.UP * sink)
	return n


func in_camp(p: Vector3) -> bool:
	return p.y > -2.0 and p.y < 9.0 and Vector2(p.x - HOME.x, p.z - HOME.z).length() < 16.0


## A model standing on the ground, solid if it gets a box.
func _thing(model: String, p: Vector3, look: Vector3, size: float = 1.0, box: Vector3 = Vector3.ZERO) -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(Models.node(model, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * size))
	if box != Vector3.ZERO:
		Boards.solid(n, box * size, Vector3(0, box.y * 0.5 * size, 0))
	return _put(n, p, look, 0.03)


## Camp: the beach of Home Cove, under a hole in the roof. You start here, shop here and sell here.
func _camp() -> void:
	_shaft(Vector3(6.4, 15.0, 60.0), 14.6, 2.6, 4.2, Vector3(1.0, 0.92, 0.70))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mid: Vector3 = HOME + Vector3(0, 0, -1.0)
	var at: Callable = func(x: float, z: float) -> Vector3: return HOME + Vector3(x, 3.2, z)
	chute = Chute.new()
	_put(chute, at.call(5.6, -2.6), mid)
	shop = Shop.new()
	shop.world = self
	_put(shop, at.call(-5.8, -2.4), mid)
	_put(Boards.help(), at.call(3.0, 5.4), mid)
	_put(Boards.ore_chart(), at.call(8.6, 1.6), mid)
	var tune: Node3D = _put(Boards.tuning(), at.call(-8.4, 2.6), mid)
	_hz = tune.find_child("Hz", true, false)
	_put(Station.make("chest", self), at.call(-5.6, 5.4), mid)
	_put(Station.make("reset", self), at.call(-8.8, 5.8), mid)
	_whale(at.call(9.4, -6.2), mid)
	hunt = Hunt.new()
	hunt.world = self
	add_child(hunt)
	_put(hunt.board(), at.call(-1.6, 5.8), mid)
	for t: Array in [[-3.6, 8.4, 0], [6.4, 7.6, 2]]:
		_thing("tent_%d" % int(t[2]), at.call(t[0], t[1]), mid, 1.0, Vector3(1.4, 1.0, 1.9))
	for c: Array in [["crate", 8.2, -4.2, 0.60, 0.3], ["crate", 8.9, -3.3, 0.48, 1.0], ["cask", 4.2, -4.6, 1.0, 0.0], ["crate", -8.6, -3.2, 0.56, 0.4], ["cask", -4.0, -4.4, 1.0, 0.4], ["cask", 1.0, 7.6, 0.9, 0.0]]:
		var p: Vector3 = at.call(c[1], c[2])
		_thing(c[0], p, p + Vector3(sin(float(c[4])), 0, cos(float(c[4]))), c[3], Vector3(1.0, 0.95, 1.0) if c[0] == "crate" else Vector3(0.52, 0.66, 0.52))
	var fire: Vector3 = ground(at.call(3.8, 1.4))
	_thing("fire", at.call(3.8, 1.4), mid)
	for a: float in [0.2, 2.0, 5.0]:
		_thing("seat", Vector3(fire.x + cos(a) * 1.3, fire.y + 2.0, fire.z + sin(a) * 1.3), fire, 0.9, Vector3(0.96, 0.28, 0.28))
	Sfx.place_loop(self, "loop_fire", fire + Vector3.UP * 0.3, -6.0, 11.0)
	_flame(fire)
	for s: Array in [[Vector3(-11.6, 6.0, 60.4), [["Echo Falls", -1.0]]], [Vector3(11.6, 6.0, 60.4), [["Glow Grotto", 1.0]]], [Vector3(-49.5, -6.0, 76), [["Crystal Hall", 1.0]]], [Vector3(48, -14, 80), [["Ember Deep", 1.0]]]]:
		_put(Boards.signpost(s[1]), s[0], Vector3((s[0] as Vector3).x * 0.6, 0, 62 if in_camp(s[0]) else 70))
	_camp_buttons = get_tree().get_nodes_in_group("push_buttons")
	_spawn_gear()
	while wreck_back == null:
		await get_tree().physics_frame
	for i: int in 3:      # what was just built has to be solid before anything looks for a free place
		await get_tree().physics_frame
	shoals = Shoals.new()
	shoals.world = self
	shoals.player = player
	add_child(shoals)
	motes = Motes.new()
	motes.world = self
	motes.player = player
	add_child(motes)
	hunt.start()
	trench.build()
	for i: int in 3:
		await get_tree().physics_frame
	_life()
	_warm_up()
	ready_to_play = true


## Fish everywhere, and strings of bubbles here and there.
func _life() -> void:
	var spots: Dictionary = {}
	for list: String in ["digs", "clams", "chests"]:
		for d: Dictionary in data[list]:
			var p: Vector3 = v3(d["p"])
			var z: String = zone_at(p + Vector3.UP * 2.0)
			if not spots.has(z):
				spots[z] = []
			(spots[z] as Array).append(p)
	for d: Dictionary in trench.data["lamps"]:
		var z: String = trench.zone_at(v3(d["p"]))
		if not spots.has(z):
			spots[z] = []
		(spots[z] as Array).append(v3(d["p"]))
	shoals.fill(spots)
	var i: int = 0
	for d: Dictionary in data["flora"]:
		if d["m"] in ["coral_brain", "sponge_tube", "anemone"]:
			i += 1
			if i % 23 == 0 and float(d["p"][1]) > Trench.TOP:
				motes.vent(v3(d["p"]) + v3(d["n"]) * 0.25)


## The golden whale, once you could afford it.
func _whale(p: Vector3, look: Vector3) -> void:
	var w: Node3D = _thing("statue", p, look, 1.25, Vector3(0.62, 0.95, 0.60))
	var show: Callable = func() -> void:
		w.visible = Game.up("statue") > 0
		for c: Node in w.find_children("*", "CollisionShape3D", true, false):
			(c as CollisionShape3D).set_deferred("disabled", not w.visible)
	Game.changed.connect(show)
	show.call()


## While the picture is still dark, everything is drawn once, so nothing stutters when you see it for the first time.
func _warm_up() -> void:
	var all: Array[Material] = [MeshLib.material()]
	for n: String in ["cave", "water", "waterfall", "foam", "lava", "flame", "shaft", "sea", "deep", "fish", "motes"]:
		all.append(_shader(n))
	var flash: StandardMaterial3D = StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	all.append(flash)
	var hold: Node3D = Node3D.new()
	player.cam.add_child(hold)
	for i: int in all.size():
		var mi: MeshInstance3D = MeshInstance3D.new()
		var b: BoxMesh = BoxMesh.new()
		b.size = Vector3.ONE * 0.05
		mi.mesh = b
		mi.material_override = all[i]
		mi.position = Vector3(-0.35 + 0.07 * i, 0.0, -1.0)
		hold.add_child(mi)
	MeshLib.burst(hold, player.cam.global_position + Vector3(0, 0, -1), Vector3.UP, 4, Color(1, 0.9, 0.5), 0.02, 0.5)
	get_tree().create_timer(0.5).timeout.connect(hold.queue_free)


func _flame(at: Vector3) -> void:
	var flame: SurfaceTool = SurfaceTool.new()
	flame.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 3:
		var o: Vector3 = Vector3(cos(k * 2.1) * 0.08, 0, sin(k * 2.1) * 0.08) * float(k > 0)
		var big: float = [1.0, 0.62, 0.5][k]
		for i: int in 7:
			for y: int in 4:
				var r: Array[float] = [0.13, 0.17, 0.12, 0.055, 0.0]
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var a: float = TAU * (i + c.x) / 7.0
					var yy: int = y + int(c.y)
					flame.set_color(Color(yy / 4.0, 0, 0))
					flame.add_vertex((Vector3(cos(a) * r[yy], yy * 0.16, sin(a) * r[yy])) * big + o)
	var fi: MeshInstance3D = MeshInstance3D.new()
	fi.mesh = flame.commit()
	fi.material_override = _shader("flame")
	fi.position = at + Vector3.UP * 0.10
	_camp_root.add_child(fi)


# --- your things --------------------------------------------------------------

func _spawn_gear() -> void:
	for d: Dictionary in Game.gear_saved:
		var g: Gear = Gear.make(str(d["k"]))
		g.player = player
		add_child(g)
		g.fill_from(d)
		var s: String = str(d.get("s", ""))
		if s == "hand":
			s = "back" if g.kind == "bag" and Game.worn == null else "belt0"
		if s == "back" and g.kind == "bag" and Game.worn == null:
			g.to_back()
		elif s.begins_with("belt") and g.kind != "bag":
			var i: int = clampi(int(s.trim_prefix("belt")), 0, 1)
			if player.belt(i) != null:
				i = 1 - i
			if player.belt(i) == null:
				g.to_belt(i)
			else:
				g.global_position = player.spawn + Vector3(1, 0, -1)
		elif d.has("p"):
			var q: Array = d.get("q", [0, 0, 0, 1])
			g.global_transform = Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()), v3(d["p"]) + Vector3.UP * 0.02)
		else:
			g.global_position = player.spawn + Vector3(1, 0, -1)
	Game.gear_saved = []
	Game.changed.emit()


func _restart() -> void:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		(n as Gear).leave()
		n.queue_free()
	Game.worn = null
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if not (n as Loose).freeze:
			n.queue_free()
	_spawn_gear()
	Sfx.play("fanfare", player.spawn, 0.0, 0.0)
	player.go_home()


# --- every frame --------------------------------------------------------------

## Draws only the place you are in and the ones next to it, so the headset never works for things behind rock.
func _cull(head: Vector3) -> void:
	var here: String = area_of(_zone)
	var near: Array = NEXT.get(here, []) as Array
	var far: Dictionary = {}
	for n: String in near:
		for m: String in NEXT[n]:
			far[m] = true
	var own: float = 62.0 if here == "sea" and _under else (150.0 if here == "sea" else 64.0)
	for c: MeshInstance3D in _chunks:
		var d: float = ((c.get_meta("corner") as Vector3) + Vector3.ONE * 8.0).distance_to(head)
		var reach: float = 0.0
		for r: String in c.get_meta("rooms"):
			reach = maxf(reach, own if r == here else (52.0 if r in near else (30.0 if far.has(r) else 0.0)))
		c.visible = d < reach
	for g: Array in _groups:
		var r: String = g[3]
		var reach: float = minf(float(g[2]) + 6.0, 90.0 if r == here else (46.0 if r in near else (26.0 if far.has(r) else 0.0)))
		var d: float = (g[1] as Vector3).distance_to(head)
		(g[0] as Node3D).visible = d < reach and (g[4] == null or d < 15.0)
		if g[4] != null:
			(g[4] as Node3D).visible = d < reach and d >= 15.0
	_camp_root.visible = here == "cove" or (here in ["sea", "falls", "glow"] and head.distance_to(HOME) < 34.0)
	_sea_top.visible = here in ["sea", "cove"]
	_deep.visible = here in ["sea", "cove"]


## What the air or the water looks like at p, without waiting for it to glide there.
func _look_at_once(p: Vector3) -> void:
	_glide(p, 1.0)


func _glide(head: Vector3, k: float) -> void:
	var here: String = area_of(_zone)
	var mood: Array = MOOD.get(here, MOOD["cove"])
	var goal: Array
	if _under:
		var w: Array = WATER.get(_zone, WATER["reef"])
		goal = [(w[0] as Color).linear_to_srgb(), (w[1] as Color).linear_to_srgb(), (w[2] as Color).linear_to_srgb(), w[3], w[4], w[5]]
	else:
		var f: Color = mood[0]
		goal = [f, f.lightened(0.05), f.darkened(0.10), mood[1], mood[2], mood[5]]
		if here == "sea":
			goal[1] = Color(0.34, 0.62, 0.88)
	for i: int in 3:
		_haze[i] = _haze[i].lerp(goal[i], k)
	_thick = lerpf(_thick, goal[5], k)
	_key = _key.lerp(goal[3], k)
	_shade = _shade.lerp(goal[4], k)
	for i: int in 3:
		RenderingServer.global_shader_parameter_set(["haze_mid", "haze_up", "haze_down"][i], Vector3(_haze[i].r, _haze[i].g, _haze[i].b))
	RenderingServer.global_shader_parameter_set("haze_k", _thick)
	RenderingServer.global_shader_parameter_set("haze_under", 1.0 if _under else 0.0)
	env.background_color = _haze[0] if _under else _haze[0].darkened(0.62)      # a hole in the rock leads into the dark
	MeshLib.material().set_shader_parameter("key_color", _key)
	MeshLib.material().set_shader_parameter("shade_color", _shade)
	var sp: Color = mood[3] if not _under else Color(0.75, 0.98, 1.0)
	_speck_mat.albedo_color = _speck_mat.albedo_color.lerp(Color(sp.r, sp.g, sp.b, 0.34 if _under else 0.50), minf(1.0, k))
	_specks.gravity = Vector3(0, 0.02 if _under else float(mood[4]) * 0.5, 0)


func _process(dt: float) -> void:
	if player == null:
		return
	_t += dt
	var head: Vector3 = player.head_pos()
	var z: String = zone_at(head)
	if z != _zone:
		_zone = z
		Sfx.area(z)
		Game.saw_place(z)
		var here: bool = z == "cove"
		for b: Node in _camp_buttons:
			b.set_physics_process(here)
		if _hz:
			_hz.text = "screen: %d Hz" % Engine.physics_ticks_per_second
	var under: bool = head.y < water_level(head) - 0.02
	if under != _under:
		Sfx.under_water(under)
		_cull_t = 0.0
	_cull_t -= dt
	var k: float = 1.0 if under != _under else minf(1.0, dt * 1.6)
	_under = under
	if _cull_t <= 0.0:
		_cull_t = 0.12
		_cull(head)
	_glide(head, k)
	_deep.global_position = head
	_sea_top.global_position = Vector3(roundf(head.x / 4.0) * 4.0, 0, roundf(head.z / 4.0) * 4.0)
	_specks.global_position = head
