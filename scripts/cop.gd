class_name Cop
extends Person
## A police officer on foot. Runs to where you were last seen, looks around, tells the others, and grabs you when you stand still.
## With three stars and more they have pistols. They search the way people do: first the last place, then the way you were running, then further and further out.

enum { RUSH, HUNT, SEARCH, WALK_HOME, POST }

var law: Law
var job: int = RUSH
var sees_you: bool = false
var known_t: float = 0.0           ## you have seen this one lately
var gun: bool = false
var leaving: bool = false
var turn: int = 0                  ## which one of the team: they spread out
var post: Vector3 = Vector3.INF    ## the officer at the desk of the station: back there when nothing is wrong
var post_yaw: float = 0.0
var _notice: float = 0.0
var _look_t: float = 0.0
var _way_t: float = 0.0
var _shot_t: float = 2.0
var _wait: float = 0.0
var _gun: MeshInstance3D
var _bag: Gear = null              # your bag, lying in the street


func is_cop() -> bool:
	return true


## What they bring along.
func arm(stars: int) -> void:
	health = 90.0 + 25.0 * stars
	gun = stars >= 3
	if gun and _gun == null:
		_gun = MeshInstance3D.new()
		_gun.mesh = Models.get_mesh("gun_pistol")
		var s: MeshInstance3D = MeshInstance3D.new()
		s.mesh = Models.get_mesh("gun_pistol_slide")
		_gun.add_child(s)
		_gun.visible = false
		crowd.add_child(_gun)


func drop_all() -> void:
	if _gun != null:
		_gun.queue_free()
		_gun = null


func hurry_to(p: Vector3) -> void:
	if not up_and_about() or state == STUMBLE or sees_you:
		return
	job = RUSH
	state = WALK
	leaving = false
	_bag = null
	mood = "mean"
	_run_to(p + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 3.1)


## Nothing left to do here.
func stand_down() -> void:
	sees_you = false
	_notice = 0.0
	talking = false
	eyes_on = Vector3.INF
	mood = "fine"
	_bag = null
	leaving = post == Vector3.INF
	job = WALK_HOME if leaving else POST
	if up_and_about() and state != STUMBLE:
		state = WALK
		_run_to(crowd.away_from(pos, crowd.eye) if leaving else post, 0.9)


func _run_to(p: Vector3, v: float) -> void:
	var a: String = ("gunrun" if gun else "run") if v > 1.6 else ("aimwalk" if gun and job == SEARCH else "walk")
	if act != a and doll == null:
		play(a, 0.2)
	_way_t = 0.45
	go(crowd.ways.ground(p), v * tall, true)


## A bit slower than you can run if you keep going, and a bit faster with every star.
func fast() -> float:
	return 2.85 + 0.15 * Game.stars


## Close enough to hold you?
func holding(you: Vector3) -> bool:
	return state == WALK and doll == null and Vector2(pos.x - you.x, pos.z - you.z).length() < 1.0 and you.y > pos.y - 0.2 and you.y < pos.y + 1.35


func arrived() -> void:
	if _bag != null:
		return
	if job == POST:
		play("behind", 0.3)
	elif job == RUSH and not sees_you:
		job = SEARCH
		_wait = randf_range(0.6, 1.6)
		play("lookout", 0.2)
	elif job == SEARCH:
		_wait = randf_range(1.0, 2.6)
		play(["lookout", "radio"][randi() % 2] if not gun else "aim", 0.25)


func update(dt: float, far: float) -> void:
	super.update(dt, far)
	if _gun == null or id < 0:
		return
	_gun.visible = far < 40.0 and doll == null and act in ["aim", "aimwalk", "gunrun"]
	if _gun.visible:   # the pistol lies in the right hand and points along the arm
		var b: Transform3D = crowd.folk.at[id] * crowd.folk.bone_at(id, 8)
		var f: Vector3 = b * crowd.folk.joints[8]
		var d: Vector3 = (b.basis * Vector3(0.7071, -0.7071, 0)).normalized()
		var up: Vector3 = (b.basis * Vector3(0, 0, -1)).normalized()
		if act != "gunrun":
			d = ((crowd.eye if sees_you else f + forward()) - f).normalized()
			up = Vector3.UP
		_gun.global_transform = Transform3D(Basis.looking_at(d, up if absf(d.dot(up)) < 0.95 else Vector3.RIGHT).scaled(Vector3.ONE * 0.78), f + d * 0.05)


func think(dt: float) -> void:
	known_t -= dt
	stay -= dt
	_way_t -= dt
	if state == STUMBLE or state == UP:
		if done():
			after_blow()
		return
	_watch(dt)
	if not Game.wanted():
		if leaving:
			if step >= way.size() and not asked:
				_run_to(crowd.away_from(pos, crowd.eye), 0.9)
		elif post != Vector3.INF:
			_mind_the_desk()
		return
	var you: Vector3 = crowd.eye
	var d: float = pos.distance_to(you)
	if sees_you:
		job = HUNT
		_bag = null
		_chase(d, you)
	elif law.phase == Law.SEEN and law.last != Vector3.INF:   # a colleague sees you and says where
		_bag = null
		if _way_t <= 0.0 and not asked:
			_cut_off(law.last)
	elif job == HUNT or job == POST or job == WALK_HOME:   # just lost you: on to the last place, and a bit further the way you ran
		job = RUSH
		_run_to(law.last + law.going.limit_length(3.0) * (0.6 + 0.4 * (turn % 3)), 3.0)
	elif not _take_bag():
		if step >= way.size() and not asked:
			_wait -= dt
			if _wait <= 0.0:
				_next_place()


## At the desk of the station: typing, and looking at whoever comes in.
func _mind_the_desk() -> void:
	var d: float = pos.distance_to(crowd.eye)
	if pos.distance_to(post) > 0.35:
		if step >= way.size() and not asked:
			_run_to(post, 0.9)
		return
	if speed < 0.02:
		yaw = lerp_angle(yaw, post_yaw, 0.3)
		if act != "behind":
			play("behind", 0.3)
	eyes_on = crowd.eye if d < 4.5 else Vector3.INF


## Your bag lies somewhere they can see it: they take it along.
func _take_bag() -> bool:
	if _bag != null and (not is_instance_valid(_bag) or _bag.state != Gear.LOOSE):
		_bag = null
	if _bag == null:
		for n: Node in crowd.get_tree().get_nodes_in_group("gear"):
			var g: Gear = n
			if g.kind == "bag" and g.state == Gear.LOOSE and not g.has_meta("kept") and g.global_position.distance_to(pos) < 9.0 and absf(g.global_position.y - pos.y) < 1.2 and crowd.clear(eye(), g.global_position + Vector3.UP * 0.15):
				_bag = g
				_run_to(g.global_position, 1.9)
				return true
		return false
	eyes_on = _bag.global_position
	if Vector2(_bag.global_position.x - pos.x, _bag.global_position.z - pos.z).length() < 0.55:
		halt()
		play("lookout", 0.2)
		eyes_on = Vector3.INF
		law.confiscate(_bag)
		_bag = null
		_wait = 1.0
	elif step >= way.size() and not asked:
		if _way_t < -1.5:   # can't get to it
			_bag.set_meta("kept", true)
			_bag = null
		else:
			_run_to(_bag.global_position, 1.9)
	return true


## Eyes: far by day, less by night, only in front of them, and it takes a moment to be sure.
func _watch(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0:
		return
	_look_t = 0.13
	var e: Vector3 = eye()
	var you: Vector3 = crowd.eye
	var d: float = e.distance_to(you)
	var far: float = 17.0 if Game.night else 27.0
	var can: bool = false
	if d < far and (d < 2.2 or forward().dot((you - e).normalized()) > (0.15 if not sees_you else -0.3)):
		can = crowd.clear(e, you) or crowd.clear(e, you + Vector3.DOWN * 0.3)
	if can and not Game.wanted() and crowd.armed() and d < 12.0:   # you walk up to the police with a weapon in your hand
		_notice += 0.13
		if _notice > 1.0:
			law.report("gun", you, true)
		return
	if can and Game.wanted() and law.knows_you(d, you):
		_notice = minf(1.0, _notice + 0.13 * clampf(3.2 - d / far * 2.4, 0.8, 3.2) * (2.0 if law.phase == Law.SEEN else 1.0))
	else:
		_notice = maxf(0.0, _notice - 0.07)
	var was: bool = sees_you
	sees_you = can and _notice > 0.45
	if sees_you:
		law.see(you)
		eyes_on = you
		mood = "angry" if d < 9.0 else "mean"
		talking = d < 12.0
	elif was:
		talking = false
		eyes_on = Vector3.INF
		mood = "mean"
	elif can and d < 6.0:
		eyes_on = you
	elif _bag == null:
		eyes_on = Vector3.INF


func _chase(d: float, you: Vector3) -> void:
	var flat: float = Vector2(pos.x - you.x, pos.z - you.z).length()
	var up: float = you.y - pos.y
	_shot_t -= 0.13
	if flat < 0.82 and up < 1.35:   # got you
		halt()
		_turn_to(you, 0.26)
		if act != "arrest" or done():
			play("arrest", 0.08)
		return
	if gun and d < 15.0 and (flat > 2.4 or up > 1.5):   # stands still to aim, then runs on
		if _shot_t < 0.9:
			halt()
			if act != "aim":
				play("aim", 0.16)
			_turn_to(you, 0.2)
			if _shot_t <= 0.0 and speed < 0.3:
				_fire(d, you)
			return
	if up > 1.6 and flat < 2.4:   # you are up on something: wait below
		halt()
		_turn_to(you, 0.13)
		if act != "point" and act != "aim":
			play("aim" if gun else "point", 0.2)
		return
	if _way_t <= 0.0 and not asked:
		if flat < 4.0 or turn % 3 == 0:
			_run_to(Vector3(you.x, pos.y, you.z), fast())
		else:
			_cut_off(you)


## Not all in one line: some run ahead of you, some come from the side.
func _cut_off(p: Vector3) -> void:
	var v: Vector3 = law.going * Vector3(1, 0, 1)
	var side: Vector3 = v.normalized().cross(Vector3.UP) if v.length() > 0.5 else Vector3.RIGHT.rotated(Vector3.UP, turn * 2.1)
	match turn % 3:
		0: _run_to(p, fast())
		1: _run_to(p + v.limit_length(3.0) * 1.6, fast())
		2: _run_to(p + side * 4.0 + v.limit_length(3.0) * 0.8, fast())
	_way_t = 0.8


## Searching: around the last place, each one in a different direction, further out every time.
func _next_place() -> void:
	job = SEARCH
	var r: float = law.search_radius()
	var a: float = turn * 2.4 + randf_range(-0.6, 0.6)
	var c: Vector3 = law.last if law.last != Vector3.INF else pos
	var goal: Vector3 = c + Vector3(cos(a), 0, sin(a)) * randf_range(0.3, 1.0) * r
	if randf() < 0.35:
		var s: Vector3 = crowd.ways.somewhere(c, 2.0, r, 0.0)
		if s != Vector3.INF:
			goal = s
	_run_to(goal, 1.05 if randf() < 0.6 else 2.4)
	turn += 1


## A shot at you. Far away or while you move fast they mostly miss.
func _fire(d: float, you: Vector3) -> void:
	_shot_t = randf_range(1.7, 2.8)
	var a: Vector3 = _gun.global_position if _gun != null else eye()
	var v: float = crowd.city.player.velocity.length() / Game.m
	var hit: bool = randf() < clampf(0.62 - d * 0.022 - v * 0.05, 0.08, 0.6)
	var goal: Vector3 = you + Vector3.DOWN * 0.12 + (Vector3.ZERO if hit else Vector3(randf_range(-1, 1), randf_range(-0.4, 0.7), randf_range(-1, 1)).normalized() * randf_range(0.35, 0.8))
	var dir: Vector3 = (goal - a).normalized()
	var h: Dictionary = crowd.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + dir * (d + (0.0 if hit else 14.0)), 1))
	Fx.flash(Transform3D(Basis.looking_at(dir), a + dir * 0.12), 0.8)
	Fx.trail(a, h["position"] if not h.is_empty() else a + dir * (d - 0.25 if hit else d + 14.0))
	Sfx.play("shot_pistol", a, 3.0, 0.05)
	crowd.witness(a, 22.0, 0.9, "police", null, true)   # everybody else runs
	if not h.is_empty():
		Fx.hole(h["position"], h["normal"])
		Fx.puff(h["position"], h["normal"], Color(0.80, 0.78, 0.74))
		if (h["collider"] as Node).has_method("shot_at"):
			(h["collider"] as Node).call("shot_at", h["position"], dir, 20.0)
	elif hit:
		crowd.hurt_player(9.0, a, "bullet")


# --- trouble: officers don't run away --------------------------------------------------

func scare(level: float, at: Vector3, why: String, seen: bool) -> void:
	if not up_and_about():
		return
	if seen and why in ["shove", "gun"] and level > 0.3:   # you lay hands on an officer, or point a weapon at one
		law.report("gun" if why == "gun" else "hit", crowd.eye, true)
		_notice = 1.0


func after_blow() -> void:
	state = WALK
	job = HUNT if sees_you else RUSH
	mood = "angry"
	_way_t = 0.0
	if not sees_you and law.last != Vector3.INF:
		_run_to(law.last, 3.0)


func hurt(amount: float) -> void:
	super.hurt(amount)
	law.report("cop_shot" if amount > 12.0 else "cop", crowd.eye, true)


## You grabbed one.
func fall(v: Vector3, spin: Vector3 = Vector3.ZERO) -> bool:
	sees_you = false
	return super.fall(v, spin)
