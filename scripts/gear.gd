class_name Gear
extends RigidBody3D
## A pickaxe, backpack or gadget. It is a real thing: hold it, carry it on your belt or back, throw it, leave it lying around.
## It never comes back by itself.

enum { LOOSE, HAND, BELT, BACK }
const SHOWN: int = 12
const BELT_AT: Array[Vector3] = [Vector3(-0.23, -0.36, 0.0), Vector3(0.23, -0.36, 0.0)]
const TAG_AT: Dictionary = {"bag1": Vector3(0, 0.030, 0.130), "bag2": Vector3(0, 0.030, 0.154), "bag3": Vector3(0, -0.090, 0.208), "bag4": Vector3(0, -0.100, 0.282)}

var id: String = "pick1"
var info: Dictionary
var kind: String
var state: int = LOOSE
var paw: Paw = null
var locked: bool = false                 ## taken out with A or X: stays in your hand without squeezing
var side: int = 0                        ## which side of the belt
var stuff: Dictionary = {}               ## backpacks: what is inside, id -> how many
var order: Array[String] = []            ## ... newest kind last, so that one pours out first
var poured: int = 0
var player: Player
var _in_hand: Transform3D                ## how it sits in the hand
var _goal: Transform3D
var _vis: Node3D
var _size: Vector3 = Vector3(0.3, 0.34, 0.2)
var _pieces: Array[MeshInstance3D] = []
var _tag: Label3D
var _next: float = 0.0
var _squash: float = 0.0
var _clinks: int = 0
var _bit: Node3D                         # the drill's spinning part
var _spin: float = 0.0
var _lamp: MeshInstance3D               # the detector's light
var signal_: float = 0.0                 ## how close the detector is to something buried, 0 to 1
var _hum: AudioStreamPlayer3D
var _tick: float = 0.0
var _fuse: float = -1.0
var _fuse_t: float = 0.0
var _rope: MeshInstance3D
var _tip: MeshInstance3D
var hook_state: int = 0                  ## 0 loaded, 1 flying out, 2 stuck in rock, 3 coming back
var hook_at: Vector3 = Vector3.ZERO
var _hook_to: Vector3 = Vector3.ZERO
var _hook_hit: bool = false
var caught: Array[Loose] = []            ## speargun: the fish on the spear
var _fly: Vector3 = Vector3.ZERO         # which way the spear is going, and how fast
var _gone: float = 0.0                   # how far it went
var _stuck: float = 0.0
var _pin: Vector3 = Vector3.ZERO         # where the spear sits in the king
var alive: String = ""                   ## hand net: the living fish in it
var _fish: MeshInstance3D
var _was: Vector3 = Vector3.INF


static func make(what: String) -> Gear:
	var g: Gear = Gear.new()
	g.id = what
	g.info = Game.GOODS[what]
	g.kind = g.info["kind"]
	return g


func _ready() -> void:
	add_to_group("gear")
	collision_layer = 2
	collision_mask = 1
	mass = 1.5
	continuous_cd = true
	linear_damp = 0.05
	angular_damp = 0.6
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_bump)
	_vis = Node3D.new()
	add_child(_vis)
	var body: MeshInstance3D = Models.node(info["model"])
	_vis.add_child(body)
	if info.has("size"):
		_vis.scale = Vector3.ONE * float(info["size"])
	match kind:
		"bag":
			var d: Dictionary = Models.json("bags")[info["model"]]
			_size = Vector3(d["w"], d["h"], d["d"])
			_solid(Vector3(_size.x * 1.05, _size.y, _size.z * 1.05), Vector3.ZERO)
			for i: int in SHOWN:
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.rotation = Vector3(i * 1.7, i * 2.3, i * 0.9)
				mi.scale = Vector3.ONE * minf(1.0, _size.x / 0.34)
				_vis.add_child(mi)
				_pieces.append(mi)
			_tag = MeshLib.text("", 0.042)
			_tag.position = TAG_AT[id]
			_vis.add_child(_tag)
			refresh()
		"pick":
			_solid(Vector3(0.05, 0.05, 0.60), Vector3(0, 0, -0.18))
			_solid(Vector3(0.07, 0.54, 0.09), Vector3(0, 0, -0.45))
		"drill":
			_solid(Vector3(0.11, 0.16, 0.44), Vector3(0, 0.02, -0.20))
			_bit = Models.node("drill_bit", Vector3(0, 0.022, -0.225))
			_vis.add_child(_bit)
		"hook":
			_solid(Vector3(0.08, 0.12, 0.32), Vector3(0, 0.0, -0.13))
			_tip = Models.node("hook_tip")
			_tip.top_level = true
			_tip.visible = false
			add_child(_tip)
			_rope = MeshLib.new().tube(Vector3.ZERO, Vector3(0, 0, -1), 0.010, 0.010, 5, MeshLib.matte(Color(0.80, 0.62, 0.36))).node()
			_rope.top_level = true
			_rope.visible = false
			add_child(_rope)
		"spear":
			_solid(Vector3(0.06, 0.12, 0.84), Vector3(0, 0.0, -0.24))
			_tip = Models.node("spear")
			add_child(_tip)
			_rope = MeshLib.new().tube(Vector3.ZERO, Vector3(0, 0, -1), 0.0035, 0.0035, 4, MeshLib.matte(Color(0.94, 0.96, 0.98))).node()
			_rope.top_level = true
			_rope.visible = false
			add_child(_rope)
			_load()
		"detector":
			_solid(Vector3(0.07, 0.10, 0.60), Vector3(0, 0.0, -0.16))
			_solid(Vector3(0.27, 0.05, 0.27), Vector3(0, -0.185, -0.66))
			_lamp = Models.node("detector_light")
			_lamp.visible = false
			_vis.add_child(_lamp)
		"scooter":
			_solid(Vector3(0.34, 0.34, 0.56), Vector3(-0.19, 0.01, -0.12))
			_bit = Models.node("scooter_prop", Vector3(-0.19, 0.01, 0.10))
			_vis.add_child(_bit)
		"net":
			_solid(Vector3(0.05, 0.05, 0.72), Vector3(0, 0, -0.14))
			_solid(Vector3(0.40, 0.05, 0.40), Vector3(0, 0, -0.66))
			_fish = MeshInstance3D.new()
			_fish.position = Vector3(0, -0.10, -0.68)
			add_child(_fish)
			set_alive(alive)
		"boom":
			_solid(Vector3(0.10, 0.10, 0.17) * float(info.get("size", 1.0)), Vector3.ZERO)
	_apply()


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
	for c: Node in find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers = Models.HANDS if state == HAND else 1


func _bump(_o: Node) -> void:
	if _clinks < 4 and linear_velocity.length() > 0.8:
		_clinks += 1
		Sfx.play("thud_soft" if kind == "bag" else "thud_metal", global_position, clampf(linear_velocity.length() * 2.0 - 12.0, -12.0, 0.0), 0.12)


# --- where it is --------------------------------------------------------------

func leave() -> void:
	if Game.worn == self:
		Game.worn = null
	if paw != null:
		paw.gear = null
		paw = null
	locked = false
	if kind == "spear":
		_load()
	else:
		_unhook()
	_drill_off()


## Into a hand. drawn = taken from the belt with A or X, so it sits perfectly and stays without squeezing.
func hold(p: Paw, drawn: bool) -> void:
	var at: Transform3D = global_transform.orthonormalized()
	var from_back: bool = state == BACK
	leave()
	paw = p
	p.gear = self
	player = p.player
	state = HAND
	locked = drawn
	poured = 0
	_next = 0.15
	_clinks = 0
	var hand: Transform3D = p.hand_xf()
	if kind == "bag":
		# hangs from your hand by the loop on top, upright at first; tilt your hand to tilt it
		var f: Vector3 = -hand.basis.z
		f = Vector3(f.x, 0, f.z).normalized() if Vector2(f.x, f.z).length() > 0.2 else Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
		var b: Basis = Basis(Vector3.UP.cross(-f), Vector3.UP, -f)
		_goal = Transform3D(hand.basis.inverse() * b, Vector3.ZERO)
		_goal.origin = Vector3(0.03 if p.left else -0.03, -0.03, -0.01) - _goal.basis * Vector3(0, _size.y * 0.5 + 0.045, -_size.z * 0.5)
		if from_back:
			at = Transform3D(b, p.pos + Vector3.DOWN * 0.1)
		Sfx.play("leather", p.pos, -1.0)
	elif drawn or kind in ["hook", "drill", "detector", "scooter", "spear", "net"]:
		_goal = Transform3D.IDENTITY
		_goal.origin = Vector3(0.0, 0.02, 0.0) if kind in ["hook", "drill"] else Vector3.ZERO
		if kind == "scooter" and p.left:
			_goal.origin.x = 0.38      # two handles: each hand takes its own
		Sfx.play("tool_out", p.pos, -3.0)
	else:   # grabbed: keep the angle, slide the handle into the palm
		var along: float = clampf((at.affine_inverse() * p.palm()).z, -0.36, 0.10) if kind == "pick" else 0.0
		var g: Transform3D = at
		g.origin += p.palm() - at * Vector3(0, 0, along)
		_goal = hand.affine_inverse() * g
		Sfx.play("tool_grab", p.pos, -3.0)
	_in_hand = hand.affine_inverse() * at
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
	if state == HAND and paw == null:
		return
	match state:
		HAND:
			_in_hand = _in_hand.interpolate_with(_goal, 1.0 - exp(-24.0 * dt))
			global_transform = paw.hand_xf() * _in_hand
			if kind == "bag":
				_pour(dt)
			elif kind == "hook":
				_hook(dt)
			elif kind == "spear":
				_spear(dt)
			elif kind == "drill":
				_drill(dt)
			elif kind == "detector":
				_detect(dt)
			elif kind == "scooter":
				_scoot(dt)
			elif kind == "net":
				_net(dt)
		BELT:
			var b: Basis = Basis(Vector3.UP, player.yaw)
			var tilt: Basis = Basis.from_euler(Vector3(0.10, PI, 1.2 if side == 0 else -1.2)) if kind == "pick" else Basis.from_euler(Vector3(-1.2, PI, 0))
			if kind == "spear":
				tilt = Basis.from_euler(Vector3(-0.42, PI, 0))
			elif kind in ["detector", "net"]:
				tilt = Basis.from_euler(Vector3(-0.30, PI, 0))      # hangs back along your hip, out of the way
			elif kind == "scooter":
				tilt = Basis.from_euler(Vector3(-0.25, PI, 0))
			global_transform = Transform3D(b * tilt, player.head_pos() + b * (BELT_AT[side] + _hang()))
		BACK:
			global_position = player.head_pos() + Basis(Vector3.UP, player.yaw) * Vector3(0, -0.22, 0.16)
	if _squash > 0.0:
		_squash = maxf(0.0, _squash - dt * 3.5)
		var w: float = sin(_squash * 18.0) * _squash * 0.12
		_vis.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)


## Long and big things hang a bit further back.
func _hang() -> Vector3:
	match kind:
		"detector", "net": return Vector3(0, -0.06, 0.34)
		"spear": return Vector3(-0.03 if side == 0 else 0.03, -0.02, 0.20)
		"scooter": return Vector3(-0.40 if side == 0 else 0.02, -0.04, 0.36)
	return Vector3.ZERO


func _physics_process(_dt: float) -> void:
	if state == LOOSE and not freeze:
		Loose.sink(self, _dt)
	_was = Loose.keep_out_of_rock(self, _was) if state == LOOSE and not freeze and not sleeping else global_position


func _process(dt: float) -> void:
	if _fuse >= 0.0:
		_burn(dt)
	if state == LOOSE:
		if global_position.y < -170.0:   # fell out of the world: the lost-and-found chest still has it
			freeze = true
			global_position = Vector3(0, -168, 0)
		if hook_state != 0 and kind == "hook":
			_unhook()


# --- backpacks -----------------------------------------------------------------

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
		_squash = 0.5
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


func full_bounce() -> void:
	_squash = 1.0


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
	spill(global_basis.y.normalized() * 0.9 + paw.world_vel * 0.6)


## Lets one piece fall out. A very full backpack drops several at once, so there are never hundreds of loose stones.
func spill(v: Vector3) -> Loose:
	var got: Array = take_out(maxi(1, ceili(count() / 45.0)))
	if got[0] == "":
		return null
	var l: Loose = Loose.make(got[0])
	l.count = got[1]
	get_parent().add_child(l)
	var r: Vector3 = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * _size.x * 0.22
	l.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), global_transform * (Vector3(0, _size.y * 0.5 + 0.04, 0) + r))
	l.linear_velocity = v
	l.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	l.free_t = 0.0
	l.counted = true
	poured += l.count
	Sfx.play("clack", l.global_position, -5.0, 0.2)
	if paw:
		paw.buzz(0.2, 0.02)
	return l


func refresh() -> void:
	if kind != "bag" or _tag == null:
		return
	var n: int = count()
	_tag.text = "%d/%d" % [n, slots()]
	_tag.modulate = Color(1.0, 0.62, 0.35) if n >= slots() else Color(1, 0.96, 0.86)
	var show_n: int = 0 if n == 0 else clampi(ceili(float(n) / slots() * SHOWN) + 1, 2, mini(SHOWN, n + 1))
	var level: float = lerpf(0.12, 0.44, clampf(float(n) / slots(), 0.0, 1.0)) * _size.y
	for i: int in SHOWN:
		var p: MeshInstance3D = _pieces[i]
		p.visible = i < show_n and not order.is_empty()
		if p.visible:
			var a: float = i * 2.4
			var r: float = sqrt((i + 0.5) / show_n) * 0.36
			p.position = Vector3(cos(a) * r * _size.x, level - 0.02 * (i % 3), sin(a) * r * _size.z)
			p.mesh = Models.get_mesh("loot_" + order[maxi(0, order.size() - 1 - i % order.size())])
			var big: Vector3 = p.mesh.get_aabb().size
			p.scale = Vector3.ONE * minf(minf(1.0, _size.x / 0.34), _size.x * 0.62 / big[big.max_axis_index()])      # a big fish does not stick out for a metre


## The loose or held backpack whose opening is closest to p.
static func bag_near(tree: SceneTree, p: Vector3, reach: float, not_in: Paw = null) -> Gear:
	var best: Gear = null
	for n: Node in tree.get_nodes_in_group("gear"):
		var g: Gear = n
		if g.kind == "bag" and g.state in [LOOSE, HAND] and (not_in == null or g.paw != not_in):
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
	match kind:
		"bag":
			var h: Vector3 = _size * 0.5
			return Vector3(maxf(absf(l.x) - h.x, 0.0), maxf(absf(l.y) - h.y - 0.05, 0.0), maxf(absf(l.z) - h.z, 0.0)).length()
		"pick":
			return minf(Vector3(l.x, l.y, l.z - clampf(l.z, -0.46, 0.12)).length(), Vector3(l.x, l.y - clampf(l.y, -0.25, 0.25), l.z + 0.45).length())
		"drill", "hook":
			return Vector3(l.x, l.y, l.z - clampf(l.z, -0.25, 0.04)).length()
		"spear":
			return Vector3(l.x, l.y, l.z - clampf(l.z, -0.55, 0.14)).length()
		"net":
			return Vector3(l.x, l.y, l.z - clampf(l.z, -0.46, 0.24)).length()
		"detector":
			return Vector3(l.x, l.y - clampf(-l.z * 0.28, 0.0, 0.18) * -1.0, l.z - clampf(l.z, -0.62, 0.22)).length()
		"scooter":
			return minf(l.length(), (l + Vector3(0.38, 0, 0)).length())
	return l.length()


# --- gadgets --------------------------------------------------------------------

func use_start() -> void:
	match kind:
		"boom":
			if _fuse < 0.0:
				_fuse = 3.2
				Sfx.play("fuse", global_position, 0.0)
				paw.buzz(0.7, 0.1)
		"hook":
			if hook_state == 0 or hook_state == 3:
				var from: Vector3 = global_transform * Vector3(0, 0.024, -0.28)
				var dir: Vector3 = -global_basis.z.normalized()
				var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 20.0, 1))
				_hook_hit = not hit.is_empty()
				_hook_to = hit["position"] if _hook_hit else from + dir * 20.0
				hook_at = from
				hook_state = 1
				Sfx.play("hook_fire", from, 0.0)
				paw.buzz(0.8, 0.08)


		"net":
			if alive != "":      # it swims away
				MeshLib.burst(get_parent(), hoop(), Vector3.UP, 10, Color(0.85, 0.99, 1.0), 0.022, 1.4, -1.0, 0.8)
				set_alive("")
				_tick = 1.0
				Sfx.play("pop", hoop(), -6.0)
		"spear":
			if not caught.is_empty() and hook_state == 0:      # a fish hangs on it: into the backpack
				paw.stow(caught[-1])
			elif hook_state == 0:
				_shoot()


func use_end() -> void:
	if kind == "hook" and hook_state in [1, 2]:
		hook_state = 3
		Sfx.play("hook_back", global_position, -4.0)


func _hook(dt: float) -> void:
	if hook_state == 0:
		return
	var muzzle: Vector3 = global_transform * Vector3(0, 0.024, -0.26)
	if hook_state == 1:
		hook_at = hook_at.move_toward(_hook_to, 48.0 * dt)
		if hook_at.distance_to(_hook_to) < 0.05:
			hook_state = 2 if _hook_hit else 3
			if _hook_hit:
				Sfx.play("hook_hit", hook_at, 2.0)
				MeshLib.burst(get_parent(), hook_at, (muzzle - hook_at).normalized(), 8, Color(0.6, 0.55, 0.55), 0.03, 2.5)
				paw.buzz(1.0, 0.1)
	elif hook_state == 3:
		hook_at = hook_at.move_toward(muzzle, 60.0 * dt)
		if hook_at.distance_to(muzzle) < 0.2:
			_unhook()
			return
	_tip.visible = true
	_rope.visible = true
	var d: Vector3 = hook_at - muzzle
	if d.length() > 0.05:
		var look: Basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
		_tip.global_transform = Transform3D(look, hook_at)
		_rope.global_transform = Transform3D(look * Basis.from_scale(Vector3(1, 1, d.length())), muzzle)


# --- the speargun ---------------------------------------------------------------

const LOADED: Vector3 = Vector3(0, 0.052, -0.02)


func _load() -> void:
	hook_state = 0
	for l: Loose in caught:
		if is_instance_valid(l) and not l.is_queued_for_deletion() and not l.in_hand:
			l.let_go(Vector3.ZERO)
	caught.clear()
	if _tip != null:
		_tip.top_level = false
		_tip.transform = Transform3D(Basis.IDENTITY, LOADED)
		_rope.visible = false


func _shoot() -> void:
	var from: Transform3D = global_transform.orthonormalized()
	hook_state = 1
	_gone = 0.0
	_fly = -from.basis.z * float(info["speed"]) + (player.velocity as Vector3) * 0.5
	_tip.top_level = true
	_tip.global_transform = from * Transform3D(Basis.IDENTITY, LOADED)
	Sfx.play("spear_fire", from.origin, 0.0, 0.05)
	paw.buzz(0.9, 0.08)
	if player.in_water:
		MeshLib.burst(get_parent(), from * Vector3(0, 0.05, -0.66), -from.basis.z, 6, Color(0.85, 0.99, 1.0), 0.016, 2.2, -0.8, 0.7)


## Flies straight, takes the fish with it, and the line pulls it back.
func _spear(dt: float) -> void:
	for i: int in range(caught.size() - 1, -1, -1):      # somebody took it off, or it went into the backpack
		if not is_instance_valid(caught[i]) or caught[i].is_queued_for_deletion() or caught[i].in_hand:
			caught.remove_at(i)
	var gun: Transform3D = global_transform.orthonormalized()
	var home: Transform3D = gun * Transform3D(Basis.IDENTITY, LOADED)
	if hook_state == 1:
		var wet: bool = _tip.global_position.y < Game.world.water_level(_tip.global_position)
		if not wet:
			_fly.y -= 9.0 * dt
		var a: Vector3 = _tip.global_transform * Vector3(0, 0, -0.62)
		var b: Vector3 = a + _fly * dt + _fly.normalized() * 0.18
		if _gone == 0.0:
			a = home * Vector3(0, 0, -0.30)      # also what is right in front of the gun
		var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
		if not h.is_empty():
			b = h["position"]
		var king: King = Game.world.trench.king
		if king != null and king.hit(a, b):      # the biggest fish of all: it does not come to you, you go with it
			for l: Loose in caught:
				if is_instance_valid(l):
					l.let_go(Vector3.ZERO)
			caught.clear()
			_pin = king.global_transform.affine_inverse() * Geometry3D.get_closest_point_to_segment(king.global_position, a, b).lerp(king.global_position, 0.35)
			hook_state = 4
			king.hook(self)
		for k: int in (int(info["most"]) - caught.size() if hook_state == 1 else 0):
			var f: Array = Game.world.shoals.hit(a, b)
			if f.is_empty():
				break
			_got(f)
		_tip.global_basis = Basis.looking_at(_fly.normalized(), Vector3.UP if absf(_fly.normalized().y) < 0.95 else Vector3.RIGHT)
		_tip.global_position += _fly * dt
		_gone += _fly.length() * dt
		if hook_state == 4:
			pass
		elif not h.is_empty():
			_tip.global_position = (h["position"] as Vector3) + _tip.global_basis.z * 0.74
			_stuck = 0.22
			hook_state = 2
			Sfx.play("hook_hit", h["position"], -8.0, 0.1, 1.5)
			MeshLib.burst(get_parent(), h["position"], h["normal"], 5, Color(0.70, 0.64, 0.58), 0.020, 1.8, 4.0, 0.6)
		elif caught.size() >= int(info["most"]) or _gone > float(info["reach"]):
			_stuck = 0.10
			hook_state = 2
	elif hook_state == 2:
		_stuck -= dt
		if _stuck <= 0.0:
			hook_state = 3
			Sfx.play("hook_back", global_position, -10.0, 0.05, 1.3)
	elif hook_state == 4:      # stuck in the king
		var king: King = Game.world.trench.king
		var at: Vector3 = king.global_transform * _pin
		_tip.global_position = at + _tip.global_basis.z.normalized() * 0.5
	elif hook_state == 3:
		var heavy: bool = not caught.is_empty() and float(Shoals.KINDS[caught[0].id]["size"]) > 0.6
		var to: Vector3 = home.origin - _tip.global_position
		_tip.global_position += to.limit_length((9.0 if heavy else 17.0) * (float(info["speed"]) / 30.0) * dt)
		_tip.global_basis = _tip.global_basis.orthonormalized().slerp(home.basis, 1.0 - exp(-(3.0 if to.length() > 1.5 else 16.0) * dt)).orthonormalized()
		_tick -= dt
		if _tick <= 0.0:
			_tick = 0.09
			paw.buzz(0.45 if heavy else 0.16, 0.05)
		if to.length() < 0.10:
			hook_state = 0
			_tip.top_level = false
			_tip.transform = Transform3D(Basis.IDENTITY, LOADED)
			Sfx.play("clack", home.origin, -4.0, 0.05, 1.2)
			paw.buzz(0.5, 0.05)
	_rope.visible = hook_state != 0
	if _rope.visible:
		var from: Vector3 = gun * Vector3(0, 0.040, -0.62)
		var d: Vector3 = _tip.global_position - from
		if d.length() > 0.02:
			_rope.global_transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, d.length())), from)
	for i: int in caught.size():
		var l: Loose = caught[i]
		var wriggle: float = 0.22 * sin(Time.get_ticks_msec() * 0.022 + i) * (1.0 if hook_state != 0 else 0.25)
		l.global_transform = Transform3D(_tip.global_basis.orthonormalized() * Basis(Vector3.UP, PI * 0.5 + wriggle), _tip.global_transform * Vector3(0, 0, -0.60 + 0.16 * i))


func _got(f: Array) -> void:
	var s: Shoals.Shoal = f[0]
	var l: Loose = Game.world.shoals.catch_fish(s, f[1])
	caught.append(l)
	Sfx.play("spear_hit", f[2], 2.0, 0.05, 0.75 if float(s.info["size"]) > 0.6 else 1.0)
	MeshLib.burst(get_parent(), f[2], Vector3.UP, 10, Color(0.85, 0.99, 1.0), 0.030, 1.8, -1.2, 0.9)
	paw.buzz(1.0, 0.14)


# --- the hand net: catches small fish alive, for the aquarium ----------------------

func set_alive(f: String) -> void:
	alive = f
	if _fish == null:
		return
	_fish.visible = f != ""
	if f != "":
		_fish.mesh = Models.get_mesh("loot_" + f)
		var big: Vector3 = _fish.mesh.get_aabb().size
		_fish.scale = Vector3.ONE * minf(1.0, 0.30 / big[big.max_axis_index()])


func hoop() -> Vector3:
	return global_transform * Vector3(0, 0, -0.65)


func _net(dt: float) -> void:
	var at: Vector3 = hoop()
	if alive != "":
		_fish.rotation = Vector3(0, 0.5 * sin(Time.get_ticks_msec() * 0.011), 0.25 * sin(Time.get_ticks_msec() * 0.017))
		_tick -= dt
		if _tick <= 0.0:
			_tick = randf_range(0.3, 1.2)
			paw.buzz(0.3, 0.04)
		_hook_to = at
		return
	if _hook_to.distance_to(at) > 2.0:
		_hook_to = at
	_tick -= dt
	var f: Array = Game.world.shoals.scoop(_hook_to, at, 0.24)
	_hook_to = at
	if f.is_empty() or _tick > 0.0:
		return
	var s: Shoals.Shoal = f[0]
	if float(s.info["size"]) > 0.6:
		_tick = 1.0
		paw.say("Too big!")
		return
	Game.world.shoals.take_fish(s, f[1])
	set_alive(s.kind)
	Sfx.play("splash", at, -8.0, 0.1, 1.5)
	Sfx.play("ok", at, -8.0)
	MeshLib.burst(get_parent(), at, Vector3.UP, 14, Color(0.85, 0.99, 1.0), 0.025, 1.6, -1.2, 0.9)
	paw.buzz(1.0, 0.12)
	paw.say(Game.name_of(s.kind) + "!", 1.8)
	Game.dirty()


func _unhook() -> void:
	hook_state = 0
	if _tip:
		_tip.visible = false
		_rope.visible = false


func _drill(dt: float) -> void:
	var on: bool = paw.trigger
	_spin = move_toward(_spin, 1.0 if on else 0.0, dt * (5.0 if on else 2.0))
	_bit.rotation.z -= _spin * 38.0 * dt
	if on and _hum == null:
		_hum = Sfx.loop_on(self, "loop_drill", -6.0)
	if _hum != null:
		_hum.pitch_scale = 0.6 + 0.5 * _spin
		_hum.volume_db = lerpf(-30.0, -7.0, _spin)
		if _spin <= 0.0:
			_drill_off()
	_tick -= dt
	if on and _spin > 0.6:
		var tip: Vector3 = global_transform * Vector3(0, 0.022, -0.44)
		if _tick <= 0.0:
			_tick = 0.13
			var ore: Ore = Ore.touching(get_tree(), tip, 0.06)
			if ore != null:
				ore.hit(float(info["damage"]), int(info["tier"]), tip)
				paw.buzz(0.9, 0.09)
			elif not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(paw.pos, tip, 1)).is_empty():
				MeshLib.burst(get_parent(), tip, (paw.pos - tip).normalized(), 4, Color(0.55, 0.48, 0.48), 0.025, 2.0)
				Sfx.play("hit_rock", tip, -14.0, 0.2, 1.4)
				paw.buzz(0.6, 0.09)
			else:
				paw.buzz(0.25, 0.09)


## Beeps, blinks and buzzes faster the closer it gets to a scroll in a rock, or to your red X.
func _detect(dt: float) -> void:
	var tip: Vector3 = global_transform * Vector3(0, -0.18, -0.66)
	var reach: float = float(info["reach"])
	var best: float = reach
	for n: Node in get_tree().get_nodes_in_group("digs"):
		var d: Dig = n
		if d.buried and d.marked:
			best = minf(best, d.global_position.distance_to(tip))
	for n: Node in get_tree().get_nodes_in_group("scrollrocks"):
		var r: ScrollRock = n
		if not r.broken:
			best = minf(best, r.global_position.distance_to(tip))
	signal_ = 1.0 - best / reach
	_tick -= dt
	_lamp.visible = _tick > 0.0 and _fuse_t > 0.0
	_fuse_t -= dt
	if signal_ > 0.0 and _tick <= 0.0:
		_tick = lerpf(1.25, 0.09, pow(signal_, 1.3))
		_fuse_t = minf(0.07, _tick * 0.6)
		Sfx.play("beep", tip, lerpf(-14.0, -5.0, signal_), 0.0, lerpf(0.75, 1.35, signal_))
		paw.buzz(lerpf(0.10, 0.8, signal_), 0.03)


## The sea scooter hums and spins; scripts/player.gd does the pulling.
func _scoot(dt: float) -> void:
	var on: bool = paw.trigger
	_spin = move_toward(_spin, 1.0 if on else 0.0, dt * 2.6)
	_bit.rotation.z -= _spin * 34.0 * dt
	if on and _hum == null:
		_hum = Sfx.loop_on(self, "loop_scooter", -8.0)
	if _hum != null:
		_hum.pitch_scale = 0.55 + 0.55 * _spin
		_hum.volume_db = lerpf(-34.0, -9.0, _spin)
		if _spin <= 0.0:
			_drill_off()
	_tick -= dt
	if _spin > 0.5 and _tick <= 0.0:
		_tick = 0.10
		paw.buzz(0.16, 0.05)
		if player != null and player.in_water:
			MeshLib.burst(get_parent(), global_transform * Vector3(-0.19, 0.01, 0.2), global_basis.z, 3, Color(0.80, 0.97, 1.0), 0.030, 1.6, -1.0, 0.8)


func _drill_off() -> void:
	_spin = 0.0
	if _hum != null:
		_hum.queue_free()
		_hum = null


func _burn(dt: float) -> void:
	_fuse -= dt
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.07
		MeshLib.burst(get_parent(), global_transform * Vector3(0, 0.06, -0.118), global_basis.y, 3, Color(1.0, 0.85, 0.4), 0.014, 1.6, 4.0, 0.4)
		_vis.scale = Vector3.ONE * float(info.get("size", 1.0)) * (1.0 + 0.05 * sin(_fuse * (50.0 - 10.0 * _fuse)))
	if _fuse <= 0.0:
		_fuse = -1.0
		var at: Vector3 = global_position
		var reach: float = info["reach"]
		if paw:
			paw.buzz(1.0, 0.3)
		leave()
		Sfx.play("boom", at, 8.0)
		for c: Array in [[26, Color(1.0, 0.72, 0.25), 0.11, 9.0], [18, Color(1.0, 0.95, 0.7), 0.08, 6.0], [22, Color(0.42, 0.38, 0.40), 0.14, 7.0]]:
			MeshLib.burst(get_parent(), at, Vector3.UP, c[0], c[1], c[2], c[3], 6.0, 0.9)
		for n: Node in get_tree().get_nodes_in_group("ores"):
			var o: Ore = n
			if not o.broken and o.global_position.distance_to(at) < reach:
				o.shatter()
		for n: Node in get_tree().get_nodes_in_group("loose") + get_tree().get_nodes_in_group("gear"):
			var r: RigidBody3D = n
			var d: Vector3 = r.global_position - at
			if n != self and not r.freeze and d.length() < reach:
				r.linear_velocity += (d.normalized() + Vector3.UP * 0.5) * 6.0 * (1.0 - d.length() / reach)
		if player:
			player.shove(at, reach)
		queue_free()
		Game.dirty()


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
