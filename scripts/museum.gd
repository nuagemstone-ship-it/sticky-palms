class_name Museum
extends Node3D
## The shelf in camp with a place for every treasure. Bring the first one of each kind here: it pays double and stays for everyone to see.

var player: Player
var _slots: Dictionary = {}
var _dark: StandardMaterial3D
var _text: Label3D
var _pop: Dictionary = {}


func _ready() -> void:
	add_child(Models.node("shelf"))
	for q: Array in Models.json("solids")["shelf"]:
		Boards.solid(self, Vector3(float(q[3]), float(q[4]), float(q[5])), Vector3(float(q[0]), float(q[1]), float(q[2])))
	_dark = StandardMaterial3D.new()
	_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dark.albedo_color = Color(0.09, 0.24, 0.28)
	var t: Label3D = MeshLib.text("TREASURES", 0.15, Color(1, 0.86, 0.46))
	t.position = Vector3(-0.55, 2.12, 0.05)
	add_child(t)
	_text = MeshLib.text("", 0.10)
	_text.position = Vector3(0.75, 2.11, 0.05)
	add_child(_text)
	for i: int in Game.TREASURE.size():
		var id: String = Game.TREASURE[i]
		var m: MeshInstance3D = Models.node("loot_" + id)
		var box: AABB = m.mesh.get_aabb()
		var s: float = minf(1.5, 0.30 / maxf(box.size.y, 0.05))
		m.scale = Vector3.ONE * s
		var at: Vector3 = Vector3(-1.25 + 0.50 * (i % 6), 0.48 + 0.50 * (2 - i / 6) - box.position.y * s, 0.02)
		m.position = at
		m.rotation.y = 0.35
		m.visibility_range_end = 14.0
		add_child(m)
		_slots[id] = m
	Game.changed.connect(_show)
	Game.restarted.connect(_show)
	_show()


func full() -> bool:
	return (Game.story["shelf"] as Dictionary).size() >= Game.TREASURE.size()


func _show() -> void:
	for id: String in _slots.keys():
		(_slots[id] as MeshInstance3D).material_override = null if (Game.story["shelf"] as Dictionary).has(id) else _dark
	_text.text = "%d / %d" % [(Game.story["shelf"] as Dictionary).size(), Game.TREASURE.size()]


func _process(dt: float) -> void:
	for id: String in _pop.keys():
		_pop[id] = float(_pop[id]) - dt * 1.6
		(_slots[id] as Node3D).rotation.y = 0.35 + maxf(0.0, float(_pop[id])) * TAU
		if float(_pop[id]) <= 0.0:
			_pop.erase(id)
	if player == null or player.head_pos().distance_to(global_position) > 5.0:
		return
	for n: Node in get_tree().get_nodes_in_group("loose"):
		var l: Loose = n
		if not Game.is_treasure(l.id) or l.is_queued_for_deletion() or (Game.story["shelf"] as Dictionary).has(l.id):
			continue
		var q: Vector3 = global_transform.affine_inverse() * l.global_position
		if absf(q.x) < 1.7 and q.y > 0.1 and q.y < 2.3 and q.z > -0.4 and q.z < 0.45:
			take(l)
			return


func take(l: Loose) -> void:
	for p: Paw in player.paws:
		if p.held == l:
			p.held = null
			p.buzz(0.8, 0.10)
	var id: String = l.id
	Game.story["shelf"][id] = true
	var pay: int = Game.value_of(id) * 2
	Game.coins += pay
	_pop[id] = 1.0
	var at: Vector3 = (_slots[id] as Node3D).global_position
	l.collect()
	Sfx.play("levelup", at, -2.0, 0.0, 1.1)
	Sfx.play("coin", at, -2.0)
	MeshLib.burst(self, at, global_basis.z + Vector3.UP, 26, Color(1.0, 0.86, 0.42), 0.030, 3.0, 5.0, 1.0)
	Game.done()
	Game.world.hunt.banner(Game.ITEMS[id]["name"], "on the shelf!   +%d coins" % pay, at + global_basis.z * 0.5 + Vector3.UP * 0.35)
	if full():
		Game.coins += 5000
		Game.world.hunt.banner("ALL TREASURES FOUND", "+5000 coins", global_transform * Vector3(0, 2.7, 0.6))
		Sfx.play("fanfare", at, 2.0, 0.0)
	Game.world.hunt.shelved()
