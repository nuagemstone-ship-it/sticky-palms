class_name Law
extends Node
## The police as a whole: who reported what, how badly they want you, what they know, where they look, and who they send.
## A crime only counts once somebody calls it in, an alarm goes off, a camera has you, or an officer sees it.
## They never just know where you are: "last" only changes when somebody really sees or hears you.

enum { CALM, REPORTED, SEEN, LOST, HOT }     ## hollow stars, white, flashing, red

## how bad things are. Every star needs a bit more than the last.
const BAD: Dictionary = {"shove": 0.35, "grab": 0.7, "hit": 0.8, "steal": 0.9, "break": 0.9, "escape": 1.2, "gun": 1.4, "robbery": 2.1, "cop": 2.4, "shot": 2.6, "cop_shot": 3.6}
const NEED: Array[float] = [0.0, 0.6, 2.0, 4.6, 8.5]
const MOST: int = 4                          ## stars in this version
const MANY: Array[int] = [0, 2, 3, 5, 6]     ## officers on their way at each number of stars

var city: City
var phase: int = CALM
var harm: float = 0.0                        ## everything known so far, added up
var last: Vector3 = Vector3.INF              ## where you were last seen or heard
var going: Vector3 = Vector3.ZERO            ## and which way you were moving
var clothes: int = -1                        ## what they think you wear. -1: nobody could tell
var unseen: float = 0.0
var hot_t: float = 0.0
var grip: float = 0.0                        ## how close they are to arresting you, 0 to 1
var cops: Array[Cop] = []
var on: bool = true
var _cases: Array[Dictionary] = []           # reported lately, so ten callers about one robbery count as one
var _now: float = 0.0
var _send_t: float = 0.0
var _spot_t: float = 0.0
var _turn: int = 0
var _siren: AudioStreamPlayer3D
var _siren_t: float = 0.0
var _begun: bool = false


func _ready() -> void:
	Game.law = self
	Game.phase = CALM
	city.crowd.reported.connect(_called)


func _exit_tree() -> void:
	if Game.law == self:
		Game.law = null


## What you wear right now.
static func hoodie() -> int:
	return int(Game.facts.get("hoodie", 0))


## You quit with stars: they are still after you, right where you stopped.
func _begin() -> void:
	_begun = true
	if Game.stars > 0:
		harm = maxf(harm, NEED[mini(Game.stars, MOST)])
		last = city.player.head_pos()
		clothes = hoodie()
		_phase(LOST)


func _phase(p: int) -> void:
	if phase == p and Game.phase == p:
		return
	phase = p
	Game.phase = p
	Game.changed.emit()


## Somebody finished their phone call.
func _called(p: Person) -> void:
	report(p.crime if p.crime != "" else "hit", p.danger if p.danger != Vector3.INF else p.pos, false)


## A crime the police now know about. seen: an officer is looking at you right now. described: they were told what you wear.
func report(what: String, at: Vector3, seen: bool, described: bool = true) -> void:
	if not on:
		return
	var weight: float = BAD.get(what, 0.8)
	var known: bool = false
	for c: Dictionary in _cases:
		if c["what"] == what and (c["at"] as Vector3).distance_to(at) < 22.0 and _now - float(c["t"]) < 30.0:
			known = true
			c["t"] = _now
	if known:
		weight *= 0.10
	else:
		_cases.append({"what": what, "at": at, "t": _now})
		if _cases.size() > 12:
			_cases.pop_front()
	var before: int = Game.stars
	harm += weight
	var s: int = before
	while s < MOST and harm >= NEED[s + 1]:
		s += 1
	if s == 0:
		return
	if described:
		clothes = hoodie()
	elif phase == CALM:
		clothes = -1
	if phase == CALM or phase == HOT:
		last = at
		unseen = 0.0
		_send_t = minf(_send_t, 1.2)
		_phase(REPORTED)
	elif phase != SEEN and not known:   # a fresh tip: they know where to look again
		last = at
		unseen = minf(unseen, 4.0)
	Game.stars = s
	if seen:
		see(at)
	if s > before:
		Sfx.play("star", city.player.head_pos() + Vector3.UP * 0.2, -4.0, 0.0)
	Game.changed.emit()


## An officer looks right at you and knows who you are.
func see(at: Vector3) -> void:
	last = at
	going = city.player.velocity
	clothes = hoodie()
	unseen = 0.0
	_phase(SEEN)


## A gunshot, breaking glass: officers who are close enough go and look.
func heard(at: Vector3, reach: float) -> void:
	if phase != REPORTED and phase != LOST:
		return
	for c: Cop in cops:
		if c.id >= 0 and c.pos.distance_to(at) < reach:
			last = at
			unseen = minf(unseen, 5.0)
			c.hurry_to(at)


## Do they recognise you? Not in other clothes, unless you stand right in front of them or have a weapon in your hand.
func knows_you(d: float, you: Vector3) -> bool:
	if phase == SEEN or d < 1.5 or (city.crowd.armed() and d < 14.0):
		return true
	if clothes < 0:   # nobody could tell what you look like: whoever is still at the scene is suspicious
		return Vector2(you.x - last.x, you.z - last.z).length() < 7.0
	return clothes == hoodie()


func _physics_process(dt: float) -> void:
	if city.player == null or not city.player.is_inside_tree():
		return
	if not _begun:
		_begin()
	_now += dt
	for c: Cop in cops.duplicate():
		if c.id < 0:
			cops.erase(c)
	if _siren != null and _siren.playing:
		_siren_t -= dt
		_siren.volume_db = -3.0 + minf(0.0, _siren_t * 14.0)
		if _siren_t < -2.4:
			_siren.stop()
	if Game.stars <= 0:
		if phase != CALM:
			_over()
		grip = 0.0
		return
	if phase == CALM:   # the stars came from somewhere else (a test, an old save)
		_begin()
	var you: Vector3 = city.player.head_pos()
	unseen += dt
	match phase:
		SEEN:
			if unseen > 2.2:
				_phase(LOST)
		REPORTED:
			if unseen > 32.0 + 8.0 * Game.stars:
				_got_away()
		LOST:
			if unseen > patience(you):
				_got_away()
		HOT:
			hot_t -= dt
			if hot_t <= 0.0:
				_over()
				return
	_send_t -= dt
	if _send_t <= 0.0:
		_send_t = 2.4
		_send()
	_grab_you(dt)
	_zones()


## How long they go on looking before they give up.
func patience(you: Vector3) -> float:
	var need: float = 13.0 + 7.0 * Game.stars
	if clothes != hoodie():   # you look different now
		need *= 0.5
	if Vector2(you.x - last.x, you.z - last.z).length() < search_radius():   # still inside the area they are combing
		need *= 1.7
	return need


func search_radius() -> float:
	return clampf(11.0 + unseen * 0.9, 11.0, 34.0)


func _got_away() -> void:
	hot_t = 24.0
	_phase(HOT)
	Sfx.play("star_gone", city.player.head_pos() + Vector3.UP * 0.2, -6.0, 0.0)


## All forgotten.
func _over() -> void:
	harm = 0.0
	unseen = 0.0
	last = Vector3.INF
	clothes = -1
	_cases.clear()
	Game.zones = [] as Array[Dictionary]
	Game.spotted = [] as Array[Vector3]
	for c: Cop in cops:
		if c.id >= 0:
			c.stand_down()
	Game.stars = 0
	_phase(CALM)


## Red areas and officers you have seen yourself, for the map on your wrist.
func _zones() -> void:
	_spot_t -= get_physics_process_delta_time()
	if _spot_t > 0.0:
		return
	_spot_t = 0.25
	var z: Array[Dictionary] = []
	if last != Vector3.INF and phase in [REPORTED, LOST, HOT]:
		z.append({"at": last, "r": search_radius() if phase != HOT else 22.0})
	Game.zones = z
	var s: Array[Vector3] = []
	var eye: Vector3 = city.player.head_pos()
	var ahead: Vector3 = -city.player.cam.global_basis.z
	for c: Cop in cops:
		if c.id < 0 or c.state == Person.OUT:
			continue
		if c.pos.distance_to(eye) < 40.0 and (c.eye() - eye).normalized().dot(ahead) > 0.4 and city.crowd.clear(eye, c.eye()):
			c.known_t = 3.0
		if c.known_t > 0.0:
			s.append(c.pos)
	Game.spotted = s


# --- officers ---------------------------------------------------------------------

## Sends whoever is missing. They come from out of sight, on foot, from different sides.
func _send() -> void:
	if phase == HOT or phase == CALM or not city.crowd.ways.ready_yet():
		return
	var n: int = 0
	for c: Cop in cops:
		if c.id >= 0 and c.state != Person.OUT and not c.leaving:
			n += 1
	if n >= MANY[clampi(Game.stars, 0, MOST)]:
		return
	var goal: Vector3 = last if last != Vector3.INF else city.player.head_pos()
	var you: Vector3 = city.player.head_pos()
	for i: int in 10:
		var at: Vector3 = city.crowd.ways.somewhere(goal, 24.0, 46.0, 0.3)
		if at == Vector3.INF or at.z > 53.0 or at.distance_to(you) < 18.0 or not city.crowd._unseen(at):
			continue
		var c: Cop = enlist(at)
		if c != null:
			c.hurry_to(goal)
			if n == 0:   # you hear them arrive a few streets away
				_wail(at)
		return


## One more officer.
func enlist(at: Vector3) -> Cop:
	var c: Cop = Cop.new(city.crowd, Looks.cop(), at, randf() * TAU)
	c.law = self
	if city.crowd.add(c) == null:
		return null
	c.turn = _turn
	_turn += 1
	c.arm(Game.stars)
	cops.append(c)
	return c


func _wail(at: Vector3) -> void:
	if _siren == null:
		_siren = Sfx.loop_on(self, "police_siren", -3.0)
		_siren.max_distance = 90.0
		_siren.unit_size = 9.0
	_siren.global_position = at + Vector3.UP * 1.5
	_siren_t = 5.0
	_siren.volume_db = -3.0
	_siren.play()


## How many officers can see you right now.
func watching() -> int:
	var n: int = 0
	for c: Cop in cops:
		if c.id >= 0 and c.sees_you:
			n += 1
	return n


## An officer found your bag. It goes to the station, and what was inside is gone.
func confiscate(g: Gear) -> void:
	g.empty()
	(city.rooms["police"] as Station).lock_up([g] as Array[Gear])
	Sfx.play("zip", g.global_position, 0.0)
	Game.done()


# --- being caught -----------------------------------------------------------------

## Officers right next to you while you are not getting away: the handcuffs click.
func _grab_you(dt: float) -> void:
	var near: int = 0
	var you: Vector3 = city.player.head_pos()
	for c: Cop in cops:
		if c.id >= 0 and c.holding(you):
			near += 1
	if near > 0 and phase == SEEN and city.player.velocity.length() < 1.9 * Game.m:
		var was: float = grip
		grip = minf(1.0, grip + dt * (0.42 + 0.22 * near))
		if int(grip * 6.0) != int(was * 6.0):
			for h: Hand in city.player.hands:
				h.buzz(0.5 + grip * 0.5, 0.06)
			Sfx.play("click", you, -6.0 + grip * 6.0)
		if grip >= 1.0:
			caught()
	else:
		grip = maxf(0.0, grip - dt * 1.4)


func caught() -> void:
	var st: Station = city.rooms["police"] as Station
	grip = 0.0
	Sfx.play("handcuffs", st.cell_at(), 2.0)
	var guns: Array[Gear] = []
	for n: Node in get_tree().get_nodes_in_group("gear"):
		var g: Gear = n
		if g.kind == "gun" and g.state != Gear.LOOSE:
			guns.append(g)
	st.lock_up(guns)
	Game.facts["fine"] = 60 + 70 * Game.stars
	Game.facts["jail"] = true
	_send_away()
	city.player.wake_up(st.cell_at(), Player.Why.CAUGHT)
	_over()
	Game.done()


## You died: whoever was after you goes home.
func forget() -> void:
	_send_away()
	_over()


func _send_away() -> void:
	city.crowd.forget()
	for c: Cop in cops.duplicate():
		if c.id >= 0:
			city.crowd.remove(c)
	cops.clear()
