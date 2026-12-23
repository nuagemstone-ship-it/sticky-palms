class_name Crowd
extends Node3D
## Everybody around you: who shows up, who leaves, what they do next, and what happens when you bump into them, shove, grab or throw them.
## Only the streets near you are populated. People appear and leave where you can't see it.

signal reported(p: Person)                 ## somebody called the police about what they saw

const DAY: int = 22
const NIGHT: int = 9
const DOLLS: int = 8
const SEEN: float = 24.0                   ## this close somebody can tell what you are doing

var city: City
var ways: Ways
var folk: Folk
var people: Array[Person] = []
var dolls: Array[Doll] = []
var eye: Vector3 = Vector3.ZERO            ## your head
var ahead: Vector3 = Vector3.FORWARD
var seats_taken: Dictionary = {}
var on: bool = true                        ## false: nobody new comes (tests, pictures)
var target: Person = null                  ## who your gun points at
var target_t: float = 0.0
var _lives: Array[int] = []
var _new_t: float = 0.0
var _filled: bool = false
var _seats: Array = []
var _touch: Dictionary = {}                # person -> until you can shove them again
var _bodies: Array[AnimatableBody3D] = []


func _ready() -> void:
	Game.crowd = self
	ways = Ways.new()
	add_child(ways)
	folk = Folk.new()
	add_child(folk)
	for i: int in DOLLS:
		var d: Doll = Doll.new()
		d.slot = i
		add_child(d)
		dolls.append(d)
	for i: int in range(DOLLS, Folk.LIVE):
		_lives.append(i)
	_seats = city.data["seats"]
	folk.set_night(1.0 if Game.night else 0.0)


func _exit_tree() -> void:
	if Game.crowd == self:
		Game.crowd = null


func set_night(n: bool) -> void:
	folk.set_night(1.0 if n else 0.0)
	for p: Person in people.duplicate():   # you slept: everybody went about their business
		if not p.fixed:
			remove(p)
	_filled = false


# --- who is here -------------------------------------------------------------------

func add(p: Person) -> Person:
	if p.id < 0:
		return null
	people.append(p)
	var b: AnimatableBody3D = _bodies.pop_back() if not _bodies.is_empty() else null
	if b == null:
		b = AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_mask = 0
		for s: Array in [[0.15, 0.86, 0.44], [0.135, 0.27, 0.96]]:
			var c: CollisionShape3D = CollisionShape3D.new()
			var k: CapsuleShape3D = CapsuleShape3D.new()
			k.radius = s[0]
			k.height = maxf(s[1], 2.0 * float(s[0]))
			c.shape = k
			c.position.y = s[2]
			b.add_child(c)
		add_child(b)
	p.hull = b
	b.set_meta("person", p)
	b.global_position = p.pos
	solid(p, true)
	folk.at[p.id] = Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3(p.wide, p.tall, p.wide)), p.pos)
	return p


func remove(p: Person) -> void:
	p.leave_seat()
	if p is Cop:
		(p as Cop).drop_all()
	if p.doll != null:
		return_doll(p.doll)
		p.doll = null
	if p.live >= 0:
		give_live(p.live)
		p.live = -1
	solid(p, false)
	p.hull.global_position = Vector3(0, -90, 0)
	p.hull.remove_meta("person")
	_bodies.append(p.hull)
	p.hull = null
	folk.remove(p.id)
	p.id = -1
	people.erase(p)
	_touch.erase(p)


func solid(p: Person, yes: bool) -> void:
	if p.hull != null:
		p.hull.collision_layer = 8 if yes else 0


## How many people belong here right now.
func wanted_here() -> int:
	return NIGHT if Game.night else DAY


## Some streets are busier than others.
func busy(p: Vector3) -> float:
	if p.z > 53.0:
		return 0.12 if Game.night else 0.9
	if p.z < -95.0 or p.x < -108.0:
		return 0.15
	if p.x < -56.0 and p.z < -28.0:
		return 0.40
	return 1.0


func _come_and_go(dt: float) -> void:
	_new_t -= dt
	if _new_t > 0.0 or not ways.ready_yet():
		return
	_new_t = 0.25
	var n: int = 0
	for p: Person in people.duplicate():
		var d: float = p.pos.distance_to(eye)
		if p.is_cop():
			if d > 95.0 or ((p as Cop).leaving and d > 26.0 and (p.pos - eye).normalized().dot(ahead) < 0.25) or (p.state == Person.OUT and d > 30.0):
				remove(p)
			continue
		if p.fixed:
			continue
		var hidden: bool = (p.pos - eye).normalized().dot(ahead) < 0.25
		p.gone_t = p.gone_t + 0.25 if hidden else 0.0
		if d > 74.0 or (d > 42.0 and p.gone_t > 1.0) or (p.state == Person.OUT and d > 26.0 and p.gone_t > 2.0 and p.doll != null and p.doll.held.is_empty()):
			remove(p)
		else:
			n += 1
	if not on:
		_filled = true
		return
	var many: int = 7 if not _filled else 1
	for i: int in many:
		if n >= wanted_here():
			_filled = true
			break
		n += _newcomer(5.0 if not _filled else 20.0, 40.0)


## Somebody new, out of your sight (or all around you when the game starts).
func _newcomer(near: float, far: float) -> int:
	if folk.free.size() < 12:   # places kept for the police and for whoever stands behind a counter
		return 0
	if randf() < 0.42 and not Game.night:
		var s: int = _free_seat(eye, near, far, not _filled)
		if s >= 0:
			var p0: Person = add(Person.new(self, Looks.someone(_kind(_seat_at(s))), _seat_at(s), 0.0))
			if p0 != null:
				_sit(p0, s)
				return 1
			return 0
	var at: Vector3 = ways.somewhere(eye, near, far)
	if at == Vector3.INF or randf() > busy(at) or (_filled and not _unseen(at)):
		return 0
	var pair: bool = randf() < 0.30
	var a: float = randf() * TAU
	var p: Person = add(Person.new(self, Looks.someone(_kind(at)), at, a))
	if p == null:
		return 0
	if pair:
		var q: Person = add(Person.new(self, Looks.someone(_kind(at)), ways.ground(at + Vector3(-sin(a), 0, -cos(a)) * 0.56), a + PI))
		if q != null and q.pos.distance_to(at) > 0.4:
			_chat(p, q)
			return 2
		if q != null:
			what_now(q)
			what_now(p)
			return 2
	if randf() < 0.7:
		p.stroll(_goal(p))
	else:
		_hang_about(p)
	return 1


func _kind(p: Vector3) -> String:
	return "beach" if p.z > 47.5 else "street"


func _unseen(at: Vector3) -> bool:
	var to: Vector3 = at - eye
	if to.length() > 46.0 or to.normalized().dot(ahead) < 0.25:
		return true
	return not clear(eye, at + Vector3.UP * 0.8)


func _goal(p: Person) -> Vector3:
	for i: int in 5:
		var g: Vector3 = ways.somewhere(p.pos, 14.0, 46.0)
		if g != Vector3.INF and (g.z > 53.0) == (p.pos.z > 53.0) and randf() < busy(g) + 0.2:
			return g
	return p.pos


## What to do after this.
func what_now(p: Person) -> void:
	p.halt()
	p.friend = null
	p.talking = false
	if p.fixed:
		p.state = Person.SPOT
		return
	var r: float = randf()
	if p.act in ["sit", "sitphone", "sittalk", "lie", "lounge"]:
		p.stroll(_goal(p))
	elif p.state == Person.WALK and r < 0.30:
		_hang_about(p)
	elif r < 0.42 and not Game.night:
		var s: int = _free_seat(p.pos, 0.0, 9.0, true)
		if s >= 0 and p.pos.distance_to(_seat_at(s)) < 1.4:
			_sit(p, s)
			return
		p.stroll(ways.ground(_seat_at(s)) if s >= 0 else _goal(p))
	else:
		p.stroll(_goal(p))


func _hang_about(p: Person) -> void:
	p.state = Person.SPOT
	p.stay = randf_range(6.0, 22.0)
	p.mood = ["fine", "bored", "happy"][randi() % 3]
	var beach: bool = p.pos.z > 53.0
	var a: String = ["dance", "dance2", "idle", "wave", "phone", "idle"][randi() % 6] if beach else ["phone", "phone", "call", "wait", "cross", "idle", "idle"][randi() % 7]
	if a in ["dance", "dance2", "wave"]:
		p.mood = "happy"
	p.talking = a == "call"
	p.play(a, 0.35, randf())
	p.t = randf()


func _chat(a: Person, b: Person) -> void:
	for p: Person in [a, b]:
		p.state = Person.SPOT
		p.stay = randf_range(16.0, 50.0)
		p.play("idle", 0.0, randf())
	a.friend = b
	b.friend = a
	a.talking = true
	a.mood = "talk"
	b.mood = "happy"
	a.yaw = atan2(a.pos.x - b.pos.x, a.pos.z - b.pos.z)
	b.yaw = a.yaw + PI
	a.play("talk", 0.0, randf())


# --- benches, chairs, loungers, towels ------------------------------------------------

func _seat_at(i: int) -> Vector3:
	var p: Array = _seats[i]["p"]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _free_seat(from: Vector3, near: float, far: float, seen_ok: bool) -> int:
	for k: int in 10:
		var i: int = randi() % _seats.size()
		var at: Vector3 = _seat_at(i)
		var d: float = at.distance_to(from)
		if d >= near and d <= far and not seats_taken.has(i) and (seen_ok or _unseen(at)):
			return i
	return -1


func _sit(p: Person, i: int) -> void:
	seats_taken[i] = p
	p.seat = i
	var s: Dictionary = _seats[i]
	var k: String = str(s["k"])
	p.halt()
	p.pos = _seat_at(i)
	p._floor = p.pos.y
	p.yaw = wrapf(float(s["r"]) + PI, -PI, PI)
	p.speed = 0.0
	p.state = Person.SPOT
	p.stay = randf_range(20.0, 70.0)
	p.mood = ["fine", "happy", "bored"][randi() % 3]
	var a: String = "lounge" if k == "lounger" else ("lie" if k.begins_with("towel") else ["sit", "sit", "sitphone", "sittalk"][randi() % 4])
	if a == "sittalk":   # only with somebody to talk to
		a = "sit"
	p.play(a, 0.3 if p.hull != null and p.act != "idle" else 0.0)
	p.t = randf()


# --- every frame --------------------------------------------------------------------------

func _process(dt: float) -> void:
	if city.player == null or not city.player.is_inside_tree():
		return
	dt = minf(dt, 0.05)
	eye = city.player.head_pos()
	ahead = -city.player.cam.global_basis.z
	_come_and_go(dt)
	_hands(dt)
	for p: Person in people.duplicate():
		if p.id < 0:
			continue
		p.update(dt, p.pos.distance_to(eye) if p.doll == null else p.doll.middle().distance_to(eye))
		if p.id >= 0 and p.hull != null and p.doll == null:
			p.hull.global_transform = Transform3D(Basis(Vector3.UP, p.yaw), p.pos)
		if p.doll != null:
			_lying(p)
	folk.draw(eye)


func _lying(p: Person) -> void:
	var d: Doll = p.doll
	p.pos = d.middle()
	if d.speed() > 3.0:   # bowls others over
		for q: Person in people:
			if q != p and q.up_and_about() and q.pos.distance_squared_to(p.pos - Vector3.UP * 0.4) < 0.30:
				q.fall(d.parts[0].linear_velocity * 0.7 + Vector3.UP * 0.8)
				q.scare(0.7, p.pos, "hit", false)
	if d.middle().y < -20.0:
		remove(p)
		return
	if p.state == Person.OUT or not d.held.is_empty():
		return
	if d.calm > (0.7 if p.brave > 0.5 else 1.6) and d.since > 1.2:
		if city.water_level(d.middle()) > d.middle().y:   # not under water
			if d.since > 9.0 and p.gone_t > 0.5:
				remove(p)
			return
		p.rise()


# --- you among people ------------------------------------------------------------------------

## Everybody keeps a little distance.
func room_for(p: Person) -> Vector3:
	var o: Vector3 = Vector3.ZERO
	for q: Person in people:
		if q == p or q.doll != null:
			continue
		var d: Vector3 = p.pos - q.pos
		var l: float = d.x * d.x + d.z * d.z
		if l < 0.30 and l > 0.0001:
			l = sqrt(l)
			o += Vector3(d.x, 0, d.z) / l * (0.55 - l) * 3.0
	var y: Vector3 = p.pos - eye
	var m: float = Vector2(y.x, y.z).length()
	if m < 0.75 and m > 0.01 and absf(y.y) < 1.4 and p.state != Person.FIGHT and not p.is_cop():
		var side: Vector3 = Vector3(y.x, 0, y.z) / m
		o += (side * 0.6 + side.cross(Vector3.UP) * (0.7 if side.cross(Vector3.UP).dot(p.forward()) > 0.0 else -0.7)) * (0.75 - m) * 3.0
	return o


func _hands(dt: float) -> void:
	var pl: Player = city.player
	target_t = maxf(0.0, target_t - dt)
	if target_t <= 0.0:
		target = null
	for k: Person in _touch.keys():
		_touch[k] = float(_touch[k]) - dt
		if float(_touch[k]) <= 0.0:
			_touch.erase(k)
	if pl.frozen:
		return
	var m: float = Game.m   # speeds count in your own metres
	var v: Vector3 = pl.velocity if pl.velocity.length() > 0.1 else pl._recent(3)
	for p: Person in people.duplicate():
		if p.doll != null or p.id < 0 or _touch.has(p) or p.pos.distance_squared_to(eye) > 4.0:
			continue
		var top: Vector3 = p.pos + Vector3.UP * (1.02 if not p.act in ["sit", "sitphone", "sittalk", "cower", "lounge", "lie"] else 0.72) * p.tall
		var low: Vector3 = p.pos + Vector3.UP * 0.22
		for h: Hand in pl.hands:
			var c: Vector3 = Geometry3D.get_closest_point_to_segment(h.pos, low, top)
			var off: Vector3 = c - h.pos
			if off.length() > 0.155 + h.thick():
				continue
			var hit: Vector3 = h.world_vel if h.world_vel.length() < 14.0 else h.world_vel.limit_length(14.0)
			var into: float = hit.dot(off.normalized()) if off.length() > 0.02 else hit.length()
			var strong: float = maxf(into, hit.length() * 0.6)
			if into < 0.4 * m or h.doll != null:
				continue
			if strong > 3.6 * m:
				_touch[p] = 0.5
				h.buzz(0.9, 0.08)
				Sfx.play("thud_soft", c, 2.0)
				knock(p, hit * 0.95 + Vector3.UP * clampf(hit.length() * 0.25, 0.6, 2.2), 6.0, "hit")
				break
			elif strong > 1.5 * m:
				_touch[p] = 0.7
				h.buzz(0.5, 0.05)
				Sfx.play("thud_soft", c, -4.0)
				if p.state != Person.FIGHT:
					p.stumble(hit)
				witness(p.pos, 7.0, 0.30, "shove", p)
				p.scare(0.35, eye, "shove", true)
				p.brave = minf(1.0, p.brave + 0.12)   # shove somebody often enough and they shove back
				break
		if _touch.has(p) or p.doll != null:
			continue
		var flat: Vector2 = Vector2(p.pos.x - eye.x, p.pos.z - eye.z)
		if flat.length() < 0.36 and eye.y - 0.56 * Game.body() < p.pos.y + 1.0 and eye.y > p.pos.y:
			var way: Vector3 = Vector3(flat.x, 0, flat.y).normalized() if flat.length() > 0.02 else p.forward()
			var speed: float = v.dot(way)
			if speed > 4.0 * m:
				_touch[p] = 0.6
				Sfx.play("thud_soft", p.chest(), 3.0)
				for h: Hand in pl.hands:
					h.buzz(0.8, 0.09)
				knock(p, v * 0.75 + Vector3.UP * 1.2, 5.0, "hit")
			elif speed > 1.6 * m and p.state != Person.FIGHT:
				_touch[p] = 0.8
				p.stumble(way * 2.0)
				p.scare(0.25, eye, "shove", true)
			elif p.seat < 0:
				p.pos += way * (0.36 - flat.length()) * minf(1.0, dt * 8.0)


## Knocks somebody off their feet because of you.
func knock(p: Person, v: Vector3, harm: float, why: String) -> void:
	p.fear = maxf(p.fear, 0.5)
	p.saw = true
	p.crime = why
	p.told = false
	p.danger = eye
	p.hurt(harm)
	if not p.fall(v, Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))):
		p.stumble(v)
	witness(p.pos, 13.0, 0.62, why, p)


## A bullet, or the wires of the taser, hit somebody.
func shot(p: Person, harm: float, dir: Vector3, push: float, stun: bool) -> void:
	p.saw = true
	p.fear = 1.0
	p.crime = "shot"
	p.told = false
	p.danger = eye
	p.hurt(harm)
	if p.fall(dir * push + Vector3.UP * (0.9 if not stun else 0.2), Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3)) if not stun else Vector3.ZERO):
		if stun:
			p.doll.limp = 3.2
	else:
		p.stumble(dir * push)


## Something happens at a place. Everybody close enough who can see or hear it reacts. loud: heard through walls.
func witness(at: Vector3, reach: float, level: float, why: String, but: Person = null, loud: bool = false) -> void:
	if loud and Game.law != null:
		Game.law.heard(at, reach)
	for p: Person in people.duplicate():
		if p == but or p.id < 0 or p.is_cop():
			continue
		var d: float = p.pos.distance_to(at)
		if d > reach:
			continue
		var sees: bool = p.eye().distance_to(eye) < SEEN and clear(p.eye(), eye)
		if not sees and not loud:
			continue
		p.scare(level * (1.0 - 0.35 * d / reach), at, why, sees)


## You were caught or died: that settles everything people saw. Nobody phones about it any more.
func forget() -> void:
	for p: Person in people:
		p.saw = false
		p.crime = ""
		p.told = false
		if p.state == Person.CALL:
			p.stay = 99.0
			p._calm_down()


## Nothing solid between two points?
func clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()


func floor_at(p: Vector3) -> float:
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.55, p + Vector3.DOWN * 1.6, 1))
	return (h["position"] as Vector3).y if not h.is_empty() else -99.0


## A place to run to.
func away_from(p: Vector3, from: Vector3) -> Vector3:
	var best: Vector3 = p
	var good: float = -INF
	for i: int in 9:
		var g: Vector3 = ways.somewhere(p, 16.0, 40.0)
		if g == Vector3.INF:
			continue
		var s: float = g.distance_to(from) - g.distance_to(p) * 0.35 + (g - p).normalized().dot((p - from).normalized()) * 14.0
		if s > good:
			good = s
			best = g
	return best


## Do you have a weapon in your hand?
func armed() -> bool:
	for h: Hand in city.player.hands:
		if h.gear != null and h.gear.kind == "gun":
			return true
	return false


func aimed_at(p: Person) -> bool:
	return target == p


## Your gun points at somebody.
func aim_at(p: Person) -> void:
	var new: bool = target != p
	target = p
	target_t = 0.35
	if new and p.is_cop() and p.pos.distance_to(eye) < 14.0 and clear(p.eye(), eye):
		p.scare(0.9, eye, "gun", true)
	if new and p.up_and_about() and not p.is_cop() and p.state != Person.HANDS and p.pos.distance_to(eye) < 9.0:
		p.scare(0.9, eye, "gun", true)
		witness(p.pos, 9.0, 0.7, "gun", p)


func hurt_player(amount: float, from: Vector3, how: String) -> void:
	Sfx.play("thud_soft", (from + eye) * 0.5, 4.0 if how == "fist" else 0.0)
	Game.hurt(amount)


# --- grabbing ------------------------------------------------------------------------------------

## The person whose arm, leg or shirt is closest to a hand, and which piece of them. Empty if nobody is that close.
func within_reach(p: Vector3, reach: float) -> Array:
	var best: Array = []
	var d: float = reach
	for q: Person in people:
		if q.doll != null:
			if q.doll.middle().distance_squared_to(p) < 1.7:
				var n: Array = q.doll.nearest(p)
				if float(n[1]) < d:
					d = n[1]
					best = [q, n[0]]
			continue
		if q.pos.distance_squared_to(p) > 1.9:
			continue
		var at: Transform3D = folk.at[q.id]
		for i: int in Doll.PIECES.size():
			var b: Transform3D = at * folk.bone_at(q.id, int(Doll.PIECES[i][0]))
			var g: float = Geometry3D.get_closest_point_to_segment(p, b * (Doll.PIECES[i][1] as Vector3), b * (Doll.PIECES[i][2] as Vector3)).distance_to(p) - float(Doll.PIECES[i][3])
			if g < d:
				d = g
				best = [q, i]
	return best


func grab(h: Hand, r: Array) -> bool:
	var p: Person = r[0]
	if p.doll == null:
		p.saw = true
		p.fear = maxf(p.fear, 0.6)
		p.danger = eye
		p.crime = "grab"
		p.told = false
		if not p.fall(h.world_vel * 0.3):
			return false
		witness(p.pos, 11.0, 0.5, "grab", p)
	p.doll.held[int(r[1])] = h
	h.doll = p.doll
	h.piece = int(r[1])
	h.buzz(0.6, 0.05)
	Sfx.play("grab", h.pos, 0.0)
	return true


func let_go(h: Hand) -> void:
	var d: Doll = h.doll
	h.doll = null
	if d == null or d.who == null or not d.held.has(h.piece):
		return
	d.held.erase(h.piece)
	var v: Vector3 = h.world_vel.limit_length(12.0)
	if v.length() > 2.0 * Game.m:
		for b: RigidBody3D in d.parts:
			b.linear_velocity = b.linear_velocity.lerp(v * 1.05, 0.75)
		if v.length() > 4.0:
			Sfx.play("whoosh", h.pos, -2.0)
	d.since = minf(d.since, 0.6)
	d.calm = 0.0


# --- floppy bodies ----------------------------------------------------------------------------------

func borrow_doll(_p: Person) -> Doll:
	for d: Doll in dolls:
		if d.who == null:
			return d
	# all in use: take the one of whoever has been lying furthest away
	var old: Doll = null
	var far: float = -1.0
	for d: Doll in dolls:
		if d.held.is_empty() and d.since > 1.0:
			var s: float = d.middle().distance_to(eye) + d.since
			if s > far:
				far = s
				old = d
	if old == null:
		return null
	if old.who.state == Person.OUT:
		remove(old.who)
	else:
		old.who.rise()
	return old


func return_doll(d: Doll) -> void:
	for h: Hand in city.player.hands:
		if h.doll == d:
			h.doll = null
	d.rest()


func take_live() -> int:
	return _lives.pop_back() if not _lives.is_empty() else -1


func give_live(i: int) -> void:
	_lives.append(i)
