class_name Aquarium
extends Node3D
## The big tank in camp. Catch small fish alive with the hand net, dip the net in, and they live here from then on.

const KINDS: Array[String] = ["f_sprat", "f_stripe", "f_sunny", "f_puffer", "f_parrot", "f_bass", "f_lantern", "f_moon", "f_gold", "f_jewel", "f_hatchet", "f_angler"]
const MOST: int = 3                   ## of each kind
const HALF: Vector3 = Vector3(1.32, 0.50, 0.42)      ## the water, seen from its middle
const MID: Vector3 = Vector3(0, 1.17, 0)

var player: Player
var _sign: Label3D
var _under: Label3D
var _mm: Dictionary = {}              # kind -> [MultiMeshInstance3D, material]
var _swim: Array[Dictionary] = []
var _t: float = 0.0
var _net_t: float = 2.0


func _ready() -> void:
	add_child(Models.node("aquarium"))
	Boards.solid(self, Vector3(3.1, 0.55, 1.25), Vector3(0, 0.275, 0))
	for z: float in [-0.56, 0.56]:
		Boards.solid(self, Vector3(3.1, 1.35, 0.06), Vector3(0, 1.17, z))
	for x: float in [-1.48, 1.48]:
		Boards.solid(self, Vector3(0.06, 1.35, 1.1), Vector3(x, 1.17, 0))
	var w: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3(2.92, 1.20, 1.08)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.16, 0.74, 0.92, 0.24)
	b.material = m
	w.mesh = b
	w.position = Vector3(0, 1.17, 0)
	w.visibility_range_end = 34.0
	add_child(w)
	for i: int in 5:
		var g: String = ["coral_finger", "grass_0", "coral_brain", "coral_fan", "anemone"][i]
		if ResourceLoader.exists("res://models/%s.res" % g):
			var one: MultiMesh = MultiMesh.new()      # these models are white and get their colour from the instance
			one.transform_format = MultiMesh.TRANSFORM_3D
			one.use_colors = true
			one.mesh = Models.get_mesh(g)
			one.instance_count = 1
			var h: float = one.mesh.get_aabb().size[one.mesh.get_aabb().size.max_axis_index()]
			one.set_instance_transform(0, Transform3D(Basis(Vector3.UP, i * 1.7) * Basis.from_scale(Vector3.ONE * (0.46 / h)), Vector3(-1.05 + 0.52 * i, 0.57, [0.12, -0.2, 0.18, -0.18, 0.1][i])))
			one.set_instance_color(0, [Color(1.0, 0.42, 0.36), Color(0.35, 0.95, 0.55), Color(1.0, 0.62, 0.85), Color(0.80, 0.42, 1.0), Color(1.0, 0.72, 0.30)][i])
			var n: MultiMeshInstance3D = MultiMeshInstance3D.new()
			n.multimesh = one
			n.visibility_range_end = 20.0
			add_child(n)
	_sign = MeshLib.text("AQUARIUM", 0.17, Color(1, 0.86, 0.46))
	_sign.position = Vector3(0, 2.06, 0.62)
	add_child(_sign)
	_under = MeshLib.text("", 0.092)
	_under.position = Vector3(0, 0.23, 0.645)
	add_child(_under)
	for k: String in KINDS:
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Models.get_mesh("loot_" + k)
		mm.instance_count = MOST
		for i: int in MOST:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(0, 0, 0, 0.07 + 0.29 * i))
		mm.visible_instance_count = 0
		mi.multimesh = mm
		var mt: ShaderMaterial = ShaderMaterial.new()
		mt.shader = load("res://scripts/fish.gdshader")
		mt.set_shader_parameter("len", float(Shoals.KINDS[k]["size"]))
		mt.set_shader_parameter("amp", 0.0)
		mi.material_override = mt
		mi.custom_aabb = AABB(Vector3(-1.6, 0.3, -0.8), Vector3(3.2, 1.8, 1.6))
		mi.visibility_range_end = 26.0
		add_child(mi)
		_mm[k] = [mi, mt]
	Game.restarted.connect(_fill)
	_fill()


func tank() -> Dictionary:
	if not (Game.story["deep"] as Dictionary).has("tank"):
		Game.story["deep"]["tank"] = {}
	return Game.story["deep"]["tank"]


func many() -> int:
	var n: int = 0
	for k: String in tank().keys():
		n += int(tank()[k])
	return n


func _fill() -> void:
	_swim.clear()
	for k: String in KINDS:
		var n: int = mini(MOST, int(tank().get(k, 0)))
		((_mm[k][0] as MultiMeshInstance3D).multimesh).visible_instance_count = n
		for i: int in n:
			_new(k, i, Vector3(randf_range(-1, 1), randf_range(-0.7, 0.8), randf_range(-0.8, 0.8)) * HALF)
	_write()


func _new(k: String, i: int, at: Vector3) -> void:
	_swim.append({"k": k, "i": i, "p": at, "v": Vector3(0.1, 0, 0), "to": at, "s": minf(1.0, 0.27 / float(Shoals.KINDS[k]["size"]))})


func _write() -> void:
	_under.text = "Bring me live fish! Take the net." if tank().is_empty() else ("All %d kinds. What a tank!" % KINDS.size() if tank().size() >= KINDS.size() else "%d of %d kinds live here" % [tank().size(), KINDS.size()])


func _process(dt: float) -> void:
	if player == null:
		return
	var far: float = player.head_pos().distance_to(global_position)
	if far > 26.0:
		return
	_t += dt
	for k: String in KINDS:
		(_mm[k][1] as ShaderMaterial).set_shader_parameter("clock", _t)
		(_mm[k][1] as ShaderMaterial).set_shader_parameter("key_color", Game.world._key)
		(_mm[k][1] as ShaderMaterial).set_shader_parameter("shade_color", Game.world._shade)
	for f: Dictionary in _swim:
		var p: Vector3 = f["p"]
		var to: Vector3 = f["to"]
		if p.distance_to(to) < 0.12:
			f["to"] = Vector3(randf_range(-1, 1), randf_range(-0.8, 0.9), randf_range(-0.8, 0.8)) * HALF
		var v: Vector3 = (f["v"] as Vector3).lerp((to - p).normalized() * 0.24, 1.0 - exp(-1.3 * dt))
		p = (p + v * dt).clamp(-HALF, HALF)
		f["v"] = v
		f["p"] = p
		var look: Vector3 = Vector3(v.x, v.y * 0.5, v.z)
		if look.length() > 0.01:
			((_mm[f["k"]][0] as MultiMeshInstance3D).multimesh).set_instance_transform(f["i"], Transform3D(Basis.looking_at(look.normalized(), Vector3.UP) * Basis.from_scale(Vector3.ONE * float(f["s"])), MID + p))
	_net_t -= dt
	if _net_t <= 0.0:
		_net_t = 2.0
		_keep_a_net()
	if far > 5.0:
		return
	for n: Node in get_tree().get_nodes_in_group("gear"):
		var g: Gear = n
		if g.kind == "net" and g.alive != "":
			var l: Vector3 = to_local(g.hoop())
			if absf(l.x) < 1.6 and absf(l.z) < 0.72 and l.y > 0.5 and l.y < 2.05:
				_take(g, l)


## There is always a net leaning here if you have none.
func _keep_a_net() -> void:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).kind == "net":
			return
	var g: Gear = Gear.make("net")
	Game.world.add_child(g)
	g.global_transform = global_transform * Transform3D(Basis.from_euler(Vector3(-0.05, 0.0, 0.0)) * Basis(Vector3.RIGHT, PI * 0.42), Vector3(1.05, 0.62, 0.86))
	g.freeze = true
	g.state = Gear.LOOSE


func _take(g: Gear, l: Vector3) -> void:
	var k: String = g.alive
	var have: int = int(tank().get(k, 0))
	if not KINDS.has(k):
		return
	if have >= MOST:
		if g.paw != null and _net_t > 1.9:
			g.paw.say("Enough of those!")
		return
	g.set_alive("")
	tank()[k] = have + 1
	((_mm[k][0] as MultiMeshInstance3D).multimesh).visible_instance_count = have + 1
	_new(k, have, l - MID)
	var pay: int = Game.value_of(k) * (4 if have == 0 else 1) + (20 if have == 0 else 0)
	Game.coins += pay
	Sfx.play("splash", global_transform * l, -2.0)
	Sfx.play("coin", global_position + Vector3.UP, -4.0)
	MeshLib.burst(Game.world, global_transform * l, Vector3.UP, 18, Color(0.85, 0.99, 1.0), 0.03, 1.4, -1.0, 0.9)
	if g.paw != null:
		g.paw.buzz(1.0, 0.15)
	Game.world.hunt.banner(Game.name_of(k).to_upper() if have == 0 else "ONE MORE", "+%d coins, and a new home" % pay, global_transform * Vector3(0, 2.6, 0.3), 3.0)
	_write()
	Game.done()
	if many() >= 3:
		Game.story["deep"]["tank3"] = true
		Game.world.hunt.check()
	if tank().size() >= KINDS.size() and not (Game.story["deep"] as Dictionary).has("tankfull"):
		Game.story["deep"]["tankfull"] = true
		Game.coins += 2500
		Game.done()
		get_tree().create_timer(3.2).timeout.connect(func() -> void: Game.world.hunt.banner("THE TANK IS FULL", "+2500 coins", global_transform * Vector3(0, 2.6, 0.3), 5.0))
