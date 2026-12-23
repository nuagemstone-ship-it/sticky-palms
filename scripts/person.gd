class_name Person
extends RefCounted
## One person: what they are doing, how they feel, and what they do when something happens. crowd.gd looks after all of them.

enum { WALK, SPOT, FLEE, HANDS, COWER, FILM, CALL, FIGHT, ANGRY, DOWN, UP, STUMBLE, OUT }

## eyes open, brows up, brows angry (+) or sad (-), mouth wide, mouth open, smile (+) or frown (-)
const MOODS: Dictionary = {
	"fine": [1.0, 0.0, -0.05, 0.45, 0.0, 0.35], "happy": [1.0, 0.45, -0.15, 0.95, 0.35, 1.0], "laugh": [0.05, 0.9, -0.2, 1.0, 1.0, 1.0], "talk": [1.0, 0.25, 0.0, 0.45, 0.35, 0.3], "bored": [0.62, -0.1, -0.1, 0.35, 0.0, -0.1],
	"wow": [1.25, 1.1, -0.1, 0.25, 0.9, 0.0], "scared": [1.32, 1.0, -1.0, 0.75, 0.95, -0.6], "worry": [1.15, 0.7, -0.9, 0.55, 0.12, -0.8], "angry": [0.85, -0.35, 1.0, 0.8, 0.45, -0.9], "mean": [0.75, -0.4, 0.9, 0.6, 0.0, -0.6], "out": [0.0, 0.2, -0.4, 0.3, 0.25, -0.3], "ouch": [0.05, 0.3, -0.9, 0.9, 0.7, -0.7],
}
const PHONES: Array[String] = ["phone", "call", "film", "walkphone", "walkcall", "sitphone"]

var crowd: Crowd
var id: int = -1                      ## place in Folk
var look: Dictionary
var tall: float = 1.0
var wide: float = 1.0
var pos: Vector3
var yaw: float = 0.0
var speed: float = 0.0
var want_speed: float = 0.0
var state: int = SPOT
var act: String = "idle"
var t: float = 0.0                    ## how far into the movement
var rate: float = 1.0
var fade: float = 0.0                 ## the old movement still shines through this much
var old_row: float = 0.0
var mood: String = "fine"
var face: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.45, 0.0, 0.3]
var health: float = 100.0
var brave: float = 0.5
var gait: String = "walk"
var way: PackedVector3Array = PackedVector3Array()
var step: int = 0
var asked: bool = false               ## waiting for a way
var stay: float = 0.0                 ## how long to go on with this
var seat: int = -1                    ## which bench or lounger is taken
var friend: Person = null
var talking: bool = false
var eyes_on: Vector3 = Vector3.INF    ## what they look at
var head: Vector2 = Vector2.ZERO
var fear: float = 0.0
var danger: Vector3 = Vector3.INF     ## where the trouble was
var saw: bool = false                 ## saw you do it
var crime: String = ""                ## what they saw
var told: bool = false                ## already called the police about it
var fixed: bool = false               ## never leaves (a clerk)
var home: Vector3 = Vector3.INF
var home_yaw: float = 0.0
var doll: Doll = null
var live: int = -1                    ## keeps the last pose of a fall while getting up
var hull: AnimatableBody3D = null      ## what thrown things and bullets hit
var gone_t: float = 0.0
var blow_t: float = 0.0               ## until the next punch
var flash: float = 0.0
var _blink: float = 2.0
var _floor: float = 0.0
var _think: float = 0.0
var _talk_t: float = 0.0


func _init(c: Crowd, l: Dictionary, at: Vector3, facing: float) -> void:
	crowd = c
	look = l
	tall = float(l["tall"])
	wide = float(l["wide"])
	pos = at
	yaw = facing
	_floor = at.y
	brave = randf()
	gait = ["walk", "walk", "stroll", "strut"][randi() % 4]
	_think = randf() * 0.15
	_blink = randf() * 4.0
	id = crowd.folk.add(l)


func is_cop() -> bool:
	return false


# --- movements -----------------------------------------------------------------

## Changes smoothly into another movement.
func play(a: String, over: float = 0.22, from: float = 0.0) -> void:
	if a == act and fade <= 0.0 and from == 0.0:
		return
	var phone: bool = a in PHONES
	if phone != (act in PHONES):
		crowd.folk.dress(id, look, "phone" if phone else "")
	old_row = _row() if live < 0 else -float(live) - 1.0
	fade = 1.0 if over > 0.0 else 0.0
	_over = maxf(over, 0.001)
	act = a
	t = from
	rate = 1.0


var _over: float = 0.2


func _row() -> float:
	return crowd.folk.frame(act, t)


func length() -> float:
	return float(crowd.folk.acts[act]["secs"])


func done() -> bool:
	return not bool(crowd.folk.acts[act]["loop"]) and t >= 1.0


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func eye() -> Vector3:
	if doll != null:
		return doll.parts[2].global_position
	var h: float = 0.96
	if act in ["sit", "sitphone", "sittalk", "cower"]:
		h = 0.72
	elif act in ["lie", "lounge"]:
		h = 0.4
	return pos + Vector3.UP * h * tall


## Middle of the chest, for aiming and shoving.
func chest() -> Vector3:
	if doll != null:
		return doll.parts[1].global_position
	return pos + Vector3.UP * (0.70 if not act in ["sit", "sitphone", "sittalk", "cower"] else 0.48) * tall


func up_and_about() -> bool:
	return not state in [DOWN, UP, OUT]


# --- every frame -----------------------------------------------------------------

func update(dt: float, far: float) -> void:
	flash = maxf(0.0, flash - dt * 5.0)
	if doll != null:
		doll.draw()
		_face(dt, far)
		return
	_think -= dt
	if _think <= 0.0:
		var gap: float = 0.13 if far < 25.0 else 0.3
		_think += gap
		think(gap)
		if doll != null or id < 0:
			return
		_find_floor()
	_move(dt)
	t += dt * rate / length() if speed < 0.02 or float(crowd.folk.acts[act]["speed"]) <= 0.0 else dt * speed / (float(crowd.folk.acts[act]["speed"]) * length() * tall)
	if fade > 0.0:
		fade = maxf(0.0, fade - dt / _over)
		if fade <= 0.0 and live >= 0:
			crowd.give_live(live)
			live = -1
	crowd.folk.pose(id, _row(), old_row, fade * fade * (3.0 - 2.0 * fade))
	crowd.folk.at[id] = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(wide, tall, wide)), pos)
	_face(dt, far)


func _find_floor() -> void:
	if speed < 0.02 and absf(_floor - pos.y) < 0.003:
		return
	var y: float = crowd.floor_at(pos)
	if y > -90.0:
		_floor = y


func _move(dt: float) -> void:
	pos.y = lerpf(pos.y, _floor, 1.0 - exp(-14.0 * dt))
	if step >= way.size():
		speed = move_toward(speed, 0.0, dt * 6.0)
		if speed < 0.02:
			return
		pos += forward() * speed * dt
		return
	var to: Vector3 = way[step] - pos
	to.y = 0.0
	var d: float = to.length()
	if d < 0.12 + speed * 0.04:
		step += 1
		if step >= way.size():
			arrived()
		return
	var goal: float = atan2(-to.x, -to.z)
	var off: float = absf(angle_difference(yaw, goal))
	yaw = rotate_toward(yaw, goal, dt * (6.0 if want_speed < 1.5 else 10.0) * clampf(off * 1.6, 0.25, 1.0))
	speed = move_toward(speed, want_speed * clampf(1.35 - off * 0.8, 0.15, 1.0), dt * (2.2 if want_speed < 1.5 else 6.0))
	var v: Vector3 = to / d * speed
	var aside: Vector3 = crowd.room_for(self)   # steps aside for others, but not into a wall
	if aside.length_squared() > 0.0025:
		var a: Vector3 = pos + Vector3.UP * 0.6
		var h: Dictionary = crowd.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + aside.normalized() * 0.30, 1))
		if not h.is_empty():
			var n: Vector3 = ((h["normal"] as Vector3) * Vector3(1, 0, 1)).normalized()
			aside -= n * minf(0.0, aside.dot(n))
		v += aside
	pos += v * dt


func arrived() -> void:
	if state == WALK:
		crowd.what_now(self)
	elif state == FLEE:
		_after_fleeing()


## Eyes, brows and mouth glide to the mood; blinking, talking and looking at things on top.
func _face(dt: float, far: float) -> void:
	var f: Folk = crowd.folk
	if far > 26.0:
		return
	var m: Array = MOODS[mood]
	var k: float = 1.0 - exp(-10.0 * dt)
	var open: float = m[4]
	if talking:
		_talk_t += dt
		open = 0.12 + 0.55 * absf(sin(_talk_t * 9.0) * sin(_talk_t * 5.3 + 1.0))
	face[0] = lerpf(face[0], m[0], k)
	face[1] = lerpf(face[1], m[1], k)
	face[2] = lerpf(face[2], m[2], k)
	face[5] = lerpf(face[5], m[3], k)
	face[6] = lerpf(face[6], open, 1.0 - exp(-22.0 * dt))
	face[7] = lerpf(face[7], m[5], k)
	_blink -= dt
	if _blink < -0.11:
		_blink = randf_range(1.2, 5.0)
	var want: Vector2 = Vector2.ZERO
	if eyes_on != Vector3.INF and doll == null:
		var l: Vector3 = Basis(Vector3.UP, -yaw) * (eyes_on - eye())
		want = Vector2(clampf(atan2(-l.x, -l.z), -1.25, 1.25), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.6, 0.6))
		if l.z > 0.6 and absf(want.x) > 1.2:   # behind them
			want = Vector2.ZERO
	var before: Vector2 = head
	head = head.lerp(want, 1.0 - exp(-7.0 * dt))
	face[3] = clampf((want.x - before.x) * -1.6, -0.9, 0.9)
	face[4] = clampf((want.y - before.y) * 1.4, -0.7, 0.7)
	f.look_to(id, head.x, head.y)
	f.mood(id, 0.0 if _blink < 0.0 and m[0] > 0.2 else face[0], face[1], face[2], face[3], face[4], face[5], face[6], face[7])
	f.blink_white(id, flash)


# --- thinking, a few times a second --------------------------------------------------

func think(dt: float) -> void:
	stay -= dt
	fear = maxf(0.0, fear - dt * 0.03)
	var you: Vector3 = crowd.eye
	var d: float = pos.distance_to(you)
	match state:
		WALK:
			if d < 2.6 and eyes_on == Vector3.INF and randf() < dt * 1.2:
				eyes_on = you
			elif d > 3.4:
				eyes_on = Vector3.INF
			elif eyes_on != Vector3.INF:
				eyes_on = you
			if stay < -40.0:
				crowd.what_now(self)
		SPOT:
			_at_ease(d, you)
		FLEE:
			if step >= way.size() and not asked:
				_after_fleeing()
			elif stay < 0.0 and pos.distance_to(danger) > 14.0:
				_after_fleeing()
		HANDS:
			eyes_on = you
			if d > 7.0 or (stay < 0.0 and not crowd.aimed_at(self)):
				run_away(danger)
			elif crowd.aimed_at(self):
				stay = maxf(stay, 2.0)
		COWER:
			if stay < 0.0:
				if fixed and d < 9.0 and fear > 0.1:
					stay = 1.5
				elif fear > 0.35 and d < 9.0:
					run_away(danger)
				else:
					_calm_down()
		FILM:
			eyes_on = you
			_turn_to(you, dt)
			if d < 3.2:
				run_away(you)
			elif stay < 0.0:
				_calm_down()
		CALL:
			if d < 3.0 and stay > 0.4:
				run_away(you)
			elif stay < 0.0:
				told = true
				crowd.reported.emit(self)
				_calm_down()
		ANGRY:
			eyes_on = you
			_turn_to(you, dt)
			if stay < 0.0:
				_calm_down()
		FIGHT:
			_fight(dt, d, you)
		STUMBLE:
			if done():
				after_blow()
		UP:
			if done():
				after_blow()


func _turn_to(p: Vector3, dt: float) -> void:
	yaw = rotate_toward(yaw, atan2(pos.x - p.x, pos.z - p.z), dt * 5.0)


## Standing, sitting, chatting: small changes so nobody looks frozen.
func _at_ease(d: float, you: Vector3) -> void:
	if friend != null:
		if friend.id < 0 or friend.friend != self or not friend.up_and_about() or friend.state != SPOT:
			friend = null
			talking = false
			stay = minf(stay, 1.0)
		else:
			eyes_on = friend.eye()
			if randf() < 0.05 and not friend.talking:
				talking = not talking
				play("talk" if talking else ["idle", "idle", "laugh", "cross"][randi() % 4], 0.35)
				mood = "talk" if talking else ("laugh" if act == "laugh" else "happy")
	elif d < 2.8 and not act in ["phone", "sitphone", "lie"]:
		eyes_on = you
	elif d > 3.4:
		eyes_on = Vector3.INF
	if fixed:
		if home != Vector3.INF and pos.distance_to(home) > 0.3 and step >= way.size() and not asked:
			go(home, 0.8)
		elif pos.distance_to(home) <= 0.3 and speed < 0.02:
			yaw = lerp_angle(yaw, home_yaw, 0.3)
		return
	if stay < 0.0:
		crowd.what_now(self)


# --- going somewhere --------------------------------------------------------------

func go(to: Vector3, v: float, hurry: bool = false) -> void:
	want_speed = v
	asked = true
	crowd.ways.ask(pos, to, hurry, _got_way)


func _got_way(p: PackedVector3Array) -> void:
	asked = false
	if id < 0 or doll != null:
		return
	way = p
	step = 1 if p.size() > 1 else p.size()
	if p.size() < 2 and state == WALK:
		stay = -50.0


func halt() -> void:
	way = PackedVector3Array()
	step = 0


func leave_seat() -> void:
	if seat >= 0:
		crowd.seats_taken.erase(seat)
		seat = -1


func stroll(to: Vector3) -> void:
	leave_seat()
	friend = null
	talking = false
	state = WALK
	stay = 0.0
	mood = ["fine", "fine", "happy", "bored"][randi() % 4]
	var a: String = gait
	if randf() < 0.18:
		a = ["walkphone", "walkcall"][randi() % 2]
		talking = a == "walkcall"
	play(a, 0.3)
	go(to, float(crowd.folk.acts[a]["speed"]) * randf_range(0.9, 1.12) * tall)


# --- trouble ---------------------------------------------------------------------

## Something bad happens. level: 0 odd, 1 terrifying. at: where. seen: they saw that it was you.
func scare(level: float, at: Vector3, why: String, seen: bool) -> void:
	if not up_and_about():
		fear = maxf(fear, level)
		return
	danger = at
	saw = saw or seen
	if why in ["shove", "hit", "shot", "gun", "robbery", "blast", "grab"] and seen:
		crime = why
		told = false
	var again: bool = fear > level + 0.05 and state in [FLEE, HANDS, COWER]
	fear = maxf(fear, level)
	if again:
		return
	eyes_on = at + Vector3.UP * 0.5
	if fixed and why != "gun" and level < 0.8:
		mood = "worry"
		return
	if why == "gun":
		if randf() < 0.86 or fixed:
			hands_up()
		else:
			run_away(at)
		return
	var d: float = pos.distance_to(at)
	var r: float = randf()
	if level < 0.45:
		if r < 0.30:
			be_angry()
		elif r < 0.45 and d > 3.5:
			film()
		else:
			mood = "wow" if r < 0.7 else "worry"
			stay = maxf(stay, 1.5)
	elif r < 0.10 and d > 5.0:
		film()
	elif r < 0.24:
		cower()
	else:
		run_away(at)


func _stop_what() -> void:
	leave_seat()
	friend = null
	talking = false
	halt()


func run_away(from: Vector3) -> void:
	if fixed:   # behind a counter there is nowhere to run
		cower()
		return
	_stop_what()
	state = FLEE
	danger = from
	stay = randf_range(4.0, 8.0)
	mood = "scared"
	var a: String = ["run", "panic", "panic2"][randi() % 3] if fear > 0.5 else "run"
	play(a, 0.16, randf())
	eyes_on = Vector3.INF
	go(crowd.away_from(pos, from), float(crowd.folk.acts[a]["speed"]) * randf_range(0.9, 1.15), true)


func _after_fleeing() -> void:
	halt()
	if saw and not told and crime != "" and randf() < 0.62:
		call_cops()
	elif pos.distance_to(danger) < 11.0:
		run_away(danger)
	elif randf() < 0.4:
		cower()
	else:
		_calm_down()


func call_cops() -> void:
	_stop_what()
	state = CALL
	stay = randf_range(3.6, 6.0)
	mood = "worry"
	talking = true
	eyes_on = danger
	play("call", 0.25)


func hands_up() -> void:
	_stop_what()
	state = HANDS
	stay = randf_range(3.0, 5.0)
	mood = "scared"
	yaw = atan2(pos.x - crowd.eye.x, pos.z - crowd.eye.z)
	play("handsup", 0.14)


func cower() -> void:
	_stop_what()
	state = COWER
	stay = randf_range(4.0, 9.0)
	mood = "scared"
	play("cower", 0.2)


func film() -> void:
	_stop_what()
	state = FILM
	stay = randf_range(6.0, 13.0)
	mood = "wow"
	play("film", 0.3)


func be_angry() -> void:
	_stop_what()
	state = ANGRY
	stay = randf_range(2.0, 4.0)
	mood = "angry"
	talking = true
	play("angry", 0.2)


func fight() -> void:
	_stop_what()
	state = FIGHT
	stay = randf_range(9.0, 16.0)
	mood = "mean"
	blow_t = 0.8
	play("guard", 0.2)


func _calm_down() -> void:
	talking = false
	fear = 0.0
	mood = "worry" if saw else "fine"
	eyes_on = Vector3.INF
	if fixed:
		state = SPOT
		play("behind", 0.4)
		return
	crowd.what_now(self)


## Swings at you when close enough.
func _fight(dt: float, d: float, you: Vector3) -> void:
	eyes_on = you
	var flat: float = Vector2(pos.x - you.x, pos.z - you.z).length()
	blow_t -= dt
	if stay < 0.0 or crowd.armed():
		if crowd.armed():
			fear = 0.7
			run_away(you)
		else:
			_calm_down()
		return
	if act == "punch":
		_turn_to(you, dt)
		if t > 0.38 and blow_t < 1.0 and not told:
			told = true
			if flat < 0.75 and absf(you.y - pos.y - 0.6) < 0.7:
				crowd.hurt_player(7.0, eye(), "fist")
		if done():
			told = false
			play("guard", 0.15)
		return
	if flat > 0.62:
		if not asked and (step >= way.size() or way[-1].distance_to(you) > 0.7):
			go(Vector3(you.x, pos.y, you.z), 2.4, true)
		if act != "run" and flat > 1.0:
			play("run", 0.15)
	else:
		halt()
		_turn_to(you, dt)
		if act != "guard":
			play("guard", 0.12)
		if blow_t <= 0.0:
			blow_t = randf_range(1.1, 1.7)
			told = false
			play("punch", 0.08)


# --- falling over ------------------------------------------------------------------

## Pushed, but still standing.
func stumble(v: Vector3) -> void:
	_stop_what()
	state = STUMBLE
	mood = "ouch" if randf() < 0.4 else "wow"
	yaw = atan2(v.x, v.z)   # faces whoever pushed
	play("stumble", 0.06)
	pos += Vector3(v.x, 0, v.z).limit_length(0.12)
	speed = 0.0


## Off their feet. v: how fast they fly.
func fall(v: Vector3, spin: Vector3 = Vector3.ZERO) -> bool:
	if doll != null:
		for i: int in 3:
			doll.parts[i].linear_velocity += v * 0.7
		doll.calm = 0.0
		return true
	var d: Doll = crowd.borrow_doll(self)
	if d == null:
		return false
	_stop_what()
	if live >= 0:
		crowd.give_live(live)
		live = -1
	fade = 0.0
	if act in PHONES:
		crowd.folk.dress(id, look, "")
		act = "idle"
	doll = d
	state = DOWN if health > 0.0 else OUT
	mood = "scared" if health > 0.0 else "out"
	eyes_on = Vector3.INF
	head = Vector2.ZERO
	crowd.folk.look_to(id, 0.0, 0.0)
	crowd.folk.low[id] = 1
	d.start(self, v, spin)
	crowd.solid(self, false)
	return true


## Loses health. Whoever has none left stays down.
func hurt(amount: float) -> void:
	health -= amount
	flash = 0.7
	if health <= 0.0 and state != OUT:
		if doll != null:
			state = OUT
		mood = "out"


## The body lies still: get up from the way it fell.
func rise() -> void:
	var f: Folk = crowd.folk
	var hips: Transform3D = doll.parts[0].global_transform
	var chest_: Transform3D = doll.parts[1].global_transform
	var on_back: bool = chest_.basis.z.y < 0.0   # they look along -Z: up means lying on the back
	var along: Vector3 = doll.parts[2].global_position - hips.origin
	along.y = 0.0
	if along.length() < 0.05:
		along = Vector3.FORWARD
	var ahead: Vector3 = -along if on_back else along
	yaw = atan2(-ahead.x, -ahead.z)
	pos = hips.origin
	var y: float = crowd.floor_at(pos + Vector3.UP * 0.3)
	_floor = y if y > -90.0 else pos.y - 0.1
	pos.y = _floor
	live = crowd.take_live()
	var root: Transform3D = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(wide, tall, wide)), pos)
	if live >= 0:
		var inv: Transform3D = root.affine_inverse() * f.at[id]
		for b: int in Folk.BONES:
			f.set_live(live, b, inv * f._bone(-float(doll.slot) - 1.0, b))
	crowd.return_doll(doll)
	doll = null
	f.low[id] = 0
	crowd.solid(self, true)
	state = UP
	mood = "ouch"
	speed = 0.0
	act = "upback" if on_back else "upfront"
	t = 0.0
	rate = randf_range(0.9, 1.2)
	old_row = -float(live) - 1.0
	fade = 1.0 if live >= 0 else 0.0
	_over = 0.45


## Back on their feet: scared or angry, depending on who they are.
func after_blow() -> void:
	if fear > 0.75 or crowd.armed() or brave < 0.45:
		fear = maxf(fear, 0.6)
		run_away(danger if danger != Vector3.INF else crowd.eye)
	elif brave > 0.80 and saw:
		fight()
	else:
		be_angry()
