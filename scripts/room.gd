class_name Room
extends Node3D
## A place you can go inside. Its things only exist while you are close to it.

var room: String = ""
var city: City
var info: Dictionary
var near: bool = false
var ready_to_enter: bool = false   ## doors work and there is something inside
var _box: Rect2
var _t: float = 0.0


static func make(n: String, c: City) -> Room:
	var own: Dictionary = {"hideout": "hideout", "corner": "store", "police": "station"}
	var r: Room = (load("res://scripts/%s.gd" % own[n]) as GDScript).new() if own.has(n) else Room.new()
	r.room = n
	r.city = c
	r.info = c.data["rooms"][n]
	var q: Array = r.info["rect"]
	r._box = Rect2(float(q[0]), float(q[1]), float(q[2]) - float(q[0]), float(q[3]) - float(q[1]))
	return r


func holds(p: Vector3) -> bool:
	return _box.has_point(Vector2(p.x, p.z)) and p.y > -0.5 and p.y < float(info["h"]) + 0.6


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.25
	var h: Vector3 = city.player.head_pos()
	var now: bool = _box.grow(16.0 if not near else 20.0).has_point(Vector2(h.x, h.z)) and h.y < 14.0
	if now != near:
		near = now
		visible = now
		come_and_go(now)


## Called when you get close, and again when you leave.
func come_and_go(_here: bool) -> void:
	pass
