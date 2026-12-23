class_name Gear
extends RigidBody3D
## A tool, weapon or your duffel bag. It is a real thing: hold it, carry it on your belt or back, throw it, leave it lying around.
## It never comes back by itself: where you drop it, there it stays.

enum { LOOSE, HAND, BELT, BACK }
const SHOWN: int = 10
const K: float = 0.68        ## things are modelled life-size; this makes them fit the city
const BELT_AT: Array[Vector3] = [Vector3(-0.23, -0.36, 0.0), Vector3(0.23, -0.36, 0.0)]

var id: String = "duffel"
var info: Dictionary
var kind: String
var state: int = LOOSE
var hand: Hand = null
var locked: bool = false                 ## taken out with A or X: stays in your hand without squeezing
var side: int = 0                        ## which side of the belt
var stuff: Dictionary = {}               ## bags: what is inside, id -> how many
var order: Array[String] = []            ## ... newest kind last, so that one pours out first
var poured: int = 0
var player: Player
var _in_hand: Transform3D                ## how it sits in the hand
var _goal: Transform3D
var _vis: Node3D
var _body: MeshInstance3D
var _size: Vector3 = Vector3(0.50, 0.21, 0.26) * K
var _pieces: Array[MeshInstance3D] = []
var _next: float = 0.0
var _clinks: int = 0
var _stage: int = -1                     # how full the bag looks, 0 to 4
var _was: Vector3 = Vector3.INF
var _lay: Vector3 = Vector3.INF          # where it last came to rest
static var _bags: Dictionary = {}


static func make(what: String) -> Gear:
	var g: Gear = (load("res://scripts/gun.gd") as GDScript).new() if Game.GOODS[what]["kind"] == "gun" else Gear.new()
	g.id = what
	g.info = Game.GOODS[what]
	g.kind = g.info["kind"]
	return g


func _ready() -> void:
	add_to_group("gear")
	collision_layer = 2
	collision_mask = 1 | 8
	mass = 1.5
	continuous_cd = true
	linear_damp = 0.05
	angular_damp = 0.6
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_bump)
	_vis = Node3D.new()
	_vis.scale = Vector3.ONE * K
	add_child(_vis)
	_build()
	_apply()


## What it looks like and how big it is. Tools do their own.
func _build() -> void:
	if kind == "bag":
		_body = MeshInstance3D.new()
		_vis.add_child(_body)
		_solid(_size, Vector3.ZERO)
		for i: int in SHOWN:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.rotation = Vector3(i * 1.7, i * 2.3, i * 0.9)
			_vis.add_child(mi)
			_pieces.append(mi)
		refresh()


func _solid(s: Vector3, p: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = p
	add_child(cs)


func _apply() -> void:
	freeze = state != LOOSE
	visible = state != BACK


func _bump(o: Node) -> void:
	Loose.hits_somebody(self, o, 1.0)
	if o is Breakable and (get_meta("fast", Vector3.ZERO) as Vector3).length() > 2.5:
		(o as Breakable).shot_at(global_position, get_meta("fast"), (get_meta("fast") as Vector3).length() * 6.0)
	if _clinks < 4 and linear_velocity.length() > 0.8:
		_clinks += 1
		Sfx.play("thud_soft" if kind == "bag" else "thud_metal", global_position, clampf(linear_velocity.length() * 2.0 - 12.0, -12.0, 0.0), 0.12)


# --- where it is --------------------------------------------------------------

func leave() -> void:
	if Game.worn == self:
		Game.worn = null
	if hand != null:
		hand.gear = null
		hand = null
	locked = false


## Into a hand. drawn = taken from the belt with A or X, so it sits perfectly and stays without squeezing.
func hold(p: Hand, drawn: bool) -> void:
	var at: Transform3D = global_transform.orthonormalized()
	var from_back: bool = state == BACK
	leave()
	hand = p
	p.gear = self
	player = p.player
	state = HAND
	locked = drawn
	poured = 0
	_next = 0.15
	_clinks = 0
	var grip: Transform3D = p.hand_xf()
	if kind == "bag":
		# hangs from your hand by its handles, upright at first; tilt your hand to tilt it
		var f: Vector3 = -grip.basis.z
		f = Vector3(f.x, 0, f.z).normalized() if Vector2(f.x, f.z).length() > 0.2 else Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
		var b: Basis = Basis(f, Vector3.UP, f.cross(Vector3.UP))
		_goal = Transform3D(grip.basis.inverse() * b, Vector3.ZERO)
		_goal.origin = Vector3(0.03 if p.left else -0.03, -0.03, -0.01) * Game.m - _goal.basis * Vector3(0, float(_look()["hy"]) * K, 0)
		if from_back:
			at = Transform3D(b, p.pos + Vector3.DOWN * 0.1 * K)
		Sfx.play("leather", p.pos, -1.0)
	elif drawn:
		_goal = Transform3D.IDENTITY
		Sfx.play("tool_out", p.pos, -3.0)
	else:   # grabbed: keep the angle, slide the handle into the palm
		var along: float = clampf((at.affine_inverse() * p.palm()).z, -0.36, 0.10) if info.has("long") else 0.0
		var g: Transform3D = at
		g.origin += p.palm() - at * Vector3(0, 0, along)
		_goal = grip.affine_inverse() * g
		Sfx.play("tool_grab", p.pos, -3.0)
	_in_hand = grip.affine_inverse() * at
	_apply()
	p.buzz(0.5, 0.05)
	Game.dirty()


func drop(v: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	leave()
	state = LOOSE
	_apply()
	sleeping = false
	linear_velocity = v + Vector3.DOWN * 0.2
	angular_velocity = spin
	_clinks = 0
	Game.dirty()


func to_belt(s: int) -> void:
	leave()
	state = BELT
	side = s
	_apply()
	Sfx.play("tool_away", global_position, -4.0)
	Game.dirty()


func to_back() -> void:
	leave()
	state = BACK
	Game.worn = self
	_apply()
	Sfx.play("leather", global_position, -1.0)
	Game.changed.emit()
	Game.dirty()


## Follows your hand, belt or back. Called by the player once per picture.
func follow(dt: float) -> void:
	if state == HAND and hand == null:
		return
	match state:
		HAND:
			_in_hand = _in_hand.interpolate_with(_goal, 1.0 - exp(-24.0 * dt))
			global_transform = hand.hand_xf() * _in_hand
			_held(dt)
		BELT:
			var b: Basis = Basis(Vector3.UP, player.yaw)
			var tilt: Basis = Basis.from_euler(Vector3(0.10, PI, 1.2 if side == 0 else -1.2)) if info.has("long") else Basis.from_euler(Vector3(-1.2, PI, 0))
			global_transform = Transform3D(b * tilt, player.belt_pos(side))
		BACK:
			global_position = player.head_pos() + Basis(Vector3.UP, player.yaw) * (Vector3(0, -0.22, 0.16) * Game.m)


## Every picture while it is in your hand.
func _held(dt: float) -> void:
	if kind == "bag":
		_pour(dt)


func use_start() -> void:   ## trigger pulled
	pass


func use_end() -> void:     ## trigger let go
	pass


func _physics_process(_dt: float) -> void:
	set_meta("fast", linear_velocity)
	_was = Loose.keep_out_of_walls(self, _was) if state == LOOSE and not freeze and not sleeping else global_position


## If it ever slips out of the world it goes back to where it last lay, never to you.
func _process(_dt: float) -> void:
	if state != LOOSE:
		_lay = Vector3.INF
	elif global_position.y < -14.0:
		linear_velocity = Vector3.ZERO
		global_position = _lay + Vector3.UP * 0.05 if _lay != Vector3.INF else player.world.nearest_street(global_position)
	elif sleeping or linear_velocity.length() < 0.05:
		_lay = global_position


# --- bags ------------------------------------------------------------------------

func slots() -> int:
	return int(info.get("slots", 0))


func count() -> int:
	var n: int = 0
	for k: String in stuff.keys():
		n += int(stuff[k])
	return n


func room() -> int:
	return slots() - count()


func worth() -> int:
	var v: int = 0
	for k: String in stuff.keys():
		v += Game.value_of(k) * int(stuff[k])
	return v


## Puts pieces in. Gives back how many did not fit.
func put_in(what: String, n: int = 1) -> int:
	var k: int = mini(n, room())
	if k > 0:
		stuff[what] = int(stuff.get(what, 0)) + k
		order.erase(what)
		order.append(what)
		refresh()
		Game.changed.emit()
		Game.dirty()
	return n - k


func take_out(n: int = 1) -> Array:
	while not order.is_empty() and int(stuff.get(order[-1], 0)) <= 0:
		order.pop_back()
	if order.is_empty():
		return ["", 0]
	var what: String = order[-1]
	var k: int = mini(n, int(stuff[what]))
	stuff[what] = int(stuff[what]) - k
	if int(stuff[what]) <= 0:
		stuff.erase(what)
		order.pop_back()
	refresh()
	Game.changed.emit()
	Game.dirty()
	return [what, k]


## Everything inside is gone.
func empty() -> void:
	stuff = {}
	order = []
	refresh()


func mouth() -> Vector3:
	return global_transform * Vector3(0, _size.y * 0.5, 0)


func _pour(dt: float) -> void:
	var up: float = global_basis.y.normalized().y
	if up > 0.05 or stuff.is_empty():   # still above level
		_next = minf(_next, 0.10)
		return
	_next -= dt
	if _next > 0.0:
		return
	_next = lerpf(0.15, 0.045, clampf(-up * 1.2, 0.0, 1.0))   # steeper tips out faster
	spill(global_basis.y.normalized() * 0.9 + hand.world_vel * 0.6)


## Lets one piece fall out. A very full bag drops several at once, so there are never hundreds of loose things.
func spill(v: Vector3) -> Loose:
	var got: Array = take_out(maxi(1, ceili(count() / 45.0)))
	if got[0] == "":
		return null
	var l: Loose = Loose.make(got[0])
	l.count = got[1]
	get_parent().add_child(l)
	var r: Vector3 = Vector3(randf_range(-0.14, 0.14), 0, randf_range(-0.03, 0.03)) * K
	l.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), global_transform * (Vector3(0, _size.y * 0.5 + 0.04, 0) + r))
	l.linear_velocity = v
	l.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	poured += l.count
	Sfx.play("clack", l.global_position, -5.0, 0.2)
	if hand:
		hand.buzz(0.2, 0.02)
	return l


## The model that fits how full it is.
func _look() -> Dictionary:
	if _bags.is_empty():
		_bags = Models.json("bags")
	return _bags["duffel_%d" % maxi(0, _stage)]


func refresh() -> void:
	if kind != "bag" or _body == null:
		return
	var n: int = count()
	var stage: int = clampi(ceili(4.0 * n / slots()), 0, 4)
	if stage != _stage:
		_stage = stage
		_body.mesh = Models.get_mesh("duffel_%d" % stage)
	var look: Dictionary = _look()
	var show_n: int = 0 if n == 0 else clampi(ceili(float(n) / slots() * SHOWN) + 1, 2, mini(SHOWN, n + 1))
	for i: int in SHOWN:
		var p: MeshInstance3D = _pieces[i]
		p.visible = i < show_n and not order.is_empty()
		if p.visible:
			p.position = Vector3(-0.15 + 0.30 * fmod(i * 0.382, 1.0), float(look["h"]) * (0.10 + 0.10 * float(_stage) / 4.0) - 0.012 * (i % 3), -0.035 + 0.07 * fmod(i * 0.618, 1.0))
			p.mesh = Models.get_mesh("loot_" + order[maxi(0, order.size() - 1 - i % order.size())])


## The loose or held bag whose opening is closest to p.
static func bag_near(tree: SceneTree, p: Vector3, reach: float, not_in: Hand = null) -> Gear:
	var best: Gear = null
	for n: Node in tree.get_nodes_in_group("gear"):
		var g: Gear = n
		if g.kind == "bag" and g.state in [LOOSE, HAND] and (not_in == null or g.hand != not_in):
			var d: float = g.mouth().distance_to(p)
			if d < reach:
				reach = d
				best = g
	return best


## The thing a hand at p would grab: something lying around or on your belt.
static func nearest(tree: SceneTree, p: Vector3, reach: float) -> Gear:
	var best: Gear = null
	for n: Node in tree.get_nodes_in_group("gear"):
		var g: Gear = n
		if g.state == BACK or g.is_queued_for_deletion():
			continue
		var d: float = g.dist(p) + (0.05 if g.state == HAND else 0.0)
		if d < reach:
			reach = d
			best = g
	return best


func dist(p: Vector3) -> float:
	var l: Vector3 = global_transform.affine_inverse() * p
	if kind == "bag":
		var h: Vector3 = _size * 0.5
		return Vector3(maxf(absf(l.x) - h.x, 0.0), maxf(absf(l.y - 0.04 * K) - h.y - 0.06 * K, 0.0), maxf(absf(l.z) - h.z, 0.0)).length()
	return l.length()


# --- saving -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var d: Dictionary = {"k": id}
	match state:
		BACK: d["s"] = "back"
		BELT: d["s"] = "belt%d" % side
		HAND: d["s"] = "hand"
		_:
			var q: Quaternion = global_basis.get_rotation_quaternion()
			d["p"] = [snappedf(global_position.x, 0.01), snappedf(global_position.y, 0.01), snappedf(global_position.z, 0.01)]
			d["q"] = [snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)]
	if not stuff.is_empty():
		d["in"] = stuff
	return d


func fill_from(d: Dictionary) -> void:
	var s: Dictionary = d.get("in", {})
	for k: String in s.keys():
		if Game.has_item(k) and room() > 0:
			var n: int = mini(int(s[k]), room())
			if n > 0:
				stuff[k] = int(stuff.get(k, 0)) + n
				order.erase(k)
				order.append(k)
	refresh()
