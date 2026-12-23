class_name Item
extends RigidBody3D
## Anything you can pick up. A solid body follows your hand and bumps into things; what you see sticks to the hand exactly.

enum { LOOSE, HELD, STORED }

static var all: Array[Item] = []
static var charges: Array[Item] = []

var id: String = ""
var d: Dictionary = {}
var state: int = LOOSE
var main: Paw = null
var second: Paw = null
var second_how: String = ""           ## "fore" steadies it, "rack" pulls the slide
var grip_at: Vector3 = Vector3.ZERO   ## where on the item the first hand is
var fore_at: Vector3 = Vector3.ZERO
var visual: Node3D
var stock: bool = false               ## one of the weapons on the ground: may have to be earned
var _tag: Label3D
var _one: MeshInstance3D               ## all of it as one model, while it lies at its place
var home: Transform3D = Transform3D.IDENTITY
var has_home: bool = false
var own_layer: int = 8                ## blades have their own, so bodies don't bounce off them
var shadow: float = 0.14
var idle: float = 0.0
var slot: int = -1
var player: Player
var kick: Vector3 = Vector3.ZERO      ## recoil: x sideways turn, y up turn (rad), z back (m)
var _kv: Vector3 = Vector3.ZERO
var _off: float = 0.0
var _tips: PackedVector3Array = PackedVector3Array()
var _hit_t: Dictionary = {}
var _clank: float = 0.0
var _whoosh: float = 0.0


static func make(id_: String) -> Item:
	var def: Dictionary = Arms.DATA[id_]
	var i: Item
	match def.get("type", "item"):
		"gun": i = Gun.new()
		"blade": i = Blade.new()
		"mag": i = Ammo.new()
		"bomb", "charge", "thruster", "balloon": i = Gadget.new()
		"force": i = Force.new()
		_: i = Item.new()
	i.id = id_
	i.d = def
	i._build()
	return i


func _build() -> void:
	collision_layer = own_layer
	collision_mask = 1 | 2 | 8
	mass = d.get("mass", 1.0)
	continuous_cd = true
	angular_damp = 0.6
	contact_monitor = true
	max_contacts_reported = 3
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.12
	physics_material_override = pm
	visual = Node3D.new()
	visual.top_level = true
	add_child(visual)
	for m: Array in d.get("models", [[id, Vector3.ZERO]]):
		var n: MeshInstance3D = Mat.node(m[0])
		n.position = m[1]
		n.name = str(m[0])
		visual.add_child(n)
	for b: Array in d.get("boxes", []):
		var cs: CollisionShape3D = CollisionShape3D.new()
		var s: BoxShape3D = BoxShape3D.new()
		s.size = b[0]
		cs.shape = s
		cs.position = b[1]
		add_child(cs)
	shadow = d.get("shadow", 0.16)


## Still has to be earned?
func locked() -> bool:
	return stock and not Game.free_all and int(d.get("price", 0)) > 0 and not Game.has(id)


func _pieces() -> Array:
	var l: Array = []
	for n: Node in visual.get_children():
		if n is MeshInstance3D and n.name != &"flame" and (n as MeshInstance3D).mesh != null:
			l.append([(n as MeshInstance3D).mesh.resource_name, (n as MeshInstance3D).position])
	return l


## Lying at its place it is drawn as one piece.
func _whole(on: bool) -> void:
	if not stock:
		return
	if _one == null:
		_one = MeshInstance3D.new()
		_one.mesh = Mat.merged(id, _pieces())
		_one.material_override = Mat.solid()
		_one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_one)
	_one.visible = on
	visual.visible = not on


## The price on the ground in front of it, as long as there is one.
func shop() -> void:
	_whole(true)
	if int(d.get("price", 0)) <= 0:
		return
	_tag = Mat.text("%d POINTS" % int(d["price"]), 0.13, Color(0.96, 0.72, 0.30))
	_tag.top_level = true
	add_child(_tag)
	_tag.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(home.origin.x, 0.014, roundf(home.origin.z * 100.0) / 100.0))
	_tag.global_position.z = get_parent().tag_z(id)
	Game.changed.connect(_show_tag)
	_show_tag()


func _show_tag() -> void:
	_tag.visible = locked()
	_one.material_override = Mat.shade() if locked() else Mat.solid()


func _buy(p: Paw) -> bool:
	if not locked():
		return true
	if Game.points < int(d["price"]):
		Sfx.play("no", p.pos, -2.0)
		p.buzz(0.7, 0.12)
		return false
	Game.points -= int(d["price"])
	Game.unlock(id)
	Sfx.play("buy", p.pos, 0.0, 0.0)
	p.buzz(0.8, 0.10)
	return true


## Organs of big and small bodies.
func scale_to(k: float) -> void:
	if is_equal_approx(k, 1.0):
		return
	for n: Node in visual.get_children():
		(n as Node3D).scale = Vector3.ONE * k
	for n: Node in get_children():
		if n is CollisionShape3D:
			(n as CollisionShape3D).scale = Vector3.ONE * k


## It starts inside a body: let it get out before it bumps into it.
func slip_out(who: Dummy) -> void:
	collision_mask = 1 | 8
	own_layer = 32
	collision_layer = 32
	await get_tree().create_timer(0.6, false, true).timeout
	# a body may be lying on it: becoming solid now would press it into the ground
	while state == LOOSE and _in_a_body():
		await get_tree().create_timer(0.4, false, true).timeout
	if state == LOOSE:
		collision_mask = 1 | 2 | 8
	own_layer = 8
	if collision_layer != 0:
		collision_layer = 8
	if is_instance_valid(who):
		who.wake()


func _in_a_body() -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 2
	for n: Node in get_children():
		if n is CollisionShape3D:
			q.shape = (n as CollisionShape3D).shape
			q.transform = (n as CollisionShape3D).global_transform
			if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				return true
	return false


func part(n: String) -> Node3D:
	return visual.get_node_or_null(n)


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)
	charges.erase(self)
	Hold.release(self)


# --- taking and leaving ------------------------------------------------------------------

## [how far p is from something you can hold here, which grip]
func reach(p: Paw, at: Vector3) -> Array:
	if not visible:
		return [INF, ""]
	var xf: Transform3D = visual.global_transform
	if state == HELD and main != null and main != p:
		if second != null and second != p:
			return [INF, ""]
		return _second_reach(at, xf)
	if state == HELD:
		return [INF, ""]
	var best: float = (xf * _nearest_grip(xf.affine_inverse() * at)).distance_to(at)
	return [best, "main"]


func _second_reach(at: Vector3, xf: Transform3D) -> Array:
	if d.has("handle"):
		return [(xf * _nearest_grip(xf.affine_inverse() * at)).distance_to(at) + 0.02, "fore"]
	return [INF, ""]


## Handles can be held anywhere along them, everything else at its grip.
func _nearest_grip(local: Vector3) -> Vector3:
	if d.has("handle"):
		var h: Vector2 = d["handle"]
		return Vector3(0, 0, clampf(local.z, h.x, h.y))
	return Vector3.ZERO


func take(p: Paw, how: String) -> void:
	if not _buy(p):
		return
	if how != "main":
		second = p
		second_how = how
		p.item = self
		fore_at = _nearest_grip(visual.global_transform.affine_inverse() * p.shown())
		p.buzz(0.4, 0.04)
		Sfx.play("grab", p.pos, -7.0)
		return
	if main != null and main != p:
		main.item = null
	if slot >= 0 and player != null:
		player.slots[slot] = null
		slot = -1
	player = p.player
	main = p
	second = null
	state = HELD
	p.item = self
	freeze = false
	idle = 0.0
	_whole(false)
	grip_at = _nearest_grip(visual.global_transform.affine_inverse() * p.shown())
	gravity_scale = 0.0
	collision_layer = own_layer
	collision_mask = _held_mask()
	_tips.clear()
	p.buzz(0.5, 0.05)
	Sfx.play("take_" + str(d.get("feel", "metal")), p.pos, -5.0)
	taken()


func _held_mask() -> int:
	return 1 | 2 | 8


func taken() -> void:
	pass


## This hand lets go.
func leave(p: Paw) -> void:
	if p == second:
		second = null
		second_how = ""
		p.item = null
		return
	if p != main:
		p.item = null
		return
	p.item = null
	main = null
	if second != null and second_how != "rack":       # the other hand still has it
		var q: Paw = second
		second = null
		take(q, "main")
		return
	if second != null:
		second.item = null
		second = null
	state = LOOSE
	gravity_scale = 1.0
	collision_mask = 1 | 2 | 8
	var slow_: bool = p.world_vel.length() < 1.6
	if slow_ and p.player != null and d.get("belt", true):
		for i: int in 3:
			if p.player.slots[i] == null and p.player.slot_pos(i).distance_to(p.shown()) < (0.17 if i < 2 else 0.22):
				_store(p.player, i)
				p.buzz(0.4, 0.05)
				return
	linear_velocity = p.world_vel.limit_length(16.0) * (1.0 / maxf(1.0, mass * 0.12))
	angular_velocity = p._spin.limit_length(20.0)
	if p.world_vel.length() > 3.0:
		Sfx.play("whoosh", p.pos, -8.0)
	left_alone()


func left_alone() -> void:
	pass


func _store(pl: Player, i: int) -> void:
	player = pl
	slot = i
	pl.slots[i] = self
	state = STORED
	freeze = true
	collision_layer = 0
	collision_mask = 0
	Sfx.play("holster", pl.slot_pos(i), -6.0)


func use(_p: Paw, _on: bool) -> void:
	pass


func button(_p: Paw) -> void:
	pass


## The trigger or A/X of an empty hand sets off the charges you placed.
static func set_off(p: Paw) -> void:
	if charges.is_empty():
		return
	Sfx.play("click", p.pos, -2.0)
	p.buzz(0.7, 0.05)
	for c: Item in charges.duplicate():
		if is_instance_valid(c):
			(c as Gadget).explode(randf_range(0.02, 0.10))
	charges.clear()


# --- following the hand ---------------------------------------------------------------------

## How this thing lies in the hand: guns follow the aim, handles follow the fist.
func _hand_basis(p: Paw) -> Basis:
	if d.get("hold", "aim") == "fist":
		return p.ctrl.global_basis.orthonormalized()
	return p.aim() * Basis(Vector3.RIGHT, deg_to_rad(Game.t("tilt")))


func goal() -> Transform3D:
	var b: Basis = _hand_basis(main)
	var at: Vector3 = main.shown()
	if second != null and second_how == "fore" and _two_handed():
		var way: Vector3 = second.shown() - at
		var line: Vector3 = fore_at - grip_at
		if way.length() > 0.08 and line.length() > 0.08:
			var now: Vector3 = b * line.normalized()
			var q: Quaternion = Quaternion(now, way.normalized()) if now.dot(way.normalized()) > -0.95 else Quaternion.IDENTITY
			b = Basis(q) * b
	b = b * Basis(Vector3.UP, kick.x) * Basis(Vector3.RIGHT, kick.y)
	return Transform3D(b, at - b * grip_at + b.z * kick.z)


func _two_handed() -> bool:
	return grip_at.distance_to(fore_at) > 0.08


func _physics_process(dt: float) -> void:
	_clank -= dt
	_whoosh -= dt
	if state == HELD and main != null and is_instance_valid(main):
		var g: Transform3D = goal()
		var err: Vector3 = g.origin - global_position
		if err.length() > 1.6:
			global_transform = g
			linear_velocity = Vector3.ZERO
			_tips.clear()
			return
		var k: float = clampf(1.15 - mass * (0.055 if second == null else 0.028), 0.30, 1.0)
		linear_velocity = (err / dt * k).limit_length(60.0 / Engine.time_scale)
		var q: Quaternion = (g.basis * global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if q.w < 0.0:
			q = -q
		angular_velocity = (q.get_axis() * q.get_angle() / dt * k).limit_length(46.0) if q.get_angle() > 0.0005 else Vector3.ZERO
		_swing(dt)
		_recoil_back(dt)
	elif state == LOOSE:
		if linear_velocity.length() > 2.2:
			_swing(dt)
		else:
			_tips.clear()
		_lonely(dt)


func _recoil_back(dt: float) -> void:
	var real: float = dt / Engine.time_scale if Engine.time_scale < 0.9 else dt
	var stiff: float = 190.0 if second == null else 330.0
	_kv += (-kick * stiff - _kv * (17.0 if second == null else 26.0)) * real
	kick += _kv * real


## Left lying about far from its place: after a while it goes back there.
func _lonely(dt: float) -> void:
	idle += dt
	if not has_home:
		if idle > float(d.get("life", 25.0)):
			queue_free()
		return
	if global_position.y < -14.0 or (idle > 45.0 and global_position.distance_to(home.origin) > 1.2):
		go_home()


## Back at its place it is as good as new.
func refill() -> void:
	pass


func go_home() -> void:
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = home
	idle = 0.0
	refill()
	_whole(true)
	set_deferred("freeze", false)


func _process(_dt: float) -> void:
	match state:
		HELD:
			if main == null:
				return
			var g: Transform3D = goal()
			var off: float = global_position.distance_to(g.origin)
			var w: float = maxf(smoothstep(0.05, 0.14, off), clampf((mass - 2.5) * 0.25, 0.0, 1.0) * smoothstep(0.0, 0.02, off))
			_off = lerpf(_off, w, 0.5)
			visual.global_transform = g.interpolate_with(global_transform.orthonormalized(), _off) if _off > 0.001 else g
		STORED:
			visual.global_transform = player.slot_xf(slot)
			global_transform = visual.global_transform
		_:
			visual.global_transform = global_transform


## Where a hand that holds this is drawn (axes as in Paw.knuckles).
func hand_pose(p: Paw) -> Transform3D:
	var x: Transform3D = visual.global_transform
	if p == second:
		var b: Basis = p.aim()
		return Transform3D(b, x * _fore_spot())
	var i: Basis = x.basis
	if d.get("hold", "aim") == "fist":
		return Transform3D(Basis(i.x, -i.z, i.y), x * grip_at)
	return Transform3D(i, x * grip_at)


func _fore_spot() -> Vector3:
	return fore_at


func fingers(_p: Paw, t: float) -> Array[float]:
	return [maxf(0.62, 0.62 + t * 0.25), 0.80, 0.62]


# --- hitting things with it -----------------------------------------------------------------------

## Points along the thing that hurt when they move fast.
func _edge() -> Array:
	return d.get("edge", [])


func _swing(dt: float) -> void:
	var e: Array = _edge()
	if e.is_empty():
		return
	var now: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in e:
		now.append(global_transform * p)
	if _tips.size() == now.size():
		var fast: float = 0.0
		var body_v: Vector3 = player.velocity if state == HELD and player != null else Vector3.ZERO
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		for i: int in now.size():
			var v: Vector3 = (now[i] - _tips[i]) / dt - body_v * 0.5
			fast = maxf(fast, v.length())
			if v.length() < 1.4 or v.length() > 90.0 / Engine.time_scale:
				continue
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_tips[i] - v.normalized() * 0.03, now[i] + v.normalized() * 0.05, Dummy.LAYER)
			var h: Dictionary = space.intersect_ray(q)
			if h.is_empty() or not (h["collider"] as Object).has_meta(&"dummy"):
				continue
			var who: Dummy = (h["collider"] as Object).get_meta(&"dummy")
			var id_: int = who.get_instance_id()
			if age_ms() - int(_hit_t.get(id_, -9999)) < 260:
				continue
			_hit_t[id_] = age_ms()
			_hits(who, (h["collider"] as Object).get_meta(&"part"), h["position"], v * Engine.time_scale)
		if fast * Engine.time_scale > 6.5 and _whoosh <= 0.0 and state == HELD:
			_whoosh = 0.32
			Sfx.play("swing", now[now.size() - 1], clampf(-16.0 + fast * Engine.time_scale, -12.0, -3.0), 0.12, clampf(1.25 - mass * 0.10, 0.65, 1.2))
	_tips = now


static func age_ms() -> int:
	return Time.get_ticks_msec() if not Engine.is_editor_hint() else 0


func _hits(who: Dummy, b: int, at: Vector3, v: Vector3) -> void:
	var s: float = v.length()
	var heavy: float = clampf(mass, 0.6, 7.0)
	var push: Vector3 = v.limit_length(16.0) * (1.2 + heavy * 0.85)
	who.smack(b, at, push, d.get("name", ""), clampf((s - 2.5) * 0.055 * float(d.get("hard", 1.0)), 0.0, 1.6))
	if main != null:
		main.buzz(minf(1.0, s * 0.13), 0.08)
		if second != null:
			second.buzz(minf(1.0, s * 0.11), 0.08)


func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if _clank > 0.0 or st.get_contact_count() == 0:
		return
	var o: Object = st.get_contact_collider_object(0)
	var v: float = st.get_contact_local_velocity_at_position(0).length() * Engine.time_scale
	if o is StaticBody3D or o is AnimatableBody3D:
		if v > 1.3 and v < 60.0:
			_clank = 0.14
			Sfx.play("clank_" + str(d.get("feel", "metal")), st.get_contact_collider_position(0), clampf(-18.0 + v * 2.0, -16.0, -2.0), 0.12, clampf(1.2 - mass * 0.07, 0.7, 1.2))
			if main != null:
				main.buzz(minf(0.7, v * 0.08), 0.03)
