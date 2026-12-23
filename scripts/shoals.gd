class_name Shoals
extends Node3D
## All the fish in the sea. A shoal is one draw call that swims from place to place; the single fish move in fish.gdshader.
## They let you come close if you glide in slowly. Rush at them and they are gone.

const SEEN: float = 44.0        ## further away nothing swims and nothing is drawn
const BACK: float = 80.0        ## seconds until caught fish are replaced
## n = how many together, r = how far apart, v = how fast, shy = how close you may come in a hurry, size = length, in = how many shoals in which place
const KINDS: Dictionary = {
	"f_sprat": {"n": 24, "r": 1.35, "v": 1.5, "shy": 3.2, "size": 0.17, "in": {"reef": 4, "meadow": 3, "wreck": 2, "ruins": 1, "kelp": 1}},
	"f_stripe": {"n": 12, "r": 1.10, "v": 0.9, "shy": 2.6, "size": 0.21, "in": {"reef": 4, "meadow": 1}},
	"f_sunny": {"n": 9, "r": 1.00, "v": 1.0, "shy": 2.8, "size": 0.25, "in": {"reef": 3, "meadow": 3}},
	"f_parrot": {"n": 3, "r": 0.90, "v": 1.1, "shy": 3.0, "size": 0.44, "in": {"reef": 3, "meadow": 1, "ruins": 1}},
	"f_puffer": {"n": 1, "r": 0.10, "v": 0.45, "shy": 2.4, "size": 0.30, "in": {"reef": 2, "meadow": 3}},
	"f_bass": {"n": 7, "r": 1.30, "v": 1.2, "shy": 3.2, "size": 0.40, "in": {"kelp": 4, "wreck": 1}},
	"f_lantern": {"n": 10, "r": 1.00, "v": 0.9, "shy": 2.6, "size": 0.19, "in": {"ruins": 3, "wreck": 2, "glow": 1, "falls": 1}},
	"f_grouper": {"n": 1, "r": 0.05, "v": 0.7, "shy": 3.0, "size": 0.82, "in": {"wreck": 2, "kelp": 2}},
	"f_moon": {"n": 1, "r": 0.10, "v": 0.55, "shy": 3.6, "size": 0.50, "in": {"ruins": 2, "kelp": 1}},
	"f_jewel": {"n": 26, "r": 1.40, "v": 1.3, "shy": 3.0, "size": 0.16, "in": {"star": 3, "hollow": 3, "light": 2, "abyss": 2, "bones": 1}},
	"f_hatchet": {"n": 9, "r": 1.10, "v": 1.0, "shy": 2.8, "size": 0.23, "in": {"bones": 2, "dock": 2, "light": 1, "vents": 1}},
	"f_ribbon": {"n": 2, "r": 0.90, "v": 0.8, "shy": 3.0, "size": 0.92, "in": {"star": 1, "light": 2, "hollow": 1, "vents": 1}},
	"f_ghost": {"n": 3, "r": 1.60, "v": 1.1, "shy": 3.4, "size": 0.68, "in": {"star": 1, "hollow": 2, "bones": 1, "abyss": 1}},
	"f_angler": {"n": 1, "r": 0.10, "v": 0.5, "shy": 2.6, "size": 0.48, "in": {"abyss": 4, "vents": 2, "dock": 1}},
	"f_gold": {"n": 1, "r": 0.05, "v": 2.2, "shy": 6.0, "size": 0.50, "in": {"any": 1}},
}

class Shoal:
	var kind: String
	var info: Dictionary
	var zone: String
	var home: Vector3
	var goal: Vector3
	var last: Vector3              # where it came from: always a way back
	var vel: Vector3 = Vector3.FORWARD
	var clock: float = 0.0
	var fear: float = 0.0
	var spots: PackedColorArray = PackedColorArray()     # like INSTANCE_CUSTOM
	var gone: float = 0.0
	var left: int = 0
	var node: MultiMeshInstance3D
	var mat: ShaderMaterial
	var close: bool = true

var world: World
var player: Player
var all: Array[Shoal] = []
var _ball: SphereShape3D = SphereShape3D.new()


## Puts every shoal somewhere above the sea floor. spots = places on the floor, zone -> positions.
func fill(spots: Dictionary) -> void:
	for kind: String in KINDS.keys():
		for z: String in (KINDS[kind]["in"] as Dictionary).keys():
			var zone: String = z if z != "any" else ["reef", "meadow", "kelp", "wreck", "ruins"].pick_random()
			var here: Array = (spots.get(zone, []) as Array).duplicate()
			here.shuffle()
			var put: int = 0
			for i: int in 60:
				if put >= int(KINDS[kind]["in"][z]) or here.is_empty():
					break
				var p: Vector3 = (here[i % here.size()] as Vector3) + Vector3(randf_range(-3, 3), randf_range(1.6, 5.0), randf_range(-3, 3))
				if _wet(p) and _free(p, _girth(KINDS[kind])):
					_add(kind, zone, p)
					put += 1


func _girth(k: Dictionary) -> float:
	return minf(float(k["r"]) * 0.75 + float(k["size"]) * 0.5, 1.4)


func _wet(p: Vector3) -> bool:
	return p.y < world.water_level(p) - 1.2


func _free(p: Vector3, r: float) -> bool:
	_ball.radius = r
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.collision_mask = 1
	q.transform.origin = p
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _clear(a: Vector3, b: Vector3, r: float) -> bool:
	_ball.radius = r
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.collision_mask = 1
	q.transform.origin = a
	q.motion = b - a
	return get_world_3d().direct_space_state.cast_motion(q)[0] >= 1.0


func _add(kind: String, zone: String, p: Vector3) -> Shoal:
	var s: Shoal = Shoal.new()
	s.kind = kind
	s.info = KINDS[kind]
	s.zone = zone
	s.home = p
	s.goal = p
	s.last = p
	s.clock = randf() * 60.0
	s.vel = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var n: int = int(s.info["n"])
	var r: float = float(s.info["r"])
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Models.get_mesh("loot_" + kind)
	mm.instance_count = n
	for i: int in n:      # an egg-shaped cloud, longer than it is high
		var a: float = i * 2.39996
		var y: float = 0.0 if n == 1 else 1.0 - 2.0 * (i + 0.5) / n
		var k: float = sqrt(1.0 - y * y) * randf_range(0.55, 1.0)
		var at: Vector3 = Vector3(cos(a) * k * 0.80, y * 0.55, sin(a) * k * 1.25) * r * (0.0 if n == 1 else 1.0)
		s.spots.append(Color(at.x, at.y, at.z, fposmod(i * 0.61803 + randf() * 0.1, 1.0)))
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, s.spots[i])
	s.left = n
	s.mat = ShaderMaterial.new()
	s.mat.shader = load("res://scripts/fish.gdshader")
	s.mat.set_shader_parameter("len", float(s.info["size"]))
	s.mat.set_shader_parameter("amp", _amp(s))
	s.node = MultiMeshInstance3D.new()
	s.node.multimesh = mm
	s.node.material_override = s.mat
	s.node.custom_aabb = AABB(-Vector3.ONE * (r * 2.4 + 0.8), Vector3.ONE * (r * 4.8 + 1.6))
	s.node.visible = false
	add_child(s.node)
	s.node.global_transform = Transform3D(Basis.looking_at(s.vel, Vector3.UP), p)
	all.append(s)
	return s


func _amp(s: Shoal) -> float:
	return 0.06 if int(s.info["n"]) == 1 else 0.10 + float(s.info["r"]) * 0.12


func _spread(s: Shoal) -> float:
	return 1.0 + 0.9 * s.fear


## Where fish i of a shoal is right now. The same sums as in fish.gdshader.
func place(s: Shoal, i: int) -> Vector3:
	var c: Color = s.spots[i]
	var t: float = s.clock
	return s.node.global_transform * (Vector3(c.r, c.g, c.b) * _spread(s) + _amp(s) * Vector3(sin(t * 0.7 + c.a * 6.28), 0.5 * sin(t * 0.9 + c.a * 11.0), sin(t * 0.5 + c.a * 17.0)))


## The first fish between a and b: [shoal, number, where], or empty.
func hit(a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	var best: float = 1e9
	var way: Vector3 = b - a
	var l2: float = maxf(way.length_squared(), 1e-6)
	for s: Shoal in all:
		if not s.node.visible or s.node.global_position.distance_to(a) > way.length() + float(s.info["r"]) * 2.4 + 1.5:
			continue
		var reach: float = maxf(0.12, float(s.info["size"]) * 0.34)      # small ones are not harder than they look
		for i: int in s.spots.size():
			if s.spots[i].a < 0.0:
				continue
			var p: Vector3 = place(s, i)
			var k: float = clampf((p - a).dot(way) / l2, 0.0, 1.0)
			if (a + way * k).distance_to(p) < reach and k < best:
				best = k
				out = [s, i, p]
	return out


## The fish a net of this size would catch on its way from a to b: [shoal, number, place] or nothing.
func scoop(a: Vector3, b: Vector3, r: float) -> Array:
	for s: Shoal in all:
		if not s.node.visible or s.node.global_position.distance_to(b) > float(s.info["r"]) * 2.4 + 1.5:
			continue
		for i: int in s.spots.size():
			if s.spots[i].a >= 0.0:
				var p: Vector3 = place(s, i)
				if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) < r + minf(float(s.info["size"]) * 0.2, 0.12):
					return [s, i, p]
	return []


## Takes a fish out of its shoal.
func take_fish(s: Shoal, i: int) -> void:
	var c: Color = s.spots[i]
	var at: Vector3 = place(s, i)
	s.spots[i] = Color(c.r, c.g, c.b, -1.0 - c.a)
	s.node.multimesh.set_instance_custom_data(i, s.spots[i])
	s.left -= 1
	s.gone = BACK
	fright(at, 7.0)


## ... and gives it to you as a thing you can hold.
func catch_fish(s: Shoal, i: int) -> Loose:
	var at: Vector3 = place(s, i)
	take_fish(s, i)
	var l: Loose = Loose.make(s.kind)
	l.freeze = true
	world.add_child(l)
	l.global_transform = Transform3D(s.node.global_basis.orthonormalized(), at)
	return l


func fright(at: Vector3, reach: float) -> void:
	for s: Shoal in all:
		var d: float = s.node.global_position.distance_to(at)
		if d < reach + float(s.info["r"]) and s.node.visible:
			if s.fear < 0.3:
				_flee(s, at)
			s.fear = 1.0


## The closest shoal of a kind ("" = any) that still has fish.
func nearest(kind: String, p: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for s: Shoal in all:
		if s.left > 0 and (kind == "" or s.kind == kind) and (best == Vector3.INF or s.node.global_position.distance_to(p) < best.distance_to(p)):
			best = s.node.global_position
	return best


func _flee(s: Shoal, from: Vector3) -> void:
	var p: Vector3 = s.node.global_position
	var away: Vector3 = p - from
	away.y = clampf(away.y, -0.6, 0.8)
	away = away.normalized() if away.length() > 0.05 else Vector3.RIGHT
	for k: int in 5:
		var to: Vector3 = p + away.rotated(Vector3.UP, [0.0, 0.7, -0.7, 1.4, -1.4][k]) * randf_range(5.0, 8.0)
		if _wet(to) and _clear(p, to, _girth(s.info) * 0.6):
			s.last = p
			s.goal = to
			return
	s.goal = s.last


func _wander(s: Shoal) -> void:
	var p: Vector3 = s.node.global_position
	for k: int in 3:
		var a: float = randf() * TAU
		var to: Vector3 = s.home + Vector3(cos(a) * randf_range(2.0, 11.0), randf_range(-0.8, 2.6), sin(a) * randf_range(2.0, 11.0))
		if _wet(to) and _clear(p, to, _girth(s.info)):
			s.last = p
			s.goal = to
			return
	s.goal = s.last if s.last.distance_to(p) > 1.0 else s.home


func _process(dt: float) -> void:
	if player == null:
		return
	var head: Vector3 = player.head_pos()
	var here: String = world.area_of(world._zone)
	var hurry: float = (player.velocity as Vector3).length()
	for s: Shoal in all:
		var d: float = s.node.global_position.distance_to(head)
		if s.gone > 0.0:
			s.gone -= dt
			if s.gone <= 0.0:
				if d > 16.0:
					_refill(s)
				else:
					s.gone = 5.0
		var see: bool = d < SEEN and world.area_of(s.zone) == here or (d < 28.0 and world.area_of(s.zone) in (World.NEXT.get(here, []) as Array))
		if see != s.node.visible:
			s.node.visible = see
		if not see:
			continue
		if (d < 13.0) != s.close:
			s.close = d < 13.0
			s.node.multimesh.mesh = Models.get_mesh("loot_" + s.kind) if s.close else Models.plain("loot_" + s.kind)
		var room: float = d - float(s.info["r"])
		if s.fear < 0.3 and ((room < float(s.info["shy"]) and hurry > 2.6) or room < 0.35):
			_flee(s, head)
			s.fear = 1.0
		s.fear = maxf(0.0, s.fear - dt * 0.45)
		s.clock += dt * (1.0 + 1.8 * s.fear)
		var to: Vector3 = s.goal - s.node.global_position
		if to.length() < 0.8:
			_wander(s)
			to = s.goal - s.node.global_position
		var fast: float = float(s.info["v"]) * (1.0 + 0.25 * sin(s.clock * 0.35)) + 4.4 * s.fear * s.fear
		s.vel = s.vel.lerp(to.normalized() * minf(fast, 0.25 + to.length() * 2.0), 1.0 - exp(-(1.3 + 5.0 * s.fear) * dt))
		s.node.global_position += s.vel * dt
		var look: Vector3 = Vector3(s.vel.x, clampf(s.vel.y, -0.5 * Vector2(s.vel.x, s.vel.z).length(), 0.5 * Vector2(s.vel.x, s.vel.z).length()), s.vel.z)
		if look.length() > 0.05:
			s.node.global_basis = s.node.global_basis.orthonormalized().slerp(Basis.looking_at(look.normalized(), Vector3.UP), 1.0 - exp(-(2.2 + 5.0 * s.fear) * dt)).orthonormalized()
		s.mat.set_shader_parameter("clock", s.clock)
		s.mat.set_shader_parameter("spread", _spread(s))
		s.mat.set_shader_parameter("key_color", world._key)
		s.mat.set_shader_parameter("shade_color", world._shade)
		if s.kind == "f_puffer":
			s.mat.set_shader_parameter("puff", smoothstep(0.0, 0.5, s.fear))


func _refill(s: Shoal) -> void:
	for i: int in s.spots.size():
		var c: Color = s.spots[i]
		if c.a < 0.0:
			s.spots[i] = Color(c.r, c.g, c.b, -1.0 - c.a)
			s.node.multimesh.set_instance_custom_data(i, s.spots[i])
	s.left = s.spots.size()
	s.gone = 0.0
