class_name Blade
extends Item
## Edges. Slow only scratches, medium speed gets stuck, fast goes through, exactly where and how you swing.

var stuck_in: Dummy = null
var stuck_part: int = -1
var _holds: Array[Hold] = []
var _wall: bool = false
var _scratch: Dictionary = {}          ## dummy -> [part, first point, mark place, time]
var _cool: float = 0.0
var _out: Vector3 = Vector3.ZERO       ## the way it comes out again
var _base: float = 0.0                 ## it went in deeper than the hand pushed: that much does not count as pulling
var _asked: PackedVector3Array = PackedVector3Array()   ## where the hand wants the blade: a blade that slips is not a swing


func _held_mask() -> int:
	return 1 | 8


func _build() -> void:
	own_layer = 32
	super._build()
	collision_mask = 1 | 8


func leave(p: Paw) -> void:
	super.leave(p)
	collision_mask = 1 | 8


func _physics_process(dt: float) -> void:
	_cool -= dt
	if stuck_in != null and (not is_instance_valid(stuck_in) or _holds.is_empty() or not _holds[0].alive()):
		_free(false)
	if _wall:
		if state == HELD and goal().origin.distance_to(global_position) > 0.07:
			_wall = false
			freeze = false
			Sfx.play("blade_out", global_position, -4.0)
		else:
			_tips.clear()
			return
	super._physics_process(dt)
	if stuck_in != null and state == HELD:
		# pull it out: far enough back the way it came
		var pull: Vector3 = goal().origin - global_position
		main.buzz(clampf(pull.length() * 4.0, 0.0, 0.6), 0.02)
		_base = clampf(pull.dot(_out), 0.0, _base)
		if pull.dot(_out) > _base + 0.085 or pull.length() > 0.55:
			_free(true)


## A slow edge rests on the skin instead of sinking in; a fast one is not stopped by it.
func _rest_on_skin(speed: float) -> void:
	var solid: bool = collision_mask & Dummy.LAYER != 0
	if solid and (speed > 2.2 or stuck_in != null or state != HELD):
		collision_mask = 1 | 8
	elif not solid and speed < 1.7 and stuck_in == null and _cool <= 0.0 and state == HELD:
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var cs: CollisionShape3D = null
		for n: Node in get_children():
			if n is CollisionShape3D:
				cs = n
				break
		q.shape = cs.shape
		q.transform = cs.global_transform
		q.collision_mask = Dummy.LAYER
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			collision_mask = 1 | 2 | 8


func _free(noise: bool) -> void:
	for h: Hold in _holds:
		h.let_go()
	_holds.clear()
	if noise and stuck_in != null and is_instance_valid(stuck_in):
		Sfx.play("blade_out", global_position, 0.0)
		Fx.puff(global_position - global_basis.z * 0.12, _out, 5, Dummy.DARK_CHIP, 0.010, 2.4)
		if main != null:
			main.buzz(0.7, 0.06)
	stuck_in = null
	stuck_part = -1
	_cool = 0.25


func _points() -> PackedVector3Array:
	var e: Array = d["blade"]
	var drop: float = d.get("drop", 0.0)
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in 6:
		out.append(Vector3(0, drop, lerpf(e[0], e[1], i / 5.0)))
	return out


func _swing(dt: float) -> void:
	var now: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in _points():
		now.append(global_transform * p)
	if _tips.size() != now.size() or stuck_in != null or _cool > 0.0:
		_tips = now
		return
	var ts: float = Engine.time_scale
	var ask: PackedVector3Array = PackedVector3Array()
	var hand_v: float = INF
	if state == HELD and main != null:
		var g: Transform3D = goal()
		for p: Vector3 in _points():
			ask.append(g * p)
		if _asked.size() == ask.size():
			hand_v = maxf((ask[5] - _asked[5]).length(), (ask[2] - _asked[2]).length()) / dt * ts
	_asked = ask
	var body_v: Vector3 = player.velocity if state == HELD and player != null else Vector3.ZERO
	var tip_v: Vector3 = (now[5] - _tips[5]) / dt * ts - body_v * 0.5
	var fwd: Vector3 = -global_basis.z.normalized()
	var fast: float = 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_rest_on_skin(maxf(tip_v.length(), hand_v if hand_v != INF else 9.0))
	# the tip first: a stab
	if tip_v.dot(fwd) > float(d["stab"]) and tip_v.dot(fwd) > tip_v.length() * 0.62:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_tips[5] - fwd * 0.05, now[5] + fwd * 0.02, Dummy.LAYER | (1 if state == LOOSE or tip_v.length() > 5.0 else 0))
		var h: Dictionary = space.intersect_ray(q)
		if not h.is_empty():
			if (h["collider"] as Object).has_meta(&"dummy"):
				_stab(h, tip_v)
				_tips.clear()
				return
			elif state == LOOSE and tip_v.length() > 5.5:
				_wall = true
				freeze = true
				Sfx.play("blade_wall", h["position"], 0.0)
				Fx.puff(h["position"], h["normal"], 5, Color(0.5, 0.47, 0.45), 0.010, 2.5)
				_tips.clear()
				return
	# then the edge
	for i: int in now.size():
		var v: Vector3 = (now[i] - _tips[i]) / dt * ts - body_v * 0.5
		fast = maxf(fast, v.length())
		if v.length() < 0.20 or v.length() > 90.0:
			continue
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_tips[i] - v.normalized() * 0.03, now[i] + v.normalized() * (0.03 if v.length() > 2.0 else 0.055), Dummy.LAYER)
		var h: Dictionary = space.intersect_ray(q)
		if h.is_empty() or not (h["collider"] as Object).has_meta(&"dummy"):
			continue
		if _cut(h, v.limit_length(hand_v * 1.25 + 0.3) if hand_v != INF else v, now, i):
			_tips.clear()
			return
	# resting on the skin and drawn along it: look just in front of the edge
	var slow_v: Vector3 = ((now[3] - _tips[3]) / dt * ts - body_v * 0.5).limit_length(hand_v * 1.25 + 0.3 if hand_v != INF else 90.0)
	if state == HELD and slow_v.length() > 0.2 and slow_v.length() < float(d["stuck"]):
		var off: Vector3 = -global_basis.y.normalized() * 0.036
		for w: Array in [[now[0], now[5]], [now[5], now[0]]]:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(w[0] + off, w[1] + off, Dummy.LAYER)
			var h: Dictionary = space.intersect_ray(q)
			if not h.is_empty() and (h["collider"] as Object).has_meta(&"dummy"):
				_cut(h, slow_v, now, 3)
				break
	if fast > 6.0 and _whoosh <= 0.0 and state == HELD:
		_whoosh = 0.32
		Sfx.play("swing", now[5], clampf(-15.0 + fast, -12.0, -2.0), 0.12, 1.25)
	_tips = now
	for k: int in _scratch.keys():
		if Item.age_ms() - int(_scratch[k][3]) > 150:
			_scratch.erase(k)


## Returns true if the blade is done with this swing.
func _cut(h: Dictionary, v: Vector3, now: PackedVector3Array, _i: int) -> bool:
	var who: Dummy = (h["collider"] as Object).get_meta(&"dummy")
	var b: int = (h["collider"] as Object).get_meta(&"part")
	var at: Vector3 = h["position"]
	var s: float = v.length()
	var edge: Vector3 = -global_basis.y.normalized()
	var line: Vector3 = -global_basis.z.normalized()
	var along: float = v.normalized().dot(edge)
	var flat_: bool = absf(along) < 0.42 or (along < 0.0 and id != "knife")
	if flat_ and s > 2.6:
		# the flat side: it only hits
		if Item.age_ms() - int(_hit_t.get(who.get_instance_id(), -9999)) > 260:
			_hit_t[who.get_instance_id()] = Item.age_ms()
			_hits(who, b, at, v)
		return false
	var size: float = [0.95, 1.0, 0.85, 0.42, 0.34, 0.25, 0.42, 0.34, 0.25][b] * who.size
	var bite: float = float(d["bite"])
	var go: float = float(d["fast"]) * lerpf(0.72, 1.0, size) * (1.0 if size <= bite + 0.02 else 1.0 + (size - bite) * 2.4)
	if s > go:
		_through(who, at, v, line, now)
		_cool = 0.13
		return true
	if s > float(d["stuck"]):
		_lodge(who, b, at, v, line)
		return true
	# slow: the skin opens along the way the edge takes
	var key: int = who.get_instance_id()
	if _scratch.has(key) and int(_scratch[key][0]) == b:
		var it: Array = _scratch[key]
		if who.parts[b] != null:
			var first: Vector3 = who.parts[b].global_transform * (it[1] as Vector3)
			if first.distance_to(at) > 0.012:
				it[2] = who.scratch(b, first, at, 0.0065, it[2])
				it[3] = Item.age_ms()
				if randf() < 0.3:
					Sfx.play("slice_soft", at, -9.0, 0.15)
				if main != null:
					main.buzz(0.18, 0.02)
				if first.distance_to(at) > 0.11:
					it[1] = who.parts[b].global_transform.affine_inverse() * at
					it[2] = -1
	else:
		_scratch[key] = [b, who.parts[b].global_transform.affine_inverse() * at, -1, Item.age_ms()]
		who.wake()
	return false


func _through(who: Dummy, at: Vector3, v: Vector3, line: Vector3, now: PackedVector3Array) -> void:
	var n: Vector3 = line.cross(v.normalized()).normalized()
	var plane: Plane = Plane(n, n.dot(at))
	# everything this swing passes on its way: rays along the swing from every point of the blade
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var which: Array[int] = []
	var way: Vector3 = v.normalized()
	var deep: float = lerpf(0.16, 0.42, clampf(float(d["bite"]), 0.0, 1.0)) * who.size
	for i: int in now.size() * 2 - 1:
		var p: Vector3 = now[i / 2] if i % 2 == 0 else (now[i / 2] + now[i / 2 + 1]) * 0.5
		var skip: Array[RID] = []
		for k: int in 4:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p - way * 0.10, p + way * deep, Dummy.LAYER)
			q.exclude = skip
			var h: Dictionary = space.intersect_ray(q)
			if h.is_empty():
				break
			skip.append(h["rid"])
			var o: Object = h["collider"]
			if o.has_meta(&"dummy") and o.get_meta(&"dummy") == who and not which.has(int(o.get_meta(&"part"))):
				var b: int = o.get_meta(&"part")
				if float(d["bite"]) > 0.6 or b > 2 or b == 2:
					which.append(b)
	for p: RigidBody3D in who.parts:
		if p != null:
			p.apply_central_impulse(way * p.mass * 0.7)
	var made: Array[Dummy] = who.slice(plane, which)
	Sfx.play("slice", at, 2.0, 0.08)
	Sfx.play("crack", at, -2.0, 0.12, 1.1)
	Fx.puff(at, way, 10, Dummy.DARK_CHIP, 0.014, 4.5)
	Fx.puff(at, way, 5, Dummy.BONE_CHIP, 0.009, 4.0)
	Fx.smoke(at, way * 1.5, 0.06, Color(0.24, 0.22, 0.24, 0.5), 0.4, 2.0)
	for p: Paw in [main, second]:
		if p != null:
			p.buzz(1.0, 0.10)
	if made.is_empty():
		who.scratch(which[0] if not which.is_empty() else who.core(), at - way * 0.05, at + way * 0.05, 0.010)
		return
	Game.tell("slice", {"dummy": who, "pieces": made.size(), "parts": which, "tool": id})
	who.give_points("CUT IN %d" % (made.size() + 1) if which.has(1) or which.has(0) else ("HEAD CUT" if which.has(2) else "CUT OFF"), 40, at)


## Not fast enough to get through: it stays in, and pulls the body along.
func _lodge(who: Dummy, b: int, at: Vector3, v: Vector3, line: Vector3) -> void:
	who.scratch(b, at - line * 0.055, at + line * 0.055, 0.010)
	who.hurt_bone(b, 0.35, at)
	who._soreness(b, who.rest_point(b, at), 0.5, at, v.normalized())
	who.parts[b].apply_impulse(v.limit_length(8.0) * 0.8, at - who.parts[b].global_position)
	who._reel(v * 4.0, 0.2, b)
	Sfx.play("slice_soft", at, 1.0, 0.08, 0.8)
	Sfx.play("crack", at, -4.0, 0.1)
	_stick(who, b, at, line * 0.07, -v.normalized())
	who.give_points("DEEP CUT", 10, at)


func _stab(h: Dictionary, v: Vector3) -> void:
	var who: Dummy = (h["collider"] as Object).get_meta(&"dummy")
	var b: int = (h["collider"] as Object).get_meta(&"part")
	var at: Vector3 = h["position"]
	var fwd: Vector3 = -global_basis.z.normalized()
	var side: Vector3 = global_basis.y.normalized() * float(d["wide"]) * 0.8
	who.scratch(b, at - side, at + side, 0.0085)
	who.parts[b].apply_impulse(v.limit_length(12.0) * 1.1, at - who.parts[b].global_position)
	who._bone_hit(b, who.rest_point(b, at), who.rest_point(b, at + fwd * 0.15), 0.35, at, fwd)
	who._soreness(b, who.rest_point(b, at), 0.45, at, fwd)
	who._reel(v * 3.0, 0.18, b)
	who._lose(0.30 * Dummy.VITAL[b] * 1.4)
	who.wake()
	Sfx.play("stab", at, 1.0, 0.10)
	Fx.puff(at, -fwd, 5, Dummy.DARK_CHIP, 0.009, 2.2)
	Game.tell("stab", {"dummy": who, "part": b, "thrown": state == LOOSE})
	who.give_points("THROWN BLADE" if state == LOOSE else "STAB", 25 if state == LOOSE else 8, at)
	# it slides in as deep as it was fast
	var room: float = absf(float(d["blade"][1]) - float(d["blade"][0]))
	var deep: float = clampf(v.length() * 0.035, 0.05, minf(room * 0.92, 0.24 * who.size))
	var tip: Vector3 = global_transform * Vector3(0, 0, float(d["blade"][1]))
	global_position += (at + fwd * deep) - tip
	if deep > 0.17 * who.size:
		var o: Vector3 = Shots._exit(get_world_3d().direct_space_state, h["collider"], at, fwd, 0.5)
		if o != Vector3.INF and at.distance_to(o) < deep:
			who.scratch(b, o - side, o + side, 0.0085)
	_stick(who, b, at, -fwd * 0.10, -fwd)
	for p: Paw in [main, second]:
		if p != null:
			p.buzz(0.9, 0.08)


func _stick(who: Dummy, b: int, at: Vector3, apart: Vector3, out: Vector3) -> void:
	stuck_in = who
	stuck_part = b
	_out = out
	_base = 0.30
	linear_velocity = who.parts[b].linear_velocity
	_holds.append(Hold.make(who, b, at, self, self))
	_holds.append(Hold.make(who, b, at + apart, self, self))


## A stuck blade in a hand moves the body with it, so it must not be dragged by brute force.
func goal() -> Transform3D:
	return super.goal()
