class_name Hunt
extends Node3D
## The thread through the game: one hunt after another, each a bit further and deeper. The arrow on your left wrist points at it,
## the map in camp shows it, and it pays the moment it is done. After the last one there is always another buried treasure.

## kind: scroll = break one out of a rock, dig = the red X on your scroll, trade = give the old stone what it wants, fish = with the speargun, mine = pick up ore, get = pick up a thing, shelf = something on the shelf, heart, see = go there, gate, won, deep = a quest in the Midnight Trench
const LIST: Array[Dictionary] = [
	{"kind": "scroll", "say": "Break the scroll out of the\npale rock with your pickaxe", "pay": 40},
	{"kind": "dig", "zone": "reef", "say": "Dig at the red X\nin the Coral Gardens", "pay": 60},
	{"kind": "shelf", "say": "Put a treasure on\nthe shelf in camp", "pay": 50},
	{"kind": "mine", "item": "copper", "n": 6, "say": "Mine 6 pieces of copper", "pay": 60},
	{"kind": "fish", "item": "", "n": 3, "say": "Spear 3 fish\n(speargun from the shop)", "pay": 90},
	{"kind": "get", "item": "pearl", "n": 1, "say": "Take a pearl\nfrom a giant clam", "pay": 80},
	{"kind": "trade", "say": "Give the old stone in camp\nthe ore it asks for", "pay": 80},
	{"kind": "dig", "zone": "meadow", "say": "Dig at the red X\nin the Seagrass Meadow", "pay": 100},
	{"kind": "heart", "tone": "gold", "say": "Open the captain's chest\nin the Wreck", "pay": 200},
	{"kind": "see", "zone": "falls", "say": "Find Echo Falls", "pay": 100},
	{"kind": "mine", "item": "gold", "n": 5, "say": "Mine 5 pieces of gold\n(iron pickaxe)", "pay": 180},
	{"kind": "dig", "zone": "kelp", "say": "Dig at the red X\nin the Kelp Forest", "pay": 180},
	{"kind": "heart", "tone": "green", "say": "Break the green heart free\nin Glow Grotto (iron pickaxe)", "pay": 300},
	{"kind": "fish", "item": "f_grouper", "n": 1, "say": "Spear a big grouper\nby the Wreck or in the Kelp Forest", "pay": 240},
	{"kind": "dig", "zone": "wreck", "say": "Dig at the red X\nby the Wreck", "pay": 220},
	{"kind": "mine", "item": "frost", "n": 6, "say": "Mine 6 pieces of frostquartz", "pay": 260},
	{"kind": "heart", "tone": "violet", "say": "Break the violet heart free\nin Crystal Hall (crystal pickaxe)", "pay": 450},
	{"kind": "heart", "tone": "red", "say": "Break the red heart free\nin Ember Deep (crystal pickaxe)", "pay": 600},
	{"kind": "gate", "say": "Lay all four hearts on the\nstones in the Sunken City", "pay": 800},
	{"kind": "won", "say": "Dive through the gate and\ntouch the Heart of the Sea", "pay": 3000},
	{"kind": "see", "zone": "star", "say": "Dive through the hole under\nthe Heart of the Sea", "pay": 400},
	{"kind": "deep", "what": "sub", "say": "Bring the old submarine\nback to life (The Old Dock)", "pay": 800},
	{"kind": "deep", "what": "tank3", "say": "Bring 3 live fish to the\naquarium in camp (hand net)", "pay": 500},
	{"kind": "deep", "what": "whale", "say": "Pull the whale free\nin Whale Hollow", "pay": 1000},
	{"kind": "deep", "what": "beam", "say": "Wake the lighthouse and lead\nits light to the sun door", "pay": 1200},
	{"kind": "mine", "item": "aurora", "n": 4, "say": "Mine 4 aurora crystals\nin the trench (starheart pickaxe)", "pay": 900},
	{"kind": "deep", "what": "song", "say": "Play the five shells\ntheir own song back", "pay": 1200},
	{"kind": "deep", "what": "king", "say": "Spear the King of the Abyss\nand hold on tight", "pay": 2500},
	{"kind": "deep", "what": "run", "say": "Finish the Ring Run\n(GO button at the Old Dock)", "pay": 1000},
]
const FAR: Array[String] = ["reef", "meadow", "kelp", "wreck", "ruins"]

var world: World
var player: Player
var museum: Museum
var gate: Gate
var digs: Array[Dig] = []
var rocks: Array[ScrollRock] = []
var stone: OldStone
var chasing: int = -1                ## the X the arrow points at, -1 = none
var altars: Dictionary = {}          ## colour -> HeartOre
var captain: Chest
var _goal: Vector3 = Vector3.INF
var _goal_t: float = 0.0
var _map: Node3D
var _pin: Node3D
var _me: Node3D
var _hint: Label3D
var _pay: Label3D
var _arrow: Array[MeshInstance3D] = []
var _far: Array[Label3D] = []
var _banners: Array = []
var _busy: float = 0.0


func now() -> Dictionary:
	var i: int = int(Game.story["hunt"])
	if i < LIST.size():
		return LIST[i]
	var k: int = i - LIST.size()
	var pay: int = 200 + 40 * mini(k, 20)
	match k % 4:      # there is always something to do
		0: return {"kind": "trade", "say": "Give the old stone in camp\nthe ore it asks for", "pay": pay}
		2:
			var f: String = ["", "f_lantern", "f_angler", "f_bass", "f_ghost", "f_moon", "f_parrot", "f_ribbon"][(k / 4) % 8]
			var one: bool = f in ["f_moon", "f_angler", "f_ribbon"]
			return {"kind": "fish", "item": f, "n": 5 if f == "" else (1 if one else 2), "say": "Spear 5 fish" if f == "" else ("Spear a %s" if one else "Spear 2 %s") % {"f_lantern": "lanternfish", "f_bass": "kelp bass", "f_parrot": "parrotfish", "f_moon": "moonfish", "f_angler": "lampfish\nin the trench", "f_ribbon": "ribbonfish\nin the trench", "f_ghost": "ghost rays\nin the trench"}[f], "pay": pay * (2 if f in ["f_angler", "f_ghost", "f_ribbon"] else 1)}
		3:
			if k % 8 == 7:
				return {"kind": "mine", "item": "aurora", "n": 3, "say": "Mine 3 aurora crystals\nin the trench", "pay": pay * 2}
	return {"kind": "dig", "say": "Find a treasure scroll\nand dig at its red X", "pay": pay}


## Everything that is buried, locked or growing out there. Called once, when the rock is ready.
func start() -> void:
	player = world.player
	var seen: Dictionary = {}
	for d: Dictionary in world.data["digs"]:      # every third good spot has a rock with a scroll in it, the others can hide a treasure
		if not world.shoals._free(world.v3(d["p"]) + Vector3.UP * 0.95, 0.42) or not world.shoals._free(world.v3(d["p"]) + Vector3.UP * 1.5, 0.42):      # something built stands there: nobody could reach it
			continue
		var k: int = int(seen.get(d["z"], 0))
		seen[d["z"]] = k + 1
		if k % 3 == 1 and d["z"] != "cove":
			_rock_at(d["z"], world.v3(d["p"]), k * 1.7)
			continue
		var g: Dig = Dig.make(d["z"], player)
		world.add_child(g)
		g.global_position = world.v3(d["p"])
		digs.append(g)
	_rock_at("cove", world.ground(World.HOME + FIRST_ROCK, 6.0), 2.6)
	for m: Array in Game.story["maps"]:
		if int(m[0]) < digs.size():
			digs[int(m[0])].mark(true, int(m[1]))
	for c: Dictionary in world.data["clams"]:
		var g: Clam = Clam.make(player, float(c["r"]) * 2.0)
		world.add_child(g)
		g.global_transform = Transform3D(Basis(Vector3.UP, float(c["r"])) * Basis.from_scale(Vector3.ONE * float(c["s"])), world.v3(c["p"]) + Vector3.UP * 0.05)
	for c: Dictionary in world.data["chests"]:
		_chest(world.v3(c["p"]), float(c["r"]), c["z"])
	var w: Node3D = world.wreck_back
	captain = Chest.make("wreck", player, "captain")
	world.add_child(captain)
	captain.global_transform = w.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 2.62, 7.3))
	var glow: OmniLight3D = OmniLight3D.new()      # an old lamp still burns in the captain's cabin
	glow.light_color = Color(1.0, 0.74, 0.40)
	glow.light_energy = 1.6
	glow.omni_range = 5.0
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 24.0
	glow.distance_fade_length = 6.0
	w.add_child(glow)
	glow.position = Vector3(1.5, 3.5, 6.9)
	w.add_child(Models.node("lamp", Vector3(1.5, 2.60, 7.2)))
	_chest_at(w.global_transform * Transform3D(Basis(Vector3.UP, 0.5), Vector3(-1.1, 0.42, 4.2)), "wreck")
	_chest_at(world.wreck_front.global_transform * Transform3D(Basis(Vector3.UP, 2.4), Vector3(0.6, 0.42, -4.6)), "wreck")
	for a: Dictionary in world.data["altars"]:
		var p: Vector3 = world.ground(world.v3(a["p"]) + Vector3.UP * 1.0, 4.0)
		world.built("altar", Transform3D(Basis.IDENTITY, p), 48.0)
		var h: HeartOre = HeartOre.at_stone(a["c"])
		world.add_child(h)
		h.global_position = p + Vector3.UP * 1.18
		altars[a["c"]] = h
	gate = Gate.new()
	gate.world = world
	gate.player = player
	world.add_child(gate)
	gate.build(Vector3(8, world.gate_y, -78))
	museum = Museum.new()
	museum.player = player
	world._put(museum, World.HOME + Vector3(-11.0, 3.2, -1.0), World.HOME + Vector3(0, 0, -1), 0.03)
	var wall: Museum = Museum.new()
	wall.player = player
	wall.fish = true
	world._put(wall, World.HOME + Vector3(7.4, 3.2, 4.6), World.HOME + Vector3(0, 0, -1), 0.03)
	stone = OldStone.new()
	stone.player = player
	world._put(stone, World.HOME + Vector3(-2.7, 3.2, -5.6), World.HOME + Vector3(0, 0, -1), 0.04)
	Game.picked.connect(_picked)
	Game.discovered.connect(_seen)
	Game.changed.connect(func() -> void: _write())
	Game.restarted.connect(_again)
	for i: int in 2:
		var wr: Label3D = player.paws[i].watch
		var arr: MeshInstance3D = Models.node("arrow_hunt" if i == 0 else "arrow_home", wr.position + wr.basis.z * 0.024 - HandModel.FWD * 0.036)
		arr.layers = Models.HANDS
		wr.get_parent().add_child(arr)
		_arrow.append(arr)
		var f: Label3D = MeshLib.text("", 0.0120, Color(1.0, 0.80, 0.42) if i == 0 else Color(0.62, 1.0, 0.90))
		f.transform = wr.transform.translated_local(Vector3(0, -0.0205, 0))
		f.layers = Models.HANDS
		wr.get_parent().add_child(f)
		_far.append(f)
	_find_lost_hearts()
	_aim()
	_write()
	get_tree().create_timer(5.5).timeout.connect(func() -> void:      # the first thing you read: what to do, and where to look for the way
		if _busy <= 0.0:
			banner("YOUR HUNT", str(now()["say"]) + "\nThe orange arrow on your left wrist shows the way", Vector3.INF, 7.0))


const FIRST_ROCK: Vector3 = Vector3(1.9, 3.0, -4.6)      ## the very first scroll waits in sight of the camp


func _rock_at(zone: String, p: Vector3, turn: float) -> void:
	var r: ScrollRock = ScrollRock.make_rock(zone, player)
	world.add_child(r)
	r.global_transform = Transform3D(Basis(Vector3.UP, turn), p + Vector3.DOWN * 0.04)
	rocks.append(r)


func _chest(p: Vector3, turn: float, zone: String) -> void:
	if zone in Trench.ZONES:      # turned so that there is room to kneel in front of it
		for k: int in 9:
			var way: Vector3 = Basis(Vector3.UP, turn) * Vector3(0, 0, 1.15)
			if world.shoals._free(p + way + Vector3.UP * 0.95, 0.42) and world.shoals._free(p + way * 0.75 + Vector3.UP * 0.8, 0.30):
				break
			turn += TAU / 9.0
	_chest_at(Transform3D(Basis(Vector3.UP, turn), world.ground(p + Vector3.UP * 1.0, 4.0) + Vector3.DOWN * 0.04), zone)


func _chest_at(xf: Transform3D, zone: String) -> void:
	var c: Chest = Chest.make(zone, player)
	world.add_child(c)
	c.global_transform = xf


## A heart you had but left lying around grows back where you found it.
func _find_lost_hearts() -> void:
	for c: String in ["gold", "green", "violet", "red"]:
		if int((Game.story["hearts"] as Dictionary).get(c, 0)) != 1:
			continue
		var have: bool = false
		for n: Node in get_tree().get_nodes_in_group("gear"):
			have = have or (n as Gear).stuff.has("heart_" + c)
		if not have:
			(Game.story["hearts"] as Dictionary).erase(c)
			if c == "gold":
				(Game.story["chests"] as Dictionary).erase("captain")
				captain.open = false
				captain._a = 0.0
			else:
				var old: HeartOre = altars[c]
				var h: HeartOre = HeartOre.at_stone(c)
				world.add_child(h)
				h.global_position = old.global_position
				old.queue_free()
				altars[c] = h


func _again() -> void:
	for c: String in ["green", "violet", "red"]:
		(Game.story["hearts"] as Dictionary)[c] = 1
	(Game.story["hearts"] as Dictionary)["gold"] = 1
	_find_lost_hearts()
	gate._slide = 0.0
	for c: String in Gate.COLORS:
		(gate._spots[c][1] as Node3D).visible = false
	for d: Dig in digs:
		d.mark(false)
	_aim()
	_write()


# --- the hunt you are on ----------------------------------------------------------

## Chooses what the arrow points at.
func _aim() -> void:
	var h: Dictionary = now()
	_goal = Vector3.INF
	var me: Vector3 = player.head_pos()
	if world.trench.run != null and world.trench.run.on:      # in a race the arrow shows the next ring
		_goal = world.trench.run.goal()
		return
	chasing = _best_map(str(h.get("zone", "")) if h["kind"] == "dig" else "")
	if chasing >= 0:      # a map in your head goes first
		_goal = digs[chasing].global_position
		return
	match str(h["kind"]):
		"scroll", "dig":
			_goal = _near_rock(me)
		"trade":
			_goal = stone.global_position + Vector3.UP
			var a: Dictionary = stone.ask()
			if int(a["have"]) + _carried(str(a["id"])) < int(a["n"]):
				_goal = _near_ore(str(a["id"]), me)
		"fish":
			_goal = world.shoals.nearest(str(h["item"]), me)
			if not get_tree().get_nodes_in_group("gear").any(func(n: Node) -> bool: return (n as Gear).kind == "spear"):
				_goal = world.shop.global_position + Vector3.UP
		"mine":
			_goal = _near_ore(h["item"], me)
		"get":
			var best: float = 1e9
			for n: Node in get_tree().get_nodes_in_group("clams"):
				if (n as Clam).pearl != null and (n as Node3D).global_position.distance_to(me) < best:
					best = (n as Node3D).global_position.distance_to(me)
					_goal = (n as Node3D).global_position
		"shelf":
			_goal = museum.global_position + Vector3.UP
		"heart":
			_goal = captain.global_position if h["tone"] == "gold" else (altars[h["tone"]] as Node3D).global_position
		"see":
			_goal = world.trench.mid(h["zone"]) if h["zone"] in Trench.ZONES else world.v3(world.data["rooms"][h["zone"]]["c"])
		"deep":
			_goal = world.trench.goal(str(h["what"]))
		"gate":
			_goal = Vector3(8, world.gate_y + 1.0, -78)
			for c: String in Gate.COLORS:
				if int((Game.story["hearts"] as Dictionary).get(c, 0)) != 2:
					_goal = gate.spot(c)
					break
		"won":
			_goal = gate._great_at if me.y < -33.0 and me.z < -40.0 else Vector3(8, world.gate_y, -78)


func _near_ore(id: String, me: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for n: Node in get_tree().get_nodes_in_group("ores"):
		var o: Ore = n
		if o.id == id and not o.broken and world.area_of(world.zone_at(o.global_position)) != "heart" and (best == Vector3.INF or o.global_position.distance_to(me) < best.distance_to(me)):
			best = o.global_position
	return best


func _near_rock(me: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for n: Node in get_tree().get_nodes_in_group("loose"):      # one is lying around already
		if n is Scroll and (n as Scroll).spot < 0:
			return (n as Node3D).global_position
	for r: ScrollRock in rocks:
		if not r.broken and (best == Vector3.INF or r.global_position.distance_to(me) < best.distance_to(me)):
			best = r.global_position
	return best


## How many pieces of an ore you have with you.
func _carried(id: String) -> int:
	var n: int = 0
	for g: Node in get_tree().get_nodes_in_group("gear"):
		if (g as Gear).kind == "bag" and (g as Gear).state != Gear.LOOSE:
			for k: String in (g as Gear).stuff.keys():
				if Game.base_id(k) == id:
					n += int((g as Gear).stuff[k])
	for p: Paw in player.paws:
		if p.held != null and is_instance_valid(p.held) and Game.base_id(p.held.id) == id:
			n += p.held.count
	return n


# --- treasure maps ----------------------------------------------------------------

## A place on the paper map: -0.5 to 0.5 from left to right and from bottom to top.
static func map_at(p: Vector3) -> Vector3:
	return Vector3((p.x + 112.0) / 224.0 - 0.5, 0.5 - (p.z + 112.0) / 234.0, 0)


## You opened a scroll: picks the place, writes it down and puts the X there. tier = how good the treasure is at least.
func new_map(tier: int, from: String) -> int:
	var want: String = ""
	var i: int = int(Game.story["hunt"])
	for k: int in [i, i + 1]:      # the hunt you are on, or the one right after it, wants a treasure from somewhere
		if want == "" and k < LIST.size() and LIST[k]["kind"] == "dig" and (k == i or LIST[i]["kind"] in ["scroll", "trade"]):
			want = LIST[k]["zone"]
	for m: Array in Game.story["maps"]:
		if digs[int(m[0])].zone == want:
			want = ""
	if from in Trench.ZONES:
		return _new_picture(tier)
	if want == "":
		want = FAR.pick_random() if from == "" or from in ["cove", "falls", "glow", "vault"] or randf() < 0.5 else from
	var fit: Array[int] = []
	for k: int in digs.size():
		if digs[k].zone == want and not digs[k].marked:
			fit.append(k)
	if fit.is_empty():
		for k: int in digs.size():
			if not digs[k].marked and not digs[k].zone in Trench.ZONES:
				fit.append(k)
	var at: int = fit.pick_random()
	if i <= 1:      # the very first one lies close to the way out
		fit.sort_custom(func(a: int, b: int) -> bool: return digs[a].global_position.distance_to(Vector3(0, -12, 14)) < digs[b].global_position.distance_to(Vector3(0, -12, 14)))
		at = fit[0]
	(Game.story["maps"] as Array).append([at, tier])
	digs[at].mark(true, tier)
	if now()["kind"] == "scroll":
		_done(1.6)      # first you look at the map
	else:
		Sfx.play("discover", player.head_pos(), -6.0, 0.0)
		banner(["TREASURE MAP", "TREASURE MAP", "SILVER MAP", "GOLDEN MAP"][clampi(tier, 0, 3)], "%s\nThe orange arrow leads you to the red X" % World.NAMES[digs[at].zone])
	Game.done()
	_aim()
	_write()
	return at


## A scroll from the trench does not show the sea but a picture of the place. No arrow leads there.
func _new_picture(tier: int) -> int:
	var fit: Array[int] = []
	for k: int in digs.size():
		if digs[k].zone in Trench.ZONES and not digs[k].marked and ResourceLoader.exists(picture(k)):
			fit.append(k)
	if fit.is_empty():
		return -1
	var at: int = fit.pick_random()
	(Game.story["maps"] as Array).append([at, maxi(tier, 1)])
	digs[at].mark(true, maxi(tier, 1))
	Sfx.play("discover", player.head_pos(), -6.0, 0.0)
	banner("WHERE IS THIS?", "Somewhere in the trench a treasure lies at the red X.\nNo arrow this time. Keep the picture in your backpack.", Vector3.INF, 6.0)
	Game.done()
	return at


func picture(k: int) -> String:
	var p: Vector3 = digs[k].global_position
	return "res://cave/riddle_%d_%d.png" % [roundi(absf(p.x)), roundi(absf(p.z))]


## The closest X you have a map for, in the place the hunt is about if there is one.
func _best_map(zone: String) -> int:
	var best: int = -1
	var best_d: float = 1e9
	for m: Array in Game.story["maps"]:
		var k: int = int(m[0])
		if k >= digs.size() or digs[k].zone in Trench.ZONES:      # down there you get a picture, no arrow: find it yourself
			continue
		var d: float = digs[k].global_position.distance_to(player.head_pos()) + (0.0 if zone == "" or digs[k].zone == zone else 1000.0)
		if d < best_d:
			best_d = d
			best = k
	return best


func traded() -> void:
	if now()["kind"] == "trade":
		_done()


## The way there. Out of a cave or into one leads through its door first, so the arrow never points through 40 metres of rock without a hint.
func way_to(p: Vector3) -> Vector3:
	var a: String = world.area_of(world.zone_at(player.head_pos()))
	var b: String = world.area_of(world.zone_at(p))
	if a == "trench":
		return world.trench.way_to(p if b == a else (Vector3(8, -76, -78) if Game.story["won"] else world.trench.up_bell.global_position + Vector3.UP * 1.4))
	if b == "trench" and not Game.story["won"]:      # the bell in camp is the only way down until the floor of the Heart opens
		p = world.trench.down_bell.global_position + Vector3.UP * 1.4
		b = "cove"
	if a == b:
		return p
	var path: Array = _path(a, b)
	if path.size() < 2:
		return p
	var door: Vector3 = DOORS.get(path[0] + ">" + path[1], p)
	if player.head_pos().distance_to(door) < 3.5:
		door = DOORS.get(path[1] + ">" + path[2], p) if path.size() > 2 else p
	return door


## Where one place opens into the next.
const DOORS: Dictionary = {"sea>cove": Vector3(0, -7.5, 30), "cove>sea": Vector3(0, -7.0, 34), "cove>falls": Vector3(-16, 2.6, 63.6), "falls>cove": Vector3(-26, -3.2, 67.8), "cove>glow": Vector3(16, 2.6, 63.6), "glow>cove": Vector3(26, -3.6, 68),
	"falls>crystal": Vector3(-56, -9.6, 82), "crystal>falls": Vector3(-57, -25, 91), "crystal>ember": Vector3(-14, -45.5, 93), "ember>crystal": Vector3(-14, -45.5, 93), "glow>ember": Vector3(54, -25, 88), "ember>glow": Vector3(48, -36.5, 93.5), "crystal>vault": Vector3(-50, -31, 101.5), "vault>crystal": Vector3(-50, -31, 101.5),
	"sea>heart": Vector3(8, -28, -78), "heart>sea": Vector3(8, -40, -78), "falls>sea": Vector3(-56, -19, 55), "glow>sea": Vector3(56, -26, 58), "heart>trench": Vector3(8, -58, -78), "trench>heart": Vector3(8, -70, -78)}


func _path(a: String, b: String) -> Array:
	var from: Dictionary = {a: ""}
	var list: Array[String] = [a]
	while not list.is_empty():
		var c: String = list.pop_front()
		if c == b:
			var out: Array = [b]
			while from[out[0]] != "":
				out.push_front(from[out[0]])
			return out
		for k: String in DOORS.keys():
			var q: PackedStringArray = k.split(">")
			if q[0] == c and not from.has(q[1]):
				from[q[1]] = c
				list.append(q[1])
	return []


func dug(d: Dig) -> void:
	var k: int = digs.find(d)
	Game.story["maps"] = (Game.story["maps"] as Array).filter(func(m: Array) -> bool: return int(m[0]) != k)
	Game.done()
	if now()["kind"] == "dig":
		_done()
	else:
		_aim()
		_write()


func shelved() -> void:
	if now()["kind"] == "shelf":
		_done()


func _picked(id: String, n: int) -> void:
	if id.begins_with("tune_"):
		return
	var h: Dictionary = now()
	if id.begins_with("heart_") and int((Game.story["hearts"] as Dictionary).get(id.trim_prefix("heart_"), 0)) == 0:
		Game.story["hearts"][id.trim_prefix("heart_")] = 1
	if (h["kind"] in ["mine", "get", "fish"] and h["item"] == id) or (h["kind"] == "fish" and h["item"] == "" and Game.is_fish(id)):
		Game.story["count"] = int(Game.story["count"]) + n
		if int(Game.story["count"]) >= int(h["n"]):
			_done()
		else:
			Sfx.play("ok", player.head_pos(), -12.0)
			_write()
	check()


func _seen(z: String) -> void:
	if z != "cove" or int(Game.story["hunt"]) == 0:
		banner(World.NAMES[z], "a new place!   +15 coins" if z != "cove" else "welcome home")
	Sfx.play("discover", player.head_pos(), -4.0, 0.0)
	check()


## Some hunts may already be done when they come up: then they pay right away.
func check() -> void:
	if _busy > 0.0:
		return
	var h: Dictionary = now()
	match str(h["kind"]):
		"see":
			if (Game.story["seen"] as Dictionary).has(h["zone"]):
				_done()
		"heart":
			if int((Game.story["hearts"] as Dictionary).get(h["tone"], 0)) > 0:
				_done()
		"shelf":
			if not (Game.story["shelf"] as Dictionary).is_empty():
				_done()
		"gate":
			if Game.story["gate"]:
				_done()
		"won":
			if Game.story["won"]:
				_done()
		"deep":
			if (Game.story["deep"] as Dictionary).has(h["what"]) and (h["what"] != "sub" or int(Game.story["deep"]["sub"]) >= 3):
				_done()


func _done(wait: float = 0.0) -> void:
	var h: Dictionary = now()
	Game.coins += int(h["pay"])
	Game.story["hunt"] = int(Game.story["hunt"]) + 1
	Game.story["count"] = 0
	_busy = 3.2
	Game.done()
	Sfx.play("levelup", player.head_pos() + Vector3.UP * 0.3, -3.0, 0.0)
	Sfx.play("coin", player.head_pos(), -4.0)
	if wait > 0.0:
		get_tree().create_timer(wait).timeout.connect(banner.bind("HUNT DONE", "+%d coins" % int(h["pay"])))
	else:
		banner("HUNT DONE", "+%d coins" % int(h["pay"]))
	_aim()
	_write()
	get_tree().create_timer(3.4 + wait).timeout.connect(func() -> void: banner("NEXT", str(now()["say"])))


# --- what you see of it -------------------------------------------------------------

## Big words that hang in the world in front of you for a moment. They stay where they are; nothing is glued to your eyes.
func banner(big: String, small: String, at: Vector3 = Vector3.INF, secs: float = 3.6) -> void:
	var f: Vector3 = -player.cam.global_basis.z
	f.y *= 0.4
	var p: Vector3 = player.head_pos() + f.normalized() * 2.6 + Vector3.UP * 0.15 if at == Vector3.INF else at
	for b: Array in _banners:      # the last one makes room
		b[1] = minf(float(b[1]), 0.35)
	var n: Node3D = Node3D.new()
	add_child(n)
	n.global_position = p
	var to: Vector3 = p - player.head_pos()
	if Vector2(to.x, to.z).length() > 0.05:
		n.global_basis = Basis.looking_at(Vector3(to.x, to.y * 0.6, to.z), Vector3.UP)
	var a: Label3D = MeshLib.text(big, 0.22, Color(1.0, 0.86, 0.42))
	a.position.y = 0.13
	n.add_child(a)
	var c: Label3D = MeshLib.text(small, 0.115)
	c.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	c.position.y = -0.03
	n.add_child(c)
	for l: Label3D in [a, c]:
		l.no_depth_test = true
		l.render_priority = 20
		l.outline_render_priority = 19
	n.scale = Vector3.ONE * 0.01
	_banners.append([n, secs, 0.0])


## The map of the sea in camp: a red pin on your hunt, a small glowing crystal where you are, and what to do.
func board() -> Node3D:
	_map = Node3D.new()
	var wood: Color = Color(0.36, 0.17, 0.06)
	var m: MeshLib = MeshLib.new()
	m.box(MeshLib.at(Vector3(0, 0.98, -0.03)), Vector3(1.66, 1.70, 0.05), Color(0.24, 0.11, 0.05))
	for x: float in [-0.86, 0.86]:
		m.box(MeshLib.at(Vector3(x, 0.96, 0)), Vector3(0.10, 1.96, 0.12), wood)
	for y: float in [0.14, 1.84]:
		m.box(MeshLib.at(Vector3(0, y, 0.005)), Vector3(1.84, 0.10, 0.12), wood)
	_map.add_child(m.ink(0.010).node())
	Boards.solid(_map, Vector3(1.8, 1.9, 0.10), Vector3(0, 0.95, -0.02))
	var q: MeshInstance3D = MeshInstance3D.new()
	var pm: QuadMesh = QuadMesh.new()
	pm.size = Vector2(1.52, 1.52 * 234.0 / 224.0 * 0.86)
	q.mesh = pm
	var mt: StandardMaterial3D = StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_texture = load("res://cave/map.png")
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	q.material_override = mt
	q.position = Vector3(0, 1.095, 0.002)
	_map.add_child(q)
	_hint = MeshLib.text("", 0.078, Color(1, 0.96, 0.86))
	_hint.position = Vector3(-0.18, 0.285, 0.02)
	_hint.line_spacing = -6.0
	_map.add_child(_hint)
	_pay = MeshLib.text("", 0.105, Color(1.0, 0.84, 0.36))
	_pay.position = Vector3(0.62, 0.285, 0.02)
	_map.add_child(_pay)
	_pin = Models.node("xmark", Vector3.ZERO, Vector3(PI * 0.5, 0, 0), Vector3.ONE * 0.11)
	_map.add_child(_pin)
	_me = MeshLib.new().crystal(Vector3.ZERO, Vector3.UP, 0.075, 0.022, MeshLib.glow(Color(0.35, 0.95, 0.85), 0.5)).ink(0.004).node()
	_map.add_child(_me)
	return _map


func _on_map(p: Vector3) -> Vector3:
	return map_at(p) * Vector3(1.52, 1.52 * 234.0 / 224.0 * 0.86, 0) + Vector3(0, 1.095, 0.02)


func _write() -> void:
	if _hint == null:
		return
	var h: Dictionary = now()
	var s: String = str(h["say"])
	if chasing >= 0 and h["kind"] != "dig":
		s = "Treasure map: dig at the red X\nin %s" % World.NAMES[digs[chasing].zone]
	elif h["kind"] == "mine" or (h["kind"] == "fish" and int(h["n"]) > 1):
		s += "\n%d of %d" % [int(Game.story["count"]), int(h["n"])]
	_hint.text = s
	_pay.text = "+%d" % int(h["pay"])


func _process(dt: float) -> void:
	for b: Array in _banners:
		b[1] = float(b[1]) - dt
		b[2] = minf(1.0, float(b[2]) + dt * 4.5)
		var k: float = float(b[2])
		var s: float = (1.0 + 0.7 * pow(k - 1.0, 3.0) * 2.2 + 1.2 * pow(k - 1.0, 2.0)) * clampf(float(b[1]) * 3.5, 0.0, 1.0)
		var far: float = clampf((b[0] as Node3D).global_position.distance_to(player.head_pos()) / 2.6, 0.7, 2.6)
		(b[0] as Node3D).scale = Vector3.ONE * maxf(0.01, s * far)
		if float(b[1]) <= 0.0:
			(b[0] as Node).queue_free()
	_banners = _banners.filter(func(b: Array) -> bool: return float(b[1]) > 0.0)
	if player == null or _arrow.is_empty():
		return
	if _busy > 0.0:
		_busy -= dt
		if _busy <= 0.0:
			check()
	_goal_t -= dt
	var head: Vector3 = player.head_pos()
	if _goal_t <= 0.0:
		_goal_t = 0.5
		_aim()
		for i: int in 2:
			var to: Vector3 = _goal if i == 0 else World.HOME
			_far[i].text = "%d m" % roundi(head.distance_to(to)) if to != Vector3.INF else ""
		if world._zone == "cove" and _map != null:
			_pin.visible = _goal != Vector3.INF
			if _pin.visible:
				_pin.position = _on_map(world.trench.down_bell.global_position if _goal.y < Trench.TOP else _goal)      # the trench is not on this map: the bell takes you there
			_me.position = _on_map(head) + Vector3(0, 0, 0.01)
	for i: int in 2:
		var to: Vector3 = _goal if i == 0 else World.HOME + Vector3.UP
		if to == Vector3.INF:
			continue
		var a: MeshInstance3D = _arrow[i]
		var d: Vector3 = way_to(to) - a.global_position
		if d.length() > 0.3:
			var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
			a.global_basis = a.global_basis.orthonormalized().slerp(Basis.looking_at(d.normalized(), up), 1.0 - exp(-8.0 * dt))
