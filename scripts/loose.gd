class_name Loose
extends RigidBody3D
## Loot and other small things you can pick up. Sits still until something moves it.

signal gone

var id: String = "can"
var rounds: int = 0        ## a magazine: how many bullets are in it
var fade: float = 0.0      ## seconds until it disappears by itself (empty magazines). 0 = never
var count: int = 1         ## how many pieces this one stands for (only when you empty a very full bag)
var in_hand: bool = false
var _clinks: int = 0
var _was: Vector3 = Vector3.INF
static var _grip: PhysicsMaterial


static func make(item: String) -> Loose:
	var l: Loose = Loose.new()
	l.id = item
	return l


func _ready() -> void:
	add_to_group("loose")
	collision_layer = 2
	collision_mask = 1 | 8
	mass = 0.6
	continuous_cd = true
	linear_damp = 0.35
	angular_damp = 6.0
	if _grip == null:
		_grip = PhysicsMaterial.new()
		_grip.friction = 1.0
		_grip.rough = true
		_grip.bounce = 0.0
	physics_material_override = _grip
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh("loot_" + id)
	mi.scale = Vector3.ONE * Gear.K
	mi.visibility_range_end = 26.0
	add_child(mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()   # flat sides, so it lies still
	s.size = (mi.mesh.get_aabb().size * 0.80 * Gear.K).max(Vector3.ONE * 0.04)
	cs.shape = s
	cs.position = mi.mesh.get_aabb().get_center() * Gear.K
	add_child(cs)
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_clink)
	set_physics_process(not freeze)


func _clink(o: Node) -> void:
	hits_somebody(self, o, 0.6)
	if o is Breakable and (get_meta("fast", Vector3.ZERO) as Vector3).length() > 3.0:
		(o as Breakable).shot_at(global_position, get_meta("fast"), (get_meta("fast") as Vector3).length() * 3.0)
	if _clinks < 3 and linear_velocity.length() > 0.7:
		_clinks += 1
		Sfx.play("clack", global_position, clampf(linear_velocity.length() * 2.0 - 14.0, -14.0, -3.0), 0.2)


func _physics_process(dt: float) -> void:
	set_meta("fast", linear_velocity)
	if freeze or sleeping:
		_was = global_position
	else:
		_was = keep_out_of_walls(self, _was)
	if not freeze and get_contact_count() > 0:   # on the ground: come to rest quickly
		linear_velocity *= exp(-5.0 * dt)
		angular_velocity *= exp(-9.0 * dt)
	if fade > 0.0 and not in_hand:
		fade -= dt
		if fade <= 0.0:
			collect()
	if global_position.y < -30.0:
		collect()


## Small fast things can slip through thin walls between two physics steps. If that happened, put it back on the surface.
static func keep_out_of_walls(b: RigidBody3D, was: Vector3) -> Vector3:
	var now: Vector3 = b.global_position
	if was.distance_squared_to(now) > 0.000004 and was.distance_squared_to(now) < 4.0:
		var h: Dictionary = b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(was, now, 1))
		if not h.is_empty() and h["collider"] is StaticBody3D:
			var n: Vector3 = h["normal"]
			now = (h["position"] as Vector3) + n * 0.055
			b.global_position = now
			b.linear_velocity = b.linear_velocity.slide(n) * 0.5
	return now


## Something you threw lands on somebody. heavy: 0 to 1.
static func hits_somebody(b: RigidBody3D, o: Node, heavy: float) -> void:
	var v: Vector3 = b.get_meta("fast", Vector3.ZERO)   # how fast it was just before
	if Game.crowd == null or not o.has_meta("person") or v.length() < 2.2:
		return
	var p: Person = o.get_meta("person")
	if v.length() * heavy > 2.6:
		Game.crowd.knock(p, v * 0.45 * (0.6 + heavy) + Vector3.UP * 0.8, 4.0 + v.length() * heavy, "hit")
	else:
		p.stumble(v)
		p.scare(0.4, Game.crowd.eye, "shove", true)


static func nearest(tree: SceneTree, p: Vector3, reach: float) -> Loose:
	var best: Loose = null
	var d: float = reach
	for n: Node in tree.get_nodes_in_group("loose"):
		var l: Loose = n
		var e: float = l.global_position.distance_to(p)
		if e < d and not l.is_queued_for_deletion():
			d = e
			best = l
	return best


func take() -> void:
	set_physics_process(true)
	in_hand = true
	freeze = true


func let_go(v: Vector3) -> void:
	in_hand = false
	freeze = false
	sleeping = false
	linear_velocity = v + Vector3.DOWN * 0.2   # never hangs in the air for a moment
	_clinks = 0


func collect() -> void:
	remove_from_group("loose")
	gone.emit()
	queue_free()
