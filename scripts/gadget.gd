class_name Gadget
extends Item
## Grenades, sticky charges, thrusters and balloons.

var armed: bool = false
var fuse: float = -1.0
var stuck: Hold = null
var _on: Node3D = null
var _rel: Transform3D = Transform3D.IDENTITY
var _burn: float = 0.0
var _touch: bool = false              ## explodes when it touches something
var _beep: float = 0.0
var _string: MeshInstance3D
var _done: bool = false


func use(p: Paw, on: bool) -> void:
	if not on or armed:
		return
	if d["type"] == "bomb":
		armed = true
		has_home = false
		Sfx.play("pin", p.pos, 0.0)
		p.buzz(0.5, 0.04)
		var l: Node3D = part("grenade_lever")
		if l != null:
			l.visible = false
		fuse = 3.2


## Fired from the launcher: goes off on impact.
func shell() -> void:
	armed = true
	_touch = true
	fuse = 4.0
	has_home = false
	idle = 0.0
	part("grenade_lever").visible = false


func taken() -> void:
	if stuck != null:
		stuck.let_go()
		stuck = null
	charges.erase(self)
	_on = null
	freeze = false


## Let go of a sticky thing right at a body or a wall and it stays there.
func left_alone() -> void:
	if d["type"] in ["charge", "thruster", "balloon"]:
		_try_stick(0.16)


func _try_stick(reach_: float) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = reach_
	q.shape = s
	q.collision_mask = 1 | 2 if d["type"] == "charge" else 2
	q.transform.origin = global_position
	var h: Dictionary = get_world_3d().direct_space_state.get_rest_info(q)
	if h.is_empty():
		return false
	var o: Object = instance_from_id(h["collider_id"])
	if o == null or not o is Node3D:
		return false
	_on = o
	has_home = false
	var at: Vector3 = h["point"]
	var n: Vector3 = h["normal"]
	freeze = true
	collision_layer = 8 if d["type"] == "charge" else 0
	if d["type"] == "charge":
		global_transform = Transform3D(_up(n), at + n * 0.018)
		charges.append(self)
		Sfx.play("stick", at, -2.0)
	elif d["type"] == "thruster":
		_burn = 5.0
		armed = true
		global_position = at + n * 0.03
		Sfx.play("stick", at, -2.0)
	else:
		armed = true
		_burn = 14.0
		global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.05)
		Sfx.play("stick", at, -6.0)
	_rel = (o as Node3D).global_transform.affine_inverse() * global_transform
	if o.has_meta(&"dummy"):
		(o.get_meta(&"dummy") as Dummy).wake()
	return true


static func _up(n: Vector3) -> Basis:
	var x: Vector3 = n.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	return Basis(x, n, x.cross(n))


func _physics_process(dt: float) -> void:
	if _done:
		return
	if _on == null:
		super._physics_process(dt)
	elif not is_instance_valid(_on) or not _on.is_inside_tree():
		_on = null
		freeze = false
		collision_layer = 8
	else:
		global_transform = _on.global_transform * _rel
	if d["type"] == "charge" and state == LOOSE and _on == null and get_contact_count() > 0:
		_try_stick(0.09)
	if fuse > 0.0 and not (state == HELD and d["type"] == "bomb" and false):
		fuse -= dt
		_beep -= dt
		if _beep <= 0.0 and not _touch:
			_beep = clampf(fuse * 0.18, 0.07, 0.5)
			Sfx.play("tick", global_position, -6.0)
		if fuse <= 0.0 or (_touch and get_contact_count() > 0):
			explode()
			return
	if armed and _on != null and _burn > 0.0:
		_burn -= dt
		if d["type"] == "thruster":
			var r: RigidBody3D = _on as RigidBody3D
			if _burn < 4.2:
				var up: Vector3 = global_basis.y
				if r != null:
					r.sleeping = false
					r.apply_force(up * 420.0, global_position - r.global_position)
				Fx.smoke(global_position - up * 0.10, -up * 3.5 + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), 0.07, Color(1.0, 0.62, 0.30, 0.7) if randf() < 0.5 else Color(0.5, 0.48, 0.48, 0.5), 0.5, 2.8)
				Fx.flash(global_position, 1.6)
				Sfx.loop("thr%d" % get_instance_id(), "loop_rocket", self, 0.9)
		else:
			var r2: RigidBody3D = _on as RigidBody3D
			if r2 != null:
				r2.sleeping = false
				r2.apply_force(Vector3.UP * 105.0 * clampf((9.0 - r2.global_position.y) * 0.4, 0.55, 1.0) - r2.linear_velocity * 4.0, Vector3.ZERO)
		if _burn <= 0.0:
			Sfx.loop("thr%d" % get_instance_id(), "", null, 0.0)
			if d["type"] == "balloon":
				struck_()
			else:
				_on = null
				freeze = false
				collision_layer = 8


func _process(dt: float) -> void:
	super._process(dt)
	if d["type"] == "balloon" and _on != null:
		visual.global_transform = Transform3D(Basis(Vector3.BACK, sin(Time.get_ticks_msec() * 0.002) * 0.12), global_position + Vector3.UP * 0.42)
	elif d["type"] == "charge" and _on != null:
		visual.scale = Vector3.ONE


func struck_() -> void:
	Sfx.play("pop", visual.global_position, 0.0)
	Fx.puff(visual.global_position + Vector3.UP * 0.12, Vector3.UP, 9, Color(0.35, 0.12, 0.11), 0.03, 2.5)
	queue_free()


func explode(wait: float = 0.0) -> void:
	if _done:
		return
	_done = true
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
	var at: Vector3 = global_position
	var big: float = 1.25 if d["type"] == "charge" else 1.0
	Fx.boom(at, big)
	Sfx.shot("boom", at, 2.0)
	for x: Dummy in Dummy.all.duplicate():
		if x.middle().distance_to(at) < 4.2 * big + 1.0:
			x.blast(at, 3.4 * big, 46.0 * big)
	for i: Item in all:
		if i != self and i.state == LOOSE and not i.freeze and i.global_position.distance_to(at) < 3.5 * big:
			var v: Vector3 = i.global_position - at
			i.linear_velocity += (v.normalized() + Vector3.UP * 0.6) * 7.0 * (1.0 - v.length() / (3.5 * big))
			i.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 9.0
	if player != null:
		player.shove(at, 3.6 * big)
		for p: Paw in player.paws:
			p.buzz(clampf(1.3 - p.pos.distance_to(at) * 0.10, 0.1, 1.0), 0.18)
	Game.tell("boom", {"at": at})
	if main != null:
		main.item = null
	queue_free()
