class_name Shots
extends RefCounted
## Bullets: they go in, sometimes out again, and on into whatever is behind.

static func fire(by: Item, from: Vector3, muzzle: Vector3, dir: Vector3, d: Dictionary) -> void:
	var space: PhysicsDirectSpaceState3D = by.get_world_3d().direct_space_state
	var skip: Array[RID] = [by.get_rid()]
	if by.player != null:
		for p: Paw in by.player.paws:
			if p.item != null:
				skip.append(p.item.get_rid())
	var left: float = 1.0
	var at: Vector3 = from
	var far: float = 0.0
	var end: Vector3 = from + dir * 140.0
	var seen: Dictionary = {}
	for step: int in 7:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, from + dir * 140.0, 1 | 2 | 8)
		q.exclude = skip
		var h: Dictionary = space.intersect_ray(q)
		if h.is_empty():
			break
		var hit: Vector3 = h["position"]
		far += at.distance_to(hit)
		end = hit
		var o: Object = h["collider"]
		if o.has_meta(&"dummy"):
			var who: Dummy = o.get_meta(&"dummy")
			var b: int = o.get_meta(&"part")
			var weak: float = clampf(1.15 - far / float(d["fall"]), 0.10, 1.0) if d.has("fall") else clampf(1.1 - far / 160.0, 0.5, 1.0)
			var need: float = [0.50, 0.55, 0.45, 0.22, 0.18, 0.12, 0.22, 0.18, 0.12][b] * who.size
			var out: Vector3 = _exit(space, o, hit, dir, 0.55 * who.size)
			var through: bool = float(d["pierce"]) * left * weak > need and out != Vector3.INF
			if d.has("nails"):
				who.shot(b, hit, dir, float(d["push"]), float(d["hole"]), float(d["hurt"]))
				_nail(space, who, b, o, hit, dir, skip)
				end = hit
				break
			who.shot(b, hit, dir, float(d["push"]) * left * weak, float(d["hole"]), float(d["hurt"]) * left * weak, out if through else Vector3.INF)
			if not seen.has(who):
				seen[who] = true
				if seen.size() > 1:
					Game.tell("through", {"dummy": who})
			if not through:
				break
			left -= need / maxf(float(d["pierce"]), 0.01)
			skip.append((o as CollisionObject3D).get_rid())
			at = out + dir * 0.004
			end = out + dir * 0.3
			continue
		if o is RigidBody3D:
			(o as RigidBody3D).apply_impulse(dir * minf(float(d["push"]) * 0.35, 3.0) * left, hit - (o as RigidBody3D).global_position)
			Sfx.play("clank_metal", hit, -6.0)
			Fx.puff(hit, h["normal"], 5, Color(1.0, 0.75, 0.4), 0.007, 4.0, 1.0, 0.25)
			break
		if o.has_method("struck"):
			o.call("struck", hit, dir, float(d["push"]) * left)
		if d.has("nails"):
			Fx.stick_nail(o as Node3D, hit, dir)
			Sfx.play("nail_wall", hit, -4.0)
			break
		Fx.bullet_hole(hit, h["normal"], float(d["hole"]) * 1.8)
		Fx.puff(hit, h["normal"], 5, Color(0.55, 0.52, 0.50), 0.012, 3.0)
		Fx.smoke(hit, (h["normal"] as Vector3) * 0.8, 0.05, Color(0.62, 0.58, 0.56, 0.4), 0.5, 2.6)
		Sfx.play("hit_wall", hit, -6.0, 0.15)
		break
	if float(d["flash"]) > 0.0 and randf() < (0.35 if d.has("pellets") else 0.8):
		Fx.tracer(muzzle, end)


## Where the bullet would leave this part again: look back from the other side.
static func _exit(space: PhysicsDirectSpaceState3D, o: Object, hit: Vector3, dir: Vector3, deep: float) -> Vector3:
	var skip: Array[RID] = []
	for i: int in 6:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(hit + dir * deep, hit, Dummy.LAYER)
		q.exclude = skip
		var h: Dictionary = space.intersect_ray(q)
		if h.is_empty():
			return Vector3.INF
		if h["collider"] == o:
			return h["position"]
		skip.append(h["rid"])
	return Vector3.INF


## A nail goes into the body and on into what is right behind it: wall, floor or another body.
static func _nail(space: PhysicsDirectSpaceState3D, who: Dummy, b: int, o: Object, hit: Vector3, dir: Vector3, skip: Array[RID]) -> void:
	Fx.stick_nail(o as Node3D, hit, dir)
	Sfx.play("nail_body", hit, 0.0)
	skip.append((o as CollisionObject3D).get_rid())
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(hit, hit + dir * 0.42 * who.size, 1 | 2)
	q.exclude = skip
	var h: Dictionary = space.intersect_ray(q)
	if h.is_empty():
		return
	var other: Object = h["collider"]
	if other.has_meta(&"dummy") and other.get_meta(&"dummy") == who:
		return
	var n: Hold = Hold.make(who, b, hit + dir * 0.03, other as CollisionObject3D, Fx.me)
	Fx.keep_nail(n)
	Game.tell("nailed", {"dummy": who})
	who.give_points("NAILED", 12, hit)
