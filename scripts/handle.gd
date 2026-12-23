class_name Handle
extends Node3D
## Something you can take hold of and move: a lever, a wheel, a mirror, a rope. Squeeze the grip near it; whoever made it asks where the hand is.

signal grabbed
signal released

var reach: float = 0.20
var a: Vector3 = Vector3.ZERO        ## it can be held anywhere between a and b
var b: Vector3 = Vector3.ZERO
var live: bool = true
var paw: Paw = null
var _at: float = 0.0


func _ready() -> void:
	add_to_group("handles")


## The spot on it that is closest to p, from 0 (a) to 1 (b).
func along(p: Vector3) -> float:
	var l: Vector3 = b - a
	return clampf((to_local(p) - a).dot(l) / l.length_squared(), 0.0, 1.0) if l.length_squared() > 1e-6 else 0.0


func point() -> Vector3:
	return global_transform * a.lerp(b, _at)


static func near(tree: SceneTree, p: Vector3) -> Handle:
	var best: Handle = null
	var d: float = 1e9
	for n: Node in tree.get_nodes_in_group("handles"):
		var h: Handle = n
		if not h.live or h.paw != null or h.global_position.distance_squared_to(p) > 9.0:
			continue
		var e: float = (h.global_transform * h.a.lerp(h.b, h.along(p))).distance_to(p) / h.reach
		if e < 1.0 and e < d:
			d = e
			best = h
	return best


func take(p: Paw) -> void:
	_at = along(p.palm())      # first: once the hand holds it, the palm is where the handle is
	paw = p
	p.handle = self
	p.buzz(0.5, 0.05)
	Sfx.play("grab", p.pos, -6.0)
	grabbed.emit()


func drop() -> void:
	if paw != null:
		paw.handle = null
		paw = null
		released.emit()


## Where the hand wants to be.
func hand() -> Vector3:
	return paw.target()


func _process(_dt: float) -> void:
	if paw != null and (not paw.grip or not live or paw.target().distance_to(point()) > 0.85):
		drop()
