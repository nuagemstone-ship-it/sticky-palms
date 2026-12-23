class_name OldStone
extends Node3D
## The old stone in camp. It asks for one kind of ore. Drop that in its bowl and it gives you a treasure scroll.
## The rarer the ore, the better the treasure.

const BOWL: Vector3 = Vector3(0, 0.74, 0.22)

var player: Player
var _gem: Node3D
var _shown: String = ""
var _text: Label3D
var _t: float = 0.0
var _busy: float = -1.0
var _wait: float = 0.0


func _ready() -> void:
	add_child(Models.node("oldstone"))
	for q: Array in Models.json("solids")["oldstone"]:
		Boards.solid(self, Vector3(float(q[3]), float(q[4]), float(q[5])), Vector3(float(q[0]), float(q[1]), float(q[2])))
	var t: Label3D = MeshLib.text("TREASURE SCROLLS", 0.105, Color(1, 0.86, 0.46))
	t.position = Vector3(0, 1.755, -0.070)
	add_child(t)
	_text = MeshLib.text("", 0.090)
	_text.position = Vector3(0, 1.42, -0.090)
	_text.line_spacing = -8.0
	add_child(_text)
	_gem = Node3D.new()
	_gem.position = Vector3(0, 1.08, 0.06)
	add_child(_gem)
	Boards.near_only(self, 13.0)
	(get_child(0) as GeometryInstance3D).visibility_range_end = 0.0
	Game.changed.connect(_write)
	Game.restarted.connect(func() -> void: _busy = -1.0)
	_write()


## What it wants next: mostly the rarest ore your best pickaxe can break, sometimes the one below.
static func new_ask() -> Dictionary:
	var can: Array[String] = []
	var best: int = maxi(1, Game.best_tier())
	for o: String in Game.ORES.keys():
		if int(Game.ORES[o]["tier"]) <= best and not o.begins_with("heart_") and o != "scrollrock":
			can.append(o)
	can.sort_custom(func(a: String, b: String) -> bool: return Game.value_of(a) > Game.value_of(b))
	var old: String = str((Game.story["ask"] as Dictionary).get("id", ""))
	var k: int = 0 if can[0] != old and randf() < 0.75 else 1
	var id: String = can[mini(k, can.size() - 1)]
	return {"id": id, "n": [3, 3, 2, 2, 1][clampi(int(Game.ORES[id]["tier"]), 0, 4)], "have": 0}


## How good the scroll for this ore is.
static func worth(id: String) -> int:
	return clampi(int(Game.ORES[id]["tier"]), 1, 3)


func ask() -> Dictionary:
	var a: Dictionary = Game.story["ask"]
	if not a.has("id") or not Game.ORES.has(str(a["id"])):
		Game.story["ask"] = {"id": "amber", "n": 3, "have": 0} if int(Game.story["hunt"]) <= 6 else new_ask()
		a = Game.story["ask"]
	return a


func _write() -> void:
	var a: Dictionary = ask()
	var left: int = int(a["n"]) - int(a["have"])
	_text.text = "bring me\n%d  %s" % [left, str(Game.ITEMS[a["id"]]["name"]).to_lower()]
	if _shown != str(a["id"]):
		_shown = str(a["id"])
		for c: Node in _gem.get_children():
			c.queue_free()
		var m: MeshInstance3D = Models.node("loot_" + _shown)
		var b: AABB = m.mesh.get_aabb()
		var k: float = 0.26 / b.size[b.size.max_axis_index()]
		m.scale = Vector3.ONE * k
		m.position = -b.get_center() * k
		m.visibility_range_end = 13.0
		_gem.add_child(m)


func _process(dt: float) -> void:
	if player == null or player.head_pos().distance_to(global_position) > 13.0:
		return
	_t += dt
	_gem.rotation.y = _t * 0.9
	_gem.position.y = 1.08 + 0.02 * sin(_t * 1.7)
	_gem.visible = _busy < 0.0
	if _busy >= 0.0:
		_busy -= dt
		_wait -= dt
		if _wait <= 0.0:
			_wait = 0.16
			MeshLib.burst(get_parent(), global_transform * BOWL, Vector3.UP, 4, Color(0.42, 1.0, 0.90), 0.026, 1.8, 2.0, 0.7)
		if _busy < 0.0:
			_give()
		return
	if int(Game.story["owed"]) > 0 and get_tree().get_nodes_in_group("loose").filter(func(n: Node) -> bool: return n is Scroll).is_empty() and player.head_pos().distance_to(global_position) < 5.0:
		_busy = 0.8
		return
	for n: Node in get_tree().get_nodes_in_group("loose"):
		var l: Loose = n
		if l.in_hand or l is Scroll or l.is_queued_for_deletion():
			continue
		var p: Vector3 = global_transform.affine_inverse() * l.global_position - BOWL
		if Vector2(p.x, p.z).length() < 0.34 and p.y > -0.12 and p.y < 0.22:
			_took(l)
			return


func _took(l: Loose) -> void:
	var a: Dictionary = ask()
	var at: Vector3 = l.global_position
	if Game.base_id(l.id) != str(a["id"]):      # not this one: out it hops
		if l.freeze:
			return
		l.linear_velocity = global_basis * Vector3(randf_range(-0.5, 0.5), 3.0, 1.9)
		Sfx.play("no", at, -3.0)
		return
	a["have"] = int(a["have"]) + l.count
	l.collect()
	Sfx.play("grow", at, 0.0)
	Sfx.play("ok", at, -4.0)
	MeshLib.burst(get_parent(), at, Vector3.UP, 14, Game.color_of(str(a["id"])), 0.028, 2.4, 3.0, 0.9)
	if int(a["have"]) >= int(a["n"]):
		Game.story["owed"] = worth(str(a["id"])) + 1
		Game.story["ask"] = new_ask()
		_busy = 1.3
		_wait = 0.0
		Sfx.play("stone", global_position + Vector3.UP, 1.0)
	Game.done()


func _give() -> void:
	var at: Vector3 = global_transform * (BOWL + Vector3(0, 0.22, 0.04))
	var l: Scroll = Scroll.make_map(int(Game.story["owed"]) - 1, "")
	l.owed = true
	get_parent().get_parent().add_child(l)
	l.global_position = at
	l.linear_velocity = global_basis * Vector3(0, 2.6, 0.75)
	l.angular_velocity = Vector3(0.5, 2.5, 0.3)
	Sfx.play("found", at, 1.0, 0.0, 1.0 + 0.1 * l.tier)
	MeshLib.burst(get_parent(), at, Vector3.UP, 22, Color(1.0, 0.88, 0.5), 0.026, 2.8, 2.0, 1.1)
	Game.world.hunt.traded()
