class_name City
extends Place
## Puts the whole city together: houses, streets, sea, storm drains, light for day and night, and your hideout.
## Everything was built by tools/citygen.py; this file shows the right parts and answers questions like "is this water?".

const NEAR: float = 46.0        ## closer than this a block shows its windows, ledges and street furniture
const INK: float = 34.0         ## the thin outline is only drawn this close
const HOME: Vector3 = Vector3(-112.7, 0.72, -10.3)   ## in the hideout: where a new game starts, and where you wake up after dying
const HOME_FACING: float = 0.9
const PIECE: float = 5.5        ## the longest a solid box may be
const EDGE: float = 142.0       ## the sea ends here: you can't swim any further out

var data: Dictionary
var player: Player
var crowd: Crowd                        ## everybody who walks about here
var law: Law                            ## the police
var env: Environment
var rooms: Dictionary = {}              ## name -> Room, only drawn when you are close
var night: bool = false
var zone: String = ""
var _near: Dictionary = {}              # area -> parts with every detail
var _far: Dictionary = {}               # area -> simple parts for the distance
var _ink: Dictionary = {}               # area -> the thin outline
var _under: Array[MeshInstance3D] = []  # the drains
var _over: Array[Node3D] = []           # everything above ground that isn't in an area
var _mats: Dictionary = {}
var _sky: MeshInstance3D
var _cell: float = 32.0
var _cull_t: float = 0.0
var _wet: bool = false
var _t: float = 0.0
var _boxes: Array[RID] = []
var pieces: int = 0                     ## boxes you can touch
var _land: Rect2
var _beam: MeshInstance3D
var _beam_at: Vector3
var _pushed: float = 0.0


func v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ready() -> void:
	add_to_group("city")
	data = (load("res://city/city.json") as JSON).data
	_cell = float(data["cell"])
	var l: Array = data["land"]
	_land = Rect2(float(l[0]), float(l[1]), float(l[2]) - float(l[0]), float(l[3]) - float(l[1]))
	_materials()
	_show_city()
	_solids()
	_palms()
	_cars()
	_sky_and_air()
	_beacon()
	for n: String in data["rooms"].keys():
		var r: Room = Room.make(n, self)
		rooms[n] = r
		add_child(r)
	_closed_doors()
	add_child(Fx.new())
	crowd = Crowd.new()
	crowd.city = self
	add_child(crowd)
	law = Law.new()
	law.city = self
	add_child(law)
	set_night(Game.night)
	Game.night_changed.connect(set_night)
	_spawn_gear.call_deferred()


# --- building it --------------------------------------------------------------

func _shader(n: String, maps: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/%s.gdshader" % n)
	for k: String in maps.keys():
		m.set_shader_parameter(k, maps[k])
	return m


func _materials() -> void:
	var layers: Array[Image] = []   # the sixteen materials
	for i: int in 16:
		var img: Image = load("res://city/matter_%d.res" % i)
		if img.is_compressed() and not RenderingServer.has_os_feature("astc"):   # a desktop, for the tests
			img.decompress()
		layers.append(img)
	var matter: Texture2DArray = Texture2DArray.new()
	matter.create_from_images(layers)
	var clouds: Texture2D = load("res://city/sky.res")
	var top: Dictionary = {"top_day": load("res://city/top_day.res"), "top_night": load("res://city/top_night.res"), "roofs": load("res://city/roofs.res")}
	var under: Texture2D = load("res://city/drain_light.res")
	_mats["city"] = _shader("city", {"matter": matter, "clouds": clouds, "day_map": load("res://city/wall_day.res"), "night_map": load("res://city/wall_night.res")})
	_mats["ground"] = _shader("ground", {"matter": matter, "top_day": top["top_day"], "top_night": top["top_night"], "shore": load("res://city/shore.res")})
	_mats["props"] = _shader("prop", {"source": 1, "clouds": clouds})
	_mats["leaves"] = _shader("leaves", {"source": 1, "clouds": clouds, "leaves": load("res://city/leaves.res")})
	_mats["palms"] = _shader("palm", {"source": 2, "clouds": clouds})
	_mats["painted"] = _shader("painted", {"clouds": clouds, "top_day": top["top_day"], "top_night": top["top_night"], "roofs": top["roofs"]})
	_mats["shadow"] = _shader("shadow", {"top_day": top["top_day"]})
	_mats["ink"] = _shader("ink")
	_mats["ink_leaves"] = _shader("ink", {"cards": true})
	_mats["lines"] = _shader("lines")
	_mats["inside"] = _shader("prop", {"source": 3, "clouds": clouds})
	_mats["drain"] = _shader("room", {"matter": matter, "light_map": under})
	_mats["graffiti"] = _shader("graffiti", {"art": load("res://city/screen_graffiti.res"), "light_map": under})
	_mats["drainwater"] = _shader("drainwater", {"matter": matter})
	_mats["sea"] = _shader("sea", {"matter": matter, "clouds": clouds, "shore": load("res://city/shore.res")})
	_mats["sky"] = _shader("sky", {"clouds": clouds})
	_mats["room"] = _shader("room", {"matter": matter, "light_map": load("res://city/room_light.res")})
	var moving: ShaderMaterial = MeshLib.material()
	for k: String in top.keys():
		moving.set_shader_parameter(k, top[k])
	moving.set_shader_parameter("clouds", clouds)
	Glass.set_clouds(clouds)
	_mats["moving"] = moving


func _show_city() -> void:
	var city: Node3D = (load("res://city/city.scn") as PackedScene).instantiate()
	add_child(city)
	for c: Node in city.get_children():
		if not c is MeshInstance3D:
			continue
		var mi: MeshInstance3D = c
		var kind: String = mi.get_meta("kind")
		var key: Vector2i = mi.get_meta("key")
		match kind:
			"near", "far": mi.material_override = _mats["city"]
			"ground", "beach": mi.material_override = _mats["ground"]
			"farprops": mi.material_override = _mats["props"]
			"farleaves": mi.material_override = _mats["leaves"]
			"roomprops", "drainprops": mi.material_override = _mats["inside"]
			"roomlines": mi.material_override = _mats["lines"]
			_: mi.material_override = _mats[kind]
		match kind:
			"near": _list(_near, key).append(mi)
			"lines": _list(_ink, key).append(mi)
			"props", "leaves":
				_list(_near, key).append(mi)
				var ink: MeshInstance3D = MeshInstance3D.new()   # the same mesh once more, a pixel fatter
				ink.mesh = mi.mesh
				ink.material_override = _mats["ink" if kind == "props" else "ink_leaves"]
				add_child(ink)
				_list(_ink, key).append(ink)
			"far", "farprops", "farleaves": _list(_far, key).append(mi)
			"drain", "graffiti", "drainwater", "drainprops": _under.append(mi)
			"room", "roomprops", "roomlines":
				mi.visible = false
				mi.set_meta("room", data["room_names"][key.x])
				mi.add_to_group("room_meshes")
			_: _over.append(mi)


func _list(d: Dictionary, key: Vector2i) -> Array:
	if not d.has(key):
		d[key] = []
	return d[key]


## Thousands of boxes you can touch. One body per area, the boxes go straight to the physics engine.
func _solids() -> void:
	var r: Resource = load("res://city/solids.res")
	var b: PackedFloat32Array = r.get_meta("boxes")
	var areas: Dictionary = r.get_meta("areas")
	var shared: Dictionary = {}
	var o: int = 0
	for a: String in areas.keys():
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Solid_" + a.replace(",", "_").replace("-", "m")
		add_child(body)
		for i: int in int(areas[a]):
			var whole: Vector3 = Vector3(b[o + 3], b[o + 4], b[o + 5])
			var at: Transform3D = Transform3D(Basis(Quaternion(b[o + 6], b[o + 7], b[o + 8], b[o + 9]).normalized()), Vector3(b[o], b[o + 1], b[o + 2]))
			o += 10
			# the physics engine loses track of hands on boxes longer than about 8 metres, so big ones are laid in pieces
			var n: Vector3i = Vector3i((whole / PIECE).ceil()).max(Vector3i.ONE)
			var size: Vector3 = whole / Vector3(n)
			var k: Vector3i = Vector3i((size * 500.0).round())
			if not shared.has(k):
				var s: RID = PhysicsServer3D.box_shape_create()
				PhysicsServer3D.shape_set_data(s, size * 0.5)
				shared[k] = s
				_boxes.append(s)
			for x: int in n.x:
				for y: int in n.y:
					for z: int in n.z:
						PhysicsServer3D.body_add_shape(body.get_rid(), shared[k], at * Transform3D(Basis.IDENTITY, (Vector3(x, y, z) + Vector3.ONE * 0.5) * size - whole * 0.5))
						pieces += 1


func _exit_tree() -> void:
	for n: Node in find_children("Solid_*", "StaticBody3D", false, false):
		PhysicsServer3D.body_clear_shapes((n as StaticBody3D).get_rid())
	for s: RID in _boxes:
		PhysicsServer3D.free_rid(s)
	_boxes.clear()


func _palms() -> void:
	var by: Dictionary = {}
	for p: Dictionary in data["palms"]:
		var at: Vector3 = v3(p["p"])
		var key: Array = [Vector2i(floori(at.x / _cell), floori(at.z / _cell)), str(p["k"])]
		if not by.has(key):
			by[key] = []
		(by[key] as Array).append(p)
	for key: Array in by.keys():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Models.raw_mesh(key[1])
		mm.instance_count = (by[key] as Array).size()
		for i: int in mm.instance_count:
			var p: Dictionary = by[key][i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(p["r"])) * Basis.from_scale(Vector3.ONE * float(p["s"])), v3(p["p"])))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(float(p["l"][0]), float(p["l"][1]), float(p["l"][2]), float(p["l"][3])))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mats["palms"]
		add_child(mi)
		_list(_near, key[0]).append(mi)
		var ink: MultiMeshInstance3D = MultiMeshInstance3D.new()
		ink.multimesh = mm
		ink.material_override = _mats["ink"]
		add_child(ink)
		_list(_ink, key[0]).append(ink)


func _cars() -> void:
	var p: Parked = Parked.new()
	add_child(p)
	p.build(data["parked"], _cell, _mats["painted"], _mats["ink"], _mats["shadow"], func(k: Vector2i, n: Node3D) -> void: _list(_near, k).append(n), func(k: Vector2i, n: Node3D) -> void: _list(_far, k).append(n), func(k: Vector2i, n: Node3D) -> void: _list(_ink, k).append(n))


func _sky_and_air() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sky = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 310.0
	s.height = 620.0
	s.radial_segments = 32
	s.rings = 20
	_sky.mesh = s
	(_mats["sky"] as ShaderMaterial).render_priority = -10
	_sky.material_override = _mats["sky"]
	_sky.extra_cull_margin = 1000.0
	add_child(_sky)


## The turning light of the lighthouse.
func _beacon() -> void:
	for s: Dictionary in data["spots"]:
		if s["k"] == "beacon":
			_beam_at = v3(s["p"])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [0.0, PI]:
		for i: int in 8:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var a: float = TAU * (i + c.x) / 8.0
				var r: float = lerpf(0.5, 7.5, c.y)
				st.set_color(Color(1, 0.95, 0.75, 0.20 * (1.0 - c.y)))
				st.add_vertex(Basis(Vector3.UP, side) * Vector3(cos(a) * r, sin(a) * r * 0.6, -1.2 - 75.0 * c.y))
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	_beam = MeshInstance3D.new()
	_beam.mesh = st.commit()
	_beam.material_override = m
	_beam.position = _beam_at
	add_child(_beam)


## Doors and shop windows of places that aren't open yet.
func _closed_doors() -> void:
	for d: Dictionary in data["panes"] + data["doors"]:
		var place: Room = rooms.get(str(d["at"]))
		if place != null and place.ready_to_enter:
			continue
		var b: StaticBody3D = StaticBody3D.new()
		var size: Vector3 = Vector3(float(d["w"]), float(d["h"]), 0.06)
		Screens.box_on(b, size, Vector3(0, size.y * 0.5, 0))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = Glass.pane(size, true, str(d["at"]) in ["corner", "gas", "jewels", "guns", "clothes"])
		b.add_child(mi)
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, float(d["r"])), v3(d["p"]))
		_over.append(b)


# --- day and night --------------------------------------------------------------

func set_night(on: bool) -> void:
	night = on
	var k: float = 1.0 if on else 0.0
	for n: String in _mats.keys():
		(_mats[n] as ShaderMaterial).set_shader_parameter("night", k)
	Models.set_all("night", k)
	Glass.set_night(k)
	if crowd != null and crowd.is_node_ready():
		crowd.set_night(on)
	var haze: Color = Color(0.085, 0.10, 0.20) if on else Color(0.72, 0.88, 0.93)
	env.fog_light_color = haze
	env.background_color = haze
	env.fog_density = 0.0050 if on else 0.0042
	_beam.visible = on
	zone = ""


# --- questions about places ------------------------------------------------------

func on_land(p: Vector3) -> bool:
	return _land.has_point(Vector2(p.x, p.z))


func water_level(p: Vector3) -> float:
	if on_land(p):
		if p.y < -0.6:
			return float(data["drain"]["y"])
		for w: Dictionary in data["pools"]:
			var r: Array = w["r"]
			if p.x > float(r[0]) and p.x < float(r[2]) and p.z > float(r[1]) and p.z < float(r[3]):
				return float(w["y"])
		return -INF
	return float(data["sea"])


func ground_sound(p: Vector3) -> String:
	if p.y < -0.6:
		return "step_hard" if on_land(p) else "step_sand"
	for w: Array in data["walkways"]:
		if p.x > float(w[0]) and p.x < float(w[2]) and p.z > float(w[1]) and p.z < float(w[3]):
			return "step_wood"
	if p.z > 47.0 and p.y < 0.6:
		return "step_wood"
	if p.y < 0.35:
		for g: Array in data["grass"]:
			if p.x > float(g[0]) and p.x < float(g[2]) and p.z > float(g[1]) and p.z < float(g[3]):
				return "step_grass"
	return "step_hard"


func bounce_at(p: Vector3) -> float:
	for t: Array in data["tramps"]:
		if absf(p.x - float(t[0])) < 0.9 and Vector2(p.x - float(t[0]), p.z - float(t[2])).length() < 0.86 and p.y < float(t[1]) + 0.50 and p.y > float(t[1]) - 0.1:
			return 6.6
	return 0.0


func inside_solid(p: Vector3) -> bool:
	var q: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()


func bottom() -> float:
	return -14.0


## A free spot on the pavement closest to p, at head height.
func nearest_street(p: Vector3) -> Vector3:
	var ax: Array = data["ax"]
	var sz: Array = data["sz"]
	var spots: Array[Vector3] = []
	for s: float in [-4.1, 4.1]:
		for a: float in ax:
			for d: float in [0.0, -1.5, 1.5, -3.0, 3.0]:
				spots.append(Vector3(a + s, 0.70, clampf(p.z + d, float(sz[0]) - 4.1, float(sz[-1]) + 4.1)))
		for b: float in sz:
			for d: float in [0.0, -1.5, 1.5, -3.0, 3.0]:
				spots.append(Vector3(clampf(p.x + d, float(ax[0]) - 4.1, float(ax[-1]) + 4.1), 0.70, b + s))
	spots.sort_custom(func(u: Vector3, v: Vector3) -> bool: return u.distance_squared_to(p) < v.distance_squared_to(p))
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var c: CapsuleShape3D = CapsuleShape3D.new()
	c.radius = 0.24
	c.height = 0.74
	q.shape = c
	q.collision_mask = 1
	for t: Vector3 in spots:
		q.transform.origin = t + Vector3.DOWN * 0.18
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return t
	return HOME


## Which neighbourhood this is. Used for sounds and for what people do there.
func zone_at(p: Vector3) -> String:
	if p.y < -0.7 and on_land(p):
		return "drain"
	for n: String in rooms.keys():
		if (rooms[n] as Room).holds(p):
			return n
	if p.z > 46.0:
		return "beach"
	if p.x < -107.0 or p.x > 101.0 or p.z < -96.0:
		return "harbor"
	return "street"


# --- your things ------------------------------------------------------------------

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
				g.global_position = _at_your_feet()
		elif d.has("p"):
			var q: Array = d.get("q", [0, 0, 0, 1])
			g.global_transform = Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()), v3(d["p"]) + Vector3.UP * 0.02)
		else:
			g.global_position = _at_your_feet()
	Game.gear_saved = []
	Game.changed.emit()


## For something that was in your hand when you stopped playing and has no free place on you.
func _at_your_feet() -> Vector3:
	return player.head_pos() + Basis(Vector3.UP, player.yaw) * Vector3(0, -0.35, -0.35)


# --- every frame -------------------------------------------------------------------

## Close to an opening of the drains, so both worlds have to be drawn?
func _by_opening(p: Vector3, reach: float) -> bool:
	for h: Array in data["holes"]:
		if Vector2(p.x - float(h[0]), p.z - float(h[1])).length() < reach:
			return true
	return absf(p.x + 4.0) < reach and p.z > 53.0 - reach and p.z < 53.0 + reach * 1.6 or absf(p.z + 6.0) < reach and (absf(p.x + 117.5) < reach or absf(p.x - 108.5) < reach)


func _cull(head: Vector3) -> void:
	var below: bool = head.y < -0.7 and on_land(head)
	var both: bool = _by_opening(head, 15.0)
	var open: bool = not below or both
	for k: Vector2i in _near.keys():
		var mid: Vector2 = (Vector2(k) + Vector2(0.5, 0.5)) * _cell
		var d: float = maxf(absf(mid.x - head.x), absf(mid.y - head.z)) * 0.5 + mid.distance_to(Vector2(head.x, head.z)) * 0.5
		var close: bool = d < NEAR
		for n: Node3D in _near[k]:
			n.visible = open and close
		if _ink.has(k):
			for n: Node3D in _ink[k]:
				n.visible = open and d < INK
		if _far.has(k):
			for n: Node3D in _far[k]:
				n.visible = open and not close
	for n: Node3D in _over:
		n.visible = open
	for n: MeshInstance3D in _under:
		n.visible = below or both
	for n: Node in get_tree().get_nodes_in_group("room_meshes"):
		(n as MeshInstance3D).visible = open and (rooms[n.get_meta("room")] as Room).near
	_sky.visible = open


func _process(dt: float) -> void:
	if player == null:
		return
	_t += dt
	var head: Vector3 = player.head_pos()
	_sky.global_position = head
	_cull_t -= dt
	if _cull_t <= 0.0:
		_cull_t = 0.12
		_cull(head)
		var z: String = zone_at(head)
		if z != zone:
			zone = z
			Sfx.area(("drain" if z == "drain" else ("beach" if z in ["beach", "harbor"] else ("room" if z in rooms else "street"))) + ("_night" if night and z != "drain" and not z in rooms else ""))
	if _beam.visible:
		_beam.rotation.y = _t * 0.45
	var level: float = water_level(head)
	var under: bool = head.y < level - 0.02
	if under != _wet:
		_wet = under
		Sfx.under_water(under)
		env.fog_density = 0.10 if under else (0.0050 if night else 0.0042)
		env.fog_light_color = (Color(0.03, 0.14, 0.24) if night else Color(0.10, 0.58, 0.70)) if under else (Color(0.085, 0.10, 0.20) if night else Color(0.72, 0.88, 0.93))
	# the sea ends somewhere: you just can't get any further
	for i: int in [0, 2]:
		var lim: float = EDGE if i == 0 else EDGE - 8.0
		if absf(head[i]) > lim and player.velocity[i] * head[i] > 0.0:
			player.velocity[i] = 0.0
