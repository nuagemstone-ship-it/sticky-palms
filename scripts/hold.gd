class_name Hold
extends RefCounted
## Something that holds on to one spot of a dummy: your hand, a clamp, a nail, a hook.

static var all: Array[Hold] = []

var dummy: Dummy
var part: int
var local: Vector3            ## the spot, in the part's own space
var anchor: Node3D            ## what holds it (null = a fixed spot in the world)
var at: Vector3               ## that spot, in the anchor's space
var who: Object = null
var _pin: RID


static func make(d: Dummy, b: int, point: Vector3, to: CollisionObject3D, by: Object) -> Hold:
	var h: Hold = Hold.new()
	h.dummy = d
	h.part = b
	h.who = by
	h.local = d.parts[b].global_transform.affine_inverse() * point
	h.anchor = to
	h.at = to.global_transform.affine_inverse() * point if to != null else point
	h._pin = PhysicsServer3D.joint_create()
	if to != null:
		PhysicsServer3D.joint_make_pin(h._pin, d.parts[b].get_rid(), h.local, to.get_rid(), h.at)
	else:
		PhysicsServer3D.joint_make_pin(h._pin, d.parts[b].get_rid(), h.local, RID(), point)
	d.holders.append(h)
	all.append(h)
	d.wake()
	return h


## The part was cut off: hold on to the piece it belongs to now.
func move(to: Dummy) -> void:
	if _pin.is_valid():
		PhysicsServer3D.free_rid(_pin)
	dummy.holders.erase(self)
	dummy = to
	_pin = PhysicsServer3D.joint_create()
	if anchor != null and is_instance_valid(anchor):
		PhysicsServer3D.joint_make_pin(_pin, to.parts[part].get_rid(), local, (anchor as CollisionObject3D).get_rid(), at)
	else:
		PhysicsServer3D.joint_make_pin(_pin, to.parts[part].get_rid(), local, RID(), at)
	to.holders.append(self)


## at has changed: tie it up again.
func repin() -> void:
	if _pin.is_valid():
		PhysicsServer3D.free_rid(_pin)
	_pin = PhysicsServer3D.joint_create()
	if anchor != null and is_instance_valid(anchor):
		PhysicsServer3D.joint_make_pin(_pin, dummy.parts[part].get_rid(), local, (anchor as CollisionObject3D).get_rid(), at)
	else:
		PhysicsServer3D.joint_make_pin(_pin, dummy.parts[part].get_rid(), local, RID(), at)


func spot() -> Vector3:
	return dummy.parts[part].global_transform * local


func want() -> Vector3:
	return anchor.global_transform * at if anchor != null and is_instance_valid(anchor) else at


func gap() -> Vector3:
	return want() - spot()


func alive() -> bool:
	return _pin.is_valid() and dummy != null and is_instance_valid(dummy) and not dummy.is_queued_for_deletion()


## Something is about to disappear: nothing may stay tied to it.
static func release(body: Node3D) -> void:
	for h: Hold in all.duplicate():
		if h.anchor == body or (h.dummy != null and is_instance_valid(h.dummy) and h.part < h.dummy.parts.size() and h.dummy.parts[h.part] == body):
			h.let_go()


func let_go() -> void:
	all.erase(self)
	if _pin.is_valid():
		PhysicsServer3D.free_rid(_pin)
		_pin = RID()
	if dummy != null and is_instance_valid(dummy):
		dummy.holders.erase(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _pin.is_valid():
		PhysicsServer3D.free_rid(_pin)
