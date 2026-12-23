class_name Gun
extends Gear
## Weapons with real moving parts. Your other hand does the work: it steadies the gun, pulls the slide or the pump, and brings a fresh magazine
## from the pouch on your belt. Trigger shoots, B or Y drops the magazine (or lets the open slide go).

## dmg: harm of one bullet. gap: seconds between shots. up / back: how far it kicks (degrees, metres) with one hand; holding it with two hands halves that.
## heavy: how slowly it follows your hand, which is what makes it feel heavy.
const KINDS: Dictionary = {
	"pistol": {"holds": 12, "auto": false, "gap": 0.13, "dmg": 38.0, "pellets": 1, "spread": 0.5, "up": 15.0, "side": 3.0, "back": 0.034, "heavy": 0.014, "push": 3.4, "reach": 70.0, "case": "casing", "flash": 0.9, "sight": 0.0955, "buzz": 0.9},
	"smg": {"holds": 28, "auto": true, "gap": 0.075, "dmg": 21.0, "pellets": 1, "spread": 1.3, "up": 5.0, "side": 2.6, "back": 0.016, "heavy": 0.020, "push": 2.2, "reach": 60.0, "case": "casing", "flash": 0.8, "sight": 0.1155, "buzz": 0.7},
	"shotgun": {"holds": 6, "auto": false, "gap": 0.22, "dmg": 13.0, "pellets": 9, "spread": 3.6, "up": 30.0, "side": 5.0, "back": 0.085, "heavy": 0.040, "push": 6.5, "reach": 34.0, "case": "casing_shell", "flash": 1.7, "sight": 0.091, "buzz": 1.0},
	"rifle": {"holds": 24, "auto": true, "gap": 0.105, "dmg": 34.0, "pellets": 1, "spread": 0.6, "up": 8.0, "side": 2.4, "back": 0.028, "heavy": 0.034, "push": 4.0, "reach": 110.0, "case": "casing", "flash": 1.2, "sight": 0.126, "buzz": 0.9},
	"taser": {"holds": 1, "auto": false, "gap": 2.6, "dmg": 0.0, "pellets": 1, "spread": 0.3, "up": 3.0, "side": 1.0, "back": 0.010, "heavy": 0.012, "push": 0.8, "reach": 6.0, "case": "", "flash": 0.0, "sight": 0.097, "buzz": 0.5},
	"bat": {"holds": 0, "auto": false, "gap": 0.3, "dmg": 34.0, "pellets": 0, "spread": 0.0, "up": 0.0, "side": 0.0, "back": 0.0, "heavy": 0.022, "push": 1.0, "reach": 0.0, "case": "", "flash": 0.0, "sight": 0.0, "buzz": 0.6},
}
const AIM: float = -1.17          ## the barrel points where your finger would point (without a headset; with one the controller itself tells, see tilt)
const POUCH: Vector3 = Vector3(0.0, -0.44, -0.13)   ## on your belt, in front

var what: Dictionary
var parts: Dictionary             ## where things are on this gun, from tools/blender/guns.py
var rounds: int = 0               ## in the magazine
var has_mag: bool = true
var loaded: bool = false          ## one in the barrel
var open: bool = false            ## slide stuck at the back: empty
var back: float = 0.0             ## how far the slide is back, 0 to 1
var fore: Hand = null             ## the hand that steadies it (and works the pump)
var rack: Hand = null             ## the hand that pulls the slide
var fired: int = 0                ## shots so far, for the tests
var _slide: MeshInstance3D
var _trig: MeshInstance3D
var _mag: MeshInstance3D
var _pouch: MeshInstance3D
var _gap: float = 0.0
var _pull: bool = false           # trigger held
var _from: float = 0.0            # where the other hand took hold, along the barrel
var _full_back: bool = false
var _up: Vector2 = Vector2.ZERO   # kick: angle and speed of it, upwards
var _side: Vector2 = Vector2.ZERO
var _in: Vector2 = Vector2.ZERO   # kick: backwards
var _turn: Quaternion = Quaternion.IDENTITY
var _snap: float = 0.0            # the slide is flying forward
var _tip: Vector3 = Vector3.INF
var _swing: float = 0.0
var _hit_t: float = 0.0
var _look_t: float = 0.0
static var _where: Dictionary = {}


func _build() -> void:
	what = KINDS[id]
	if _where.is_empty():
		_where = Models.json("guns")
	parts = _where[id]
	info = info.duplicate()
	if id != "bat":
		info["trigger"] = true
	mass = 1.2
	var s: Vector3 = v3(parts["size"])
	_size = s * K
	_add("gun_" + id)
	if parts["slide"] != 0:
		_slide = _add("gun_%s_slide" % id)
	if id != "bat":
		_trig = _add("gun_%s_trigger" % id)
	if id in ["pistol", "smg", "rifle"]:
		_mag = _add("loot_mag_" + id)
		_mag.position = v3(parts["mag"])
		_mag.rotation.x = 0.0
	var mid: Vector3 = Vector3(0, 0.03, -0.05)
	if id in ["shotgun", "rifle"]:
		mid = Vector3(0, 0.03, -0.12)
	elif id == "bat":
		mid = Vector3(0, 0, -0.22)
	_solid(_size.max(Vector3.ONE * 0.035), mid * K)
	rounds = int(what["holds"])
	loaded = id in ["pistol", "smg", "rifle", "shotgun", "taser"]
	_pouch = MeshInstance3D.new()
	_pouch.mesh = Models.get_mesh("pouch")
	_pouch.top_level = true
	_pouch.visible = false
	add_child(_pouch)


static func v3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array else Vector3.INF


func _add(n: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh(n)
	mi.visibility_range_end = 40.0
	_vis.add_child(mi)
	return mi


## A place on the gun, in the world. p in the gun's own life-size metres.
func spot(p: Vector3) -> Vector3:
	return global_transform * (p * K)


## How far the barrel is tilted in your fist, so that it points exactly where the controller points. Every kind of controller is a bit different.
static func tilt(left: bool) -> float:
	var t: XRPositionalTracker = XRServer.get_tracker(&"left_hand" if left else &"right_hand") as XRPositionalTracker
	if t == null:
		return AIM
	var a: XRPose = t.get_pose(&"aim")
	var g: XRPose = t.get_pose(&"grip")
	if a == null or g == null or not a.has_tracking_data or not g.has_tracking_data:
		return AIM
	var d: Vector3 = g.transform.basis.orthonormalized().inverse() * (a.transform.basis.orthonormalized() * Vector3.FORWARD)
	var k: float = atan2(d.y, -d.z)
	return k if k > -1.75 and k < -0.35 else AIM


func shoots() -> bool:
	return id != "bat"


# --- in your hand --------------------------------------------------------------------

## A gun always sits right in your hand, however you grab it.
func hold(p: Hand, drawn: bool) -> void:
	var was: Transform3D = global_transform.orthonormalized()
	leave()
	hand = p
	p.gear = self
	player = p.player
	state = HAND
	locked = drawn
	_clinks = 0
	_goal = Transform3D(Basis(Vector3.RIGHT, tilt(p.left)), Vector3(0.028 if p.left else -0.028, -0.034, -0.008) * Game.m)
	_in_hand = p.hand_xf().affine_inverse() * was
	if state == HAND and drawn:
		_in_hand = _goal
	_turn = (p.hand_xf() * _goal).basis.get_rotation_quaternion()
	_tip = Vector3.INF
	_pull = p.trigger
	_apply()
	Sfx.play("tool_out" if drawn else "tool_grab", p.pos, -3.0)
	p.buzz(0.5, 0.05)
	Game.dirty()


func leave() -> void:
	for h: Hand in [fore, rack]:
		if h != null and h.aid == self:
			h.aid = null
	fore = null
	rack = null
	if _pouch != null:
		_pouch.visible = false
	super.leave()


func follow(dt: float) -> void:
	if state != HAND or hand == null:
		super.follow(dt)
		_pose(dt)
		return
	var m: float = Game.m
	_in_hand = _in_hand.interpolate_with(_goal, 1.0 - exp(-30.0 * dt))
	var t: Transform3D = hand.hand_xf() * _in_hand
	var two: bool = false
	if fore != null:
		if not fore.grip or fore.palm().distance_to(t * (v3(parts["fore"]) * K if parts["fore"] != null else Vector3.ZERO)) > 0.42 * m:
			_let_go_fore()
		else:
			two = true
			if parts["fore"] != null:   # points along the line between your hands
				var f: Vector3 = v3(parts["fore"]) * K
				f.z += back * float(parts["slide"]) * K if id == "shotgun" else 0.0
				var d0: Vector3 = (t.basis * f).normalized()
				var d1: Vector3 = (_fist(fore) - t.origin).normalized()
				var ax: Vector3 = d0.cross(d1)
				if ax.length() > 0.0001:
					t.basis = Basis(ax.normalized(), minf(d0.angle_to(d1), 1.1)) * t.basis
	# heavy things lag a little behind your hand
	var want: Quaternion = t.basis.orthonormalized().get_rotation_quaternion()
	_turn = _turn.slerp(want, 1.0 - exp(-dt / (float(what["heavy"]) * (0.55 if two else 1.0))))
	if _turn.angle_to(want) > 0.5:
		_turn = want.slerp(_turn, 0.5 / _turn.angle_to(want))
	_kick(dt)
	var b: Basis = Basis(_turn) * Basis(Vector3.UP, _side.x) * Basis(Vector3.RIGHT, _up.x)
	global_transform = Transform3D(b, t.origin + b.z * _in.x)
	_held(dt)
	_pose(dt)


## The middle of a closed hand.
func _fist(h: Hand) -> Vector3:
	return h.hand_xf() * (Vector3(0.028 if h.left else -0.028, -0.034, -0.008) * Game.m)


## Springs back after every shot.
func _kick(dt: float) -> void:
	var w: float = 21.0 if fore == null else 27.0
	var n: int = 2
	for k: int in n:
		var h: float = dt / n
		_up.y += (-w * w * _up.x - 2.0 * w * _up.y) * h
		_up.x += _up.y * h
		_side.y += (-w * w * _side.x - 2.0 * w * _side.y) * h
		_side.x += _side.y * h
		_in.y += (-w * w * _in.x - 2.0 * w * _in.y) * h
		_in.x += _in.y * h


func _held(dt: float) -> void:
	_gap = maxf(0.0, _gap - dt)
	if id == "bat":
		_bat(dt)
		return
	if id == "taser":
		if _gap <= 0.0 and not loaded:
			loaded = true
			Sfx.play("click", global_position, -8.0)
	_work_slide(dt)
	_fresh_mag()
	_pouch.visible = id != "taser"
	_pouch.global_transform = Transform3D(Basis(Vector3.UP, player.yaw).scaled(Vector3.ONE * Game.m), pouch_at())
	if _pull and bool(what["auto"]) and _gap <= 0.0 and loaded:
		_shoot()
	_look_t -= dt
	if _look_t <= 0.0 and Game.crowd != null:   # who are you pointing it at?
		_look_t = 0.08
		var a: Vector3 = spot(v3(parts["muzzle"]))
		var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + aim() * 9.0, 1 | 8))
		if not h.is_empty() and (h["collider"] as Node).has_meta("person"):
			Game.crowd.aim_at((h["collider"] as Node).get_meta("person"))


func pouch_at() -> Vector3:
	return player.head_pos() + Basis(Vector3.UP, player.yaw) * (POUCH * Game.m)


## Moves the visible pieces.
func _pose(dt: float) -> void:
	if _slide != null:
		if _snap > 0.0 and rack == null and (id != "shotgun" or fore == null):
			back = maxf(0.0, back - dt * 16.0)
			if back <= 0.0:
				_snap = 0.0
		_slide.position.z = float(parts["slide"]) * back
	if _trig != null:
		var k: float = hand.squeeze("trigger") if state == HAND and hand != null else 0.0
		_trig.position.z = 0.007 * k
	if _mag != null:
		_mag.visible = has_mag


# --- shooting ---------------------------------------------------------------------------

func use_start() -> void:
	if not shoots() or _pull:
		return
	_pull = true
	if _gap > 0.0:
		return
	if loaded and back < 0.15:
		_shoot()
	else:
		Sfx.play("dry", global_position, -4.0)
		hand.buzz(0.25, 0.02)


func use_end() -> void:
	_pull = false


## Where the bullet goes: exactly where the sights point, 16 metres ahead.
func aim() -> Vector3:
	var m: Vector3 = spot(v3(parts["muzzle"]))
	var eye: Vector3 = spot(Vector3(0, float(what["sight"]), 0))
	return (eye - global_basis.z.normalized() * 16.0 - m).normalized()


func _shoot() -> void:
	_gap = float(what["gap"])
	fired += 1
	var a: Vector3 = spot(v3(parts["muzzle"]))
	var dir: Vector3 = aim()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var mine: Array[RID] = []
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).state != LOOSE:
			mine.append((n as Gear).get_rid())
	var wall: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(hand.pos, a, 1))
	var spread: float = deg_to_rad(float(what["spread"])) * (0.6 if fore != null else 1.0)
	if id == "taser":
		loaded = false
		Sfx.play("shot_taser", a, -2.0)
	else:
		Fx.flash(Transform3D(global_basis, a), float(what["flash"]))
		Sfx.play("shot_" + id, a, 6.0, 0.03)
	var hits: Dictionary = {}
	for k: int in int(what["pellets"]):
		var d: Vector3 = (dir + global_basis.x.normalized() * randfn(0.0, spread * 0.5) + global_basis.y.normalized() * randfn(0.0, spread * 0.5)).normalized()
		var h: Dictionary = wall
		if h.is_empty():
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, a + d * float(what["reach"]), 1 | 2 | 8)
			q.exclude = mine
			h = space.intersect_ray(q)
		var end: Vector3 = h["position"] if not h.is_empty() else a + d * float(what["reach"])
		if id == "taser":
			Fx.wires(a, end)
		elif k < 4:
			Fx.trail(a, end)
		if not h.is_empty():
			_impact(h, d, hits)
	if Game.crowd != null:
		for p: Person in hits.keys():
			Game.crowd.shot(p, hits[p], dir, float(what["push"]), id == "taser")
		if id != "taser":
			Game.crowd.witness(a, 46.0, 1.0, "shot", null, true)
	# the kick, the empty case and the next round
	var w: float = 21.0 if fore == null else 27.0
	var steady: float = 1.0 if fore == null else 0.45
	_up.y += deg_to_rad(float(what["up"])) * steady * w * 2.718 * randf_range(0.9, 1.1)
	_side.y += deg_to_rad(float(what["side"])) * steady * w * 2.718 * randf_range(-1.0, 1.0)
	_in.y += float(what["back"]) * steady * w * 2.718
	hand.buzz(float(what["buzz"]), 0.09 if id == "shotgun" else 0.05)
	if fore != null:
		fore.buzz(float(what["buzz"]) * 0.7, 0.06)
	if id == "taser":
		return
	if id == "shotgun":   # pump it yourself
		loaded = false
		_spent = true
		return
	_throw_case()
	back = 1.0
	_snap = 1.0
	if has_mag and rounds > 0:
		rounds -= 1
	else:
		loaded = false
		open = true
		_snap = 0.0
	Game.dirty()


var _spent: bool = false          # an empty shell is still in the shotgun


func _throw_case() -> void:
	var c: String = what["case"]
	if c == "":
		return
	Fx.case(c, Transform3D(global_basis.orthonormalized(), spot(v3(parts["port"]))), (global_basis.x.normalized() * randf_range(1.1, 1.7) + Vector3.UP * randf_range(1.0, 1.6) + global_basis.z.normalized() * randf_range(0.1, 0.5)) + player.velocity)


func _impact(h: Dictionary, d: Vector3, hits: Dictionary) -> void:
	var o: Node = h["collider"]
	var at: Vector3 = h["position"]
	var n: Vector3 = h["normal"]
	if o.has_meta("person"):
		var p: Person = o.get_meta("person")
		var head: bool = at.y > p.pos.y + 0.80 * p.tall
		hits[p] = float(hits.get(p, 0.0)) + float(what["dmg"]) * (2.2 if head else 1.0)
		if id != "taser":
			Fx.puff(at, n, Color(1.0, 0.95, 0.80))
			Sfx.play("punch", at, -2.0)
	elif o.has_meta("doll"):
		var dl: Doll = o.get_meta("doll")
		dl.shove(int(o.get_meta("piece")), d * float(what["push"]) * (1.6 if int(what["pellets"]) == 1 else 0.5))
		if dl.who != null:
			dl.who.hurt(float(what["dmg"]))
			if id == "taser":
				dl.limp = 2.5
			else:
				Fx.puff(at, n, Color(1.0, 0.95, 0.80))
	elif o is RigidBody3D:
		if o is Loose and not (o as Loose).in_hand and (o as Loose).freeze:   # shot off its shelf
			(o as Loose).set_physics_process(true)
			(o as Loose).let_go(d * 1.6 + Vector3.UP * 0.6)
		(o as RigidBody3D).sleeping = false
		(o as RigidBody3D).apply_impulse(d * float(what["push"]) * 0.35, at - (o as RigidBody3D).global_position)
		Fx.puff(at, n, Color(0.95, 0.90, 0.75))
	elif id != "taser":
		if o.has_method("shot_at"):   # shop windows, bottles, ...
			o.call("shot_at", at, d, float(what["dmg"]))
		else:
			Fx.hole(at, n)
			Fx.puff(at, n, Color(0.80, 0.78, 0.74))
			Sfx.play("hit_wall", at, -6.0)
			if randf() < 0.14:
				Sfx.play("ricochet", at, -8.0)


# --- your other hand --------------------------------------------------------------------------

## The other hand squeezes grip: is it at the pouch, the slide, the pump or the front grip? Gives back true if it does something here.
func help(h: Hand) -> bool:
	if not shoots() or state != HAND:
		return false
	var m: float = Game.m
	var p: Vector3 = h.palm()
	if id != "taser" and p.distance_to(pouch_at()) < 0.16 * m:
		var l: Loose = Loose.make("mag_" + id)
		l.rounds = int(what["holds"]) if id != "shotgun" else 1
		get_parent().add_child(l)
		l.global_transform = Transform3D(h.hand_xf().basis * Basis(Vector3.RIGHT, tilt(h.left)), p)
		h.take(l)
		Sfx.play("mag_out", p, -4.0)
		return true
	var best: float = 0.105 * m
	var how: String = ""
	if parts["rack"] != null and id != "shotgun":
		var d: float = p.distance_to(spot(v3(parts["rack"]) + Vector3(0, 0, back * float(parts["slide"]))))
		if d < best:
			best = d
			how = "rack"
	if parts["fore"] != null:
		var d: float = p.distance_to(spot(v3(parts["fore"]) + Vector3(0, 0, back * float(parts["slide"]) if id == "shotgun" else 0.0)))
		if d < best + 0.03 * m:
			best = d
			how = "fore"
	elif p.distance_to(global_position) < minf(0.13 * m, best * 1.15 + 0.01):
		how = "fore"   # the second hand around the first
	if how == "":
		return false
	h.aid = self
	if how == "rack":
		rack = h
		_from = _along(h) - back * float(parts["slide"]) * K
		_full_back = false
	else:
		fore = h
		_from = _along(h) - back * float(parts["slide"]) * K
	h.buzz(0.4, 0.04)
	Sfx.play("tool_grab", p, -8.0)
	return true


## Would the other hand find something to hold on to here?
func near_help(p: Vector3) -> bool:
	if not shoots() or state != HAND:
		return false
	var m: float = Game.m
	return (id != "taser" and p.distance_to(pouch_at()) < 0.16 * m) or (parts["fore"] != null and p.distance_to(spot(v3(parts["fore"]))) < 0.13 * m) or (parts["rack"] != null and p.distance_to(spot(v3(parts["rack"]))) < 0.10 * m) or p.distance_to(global_position) < 0.12 * m


func unhelp(h: Hand) -> void:
	h.aid = null
	if rack == h:
		rack = null
		_close()
	if fore == h:
		_let_go_fore()


func _let_go_fore() -> void:
	if fore != null and fore.aid == self:
		fore.aid = null
	fore = null


## How far along the barrel a hand is, in the gun's own space.
func _along(h: Hand) -> float:
	var b: Basis = hand.hand_xf().basis * _goal.basis
	return b.z.normalized().dot(h.palm() - global_position)


func _work_slide(_dt: float) -> void:
	if id == "shotgun":
		if fore == null:
			return
		var g: float = global_basis.z.normalized().dot(fore.palm() - hand.pos) - (_pump_from if _pump_from != INF else 0.0)
		if _pump_from == INF or _pumped_by != fore:   # took hold: this is "forward" or "back", whichever it is now
			_pumped_by = fore
			_pump_from = global_basis.z.normalized().dot(fore.palm() - hand.pos) - back * float(parts["slide"]) * K
			g = back * float(parts["slide"]) * K
		var was: float = back
		back = clampf(g / (float(parts["slide"]) * K), 0.0, 1.0)
		if g < -0.02 * Game.m:   # hand further forward than the pump can go: take hold again from here
			_pump_from += g
		if was < 0.88 and back >= 0.88 and not _full_back:
			_full_back = true
			Sfx.play("pump_back", global_position, 0.0)
			hand.buzz(0.5, 0.04)
			fore.buzz(0.7, 0.04)
			if _spent or loaded:
				_throw_case()
			_spent = false
			loaded = false
		elif _full_back and back < 0.12:
			_full_back = false
			Sfx.play("pump_fwd", global_position, 1.0)
			hand.buzz(0.6, 0.04)
			fore.buzz(0.8, 0.04)
			if rounds > 0:
				rounds -= 1
				loaded = true
			Game.dirty()
		return
	if rack != null:
		if not rack.grip or rack.palm().distance_to(spot(v3(parts["rack"]))) > 0.40 * Game.m:
			unhelp(rack)
			return
		var g: float = _along(rack) - _from
		back = clampf(g / (float(parts["slide"]) * K), 0.0, 1.0)
		if back > 0.86 and not _full_back:
			_full_back = true
			Sfx.play("slide_back", global_position, -1.0)
			rack.buzz(0.6, 0.03)
			hand.buzz(0.4, 0.03)
			if loaded:   # the round that was in there jumps out
				_throw_case()
				loaded = false


var _pump_from: float = INF
var _pumped_by: Hand = null


## The slide jumps forward and takes a round along, if there is one.
func _close() -> void:
	if back < 0.05 and not open:
		return
	if _full_back or open:
		if has_mag and rounds > 0:
			rounds -= 1
			loaded = true
			open = false
		elif has_mag or not loaded:
			open = open or (has_mag and rounds <= 0)
	_full_back = false
	if open and not loaded:   # nothing to load: it stays at the back
		back = 1.0
		_snap = 0.0
		return
	_snap = 1.0
	Sfx.play("slide_fwd", global_position, 0.0)
	if hand != null:
		hand.buzz(0.6, 0.035)
	Game.dirty()


## B or Y: lets the open slide go if there is a full magazine in, otherwise drops the magazine.
func release() -> void:
	if not shoots() or id in ["taser", "shotgun"] or state != HAND:
		return
	if open and has_mag and rounds > 0:
		_close()
		return
	if not has_mag:
		return
	has_mag = false
	var l: Loose = Loose.make("mag_" + id)
	l.rounds = rounds
	rounds = 0
	get_parent().add_child(l)
	l.global_transform = Transform3D(global_basis.orthonormalized(), spot(v3(parts["mag"]) + Vector3(0, -0.03, 0)))
	l.linear_velocity = -global_basis.y.normalized() * 1.1 + player.velocity
	l.fade = 25.0
	Sfx.play("mag_out", global_position, -1.0)
	hand.buzz(0.4, 0.04)
	Game.dirty()


## A magazine or shell in your other hand comes close enough: it goes in.
func _fresh_mag() -> void:
	var o: Hand = hand.other
	var l: Loose = o.held
	if l == null or not is_instance_valid(l) or l.id != "mag_" + id:
		return
	if id == "shotgun":
		if rounds < int(what["holds"]) and l.global_position.distance_to(spot(v3(parts["mag"]))) < 0.095 * Game.m:
			rounds += 1
			o.held = null
			l.collect()
			Sfx.play("shell_in", global_position, 0.0)
			o.buzz(0.6, 0.04)
			hand.buzz(0.3, 0.03)
			Game.dirty()
		return
	if has_mag or l.global_position.distance_to(spot(v3(parts["mag"]))) > 0.085 * Game.m:
		return
	has_mag = true
	rounds = l.rounds
	o.held = null
	l.collect()
	Sfx.play("mag_in", global_position, 1.0)
	o.buzz(0.8, 0.05)
	hand.buzz(0.5, 0.05)
	Game.dirty()


# --- the bat ------------------------------------------------------------------------------------

func _bat(dt: float) -> void:
	var tip: Vector3 = spot(Vector3(0, 0, -0.52))
	var low: Vector3 = spot(Vector3(0, 0, -0.10))
	var v: Vector3 = (tip - _tip) / maxf(dt, 0.001) if _tip != Vector3.INF else Vector3.ZERO
	var was: Vector3 = _tip
	_tip = tip
	_hit_t -= dt
	var fast: float = v.length() / Game.m
	if fast > 6.0 and _swing <= 0.0:
		_swing = 0.5
		Sfx.play("whoosh", tip, -4.0)
	_swing = maxf(0.0, _swing - dt)
	if fast < 3.2 or _hit_t > 0.0 or was == Vector3.INF or Game.crowd == null:
		return
	for p: Person in Game.crowd.people.duplicate():
		if p.doll != null or p.pos.distance_squared_to(tip) > 2.2:
			continue
		var top: Vector3 = p.pos + Vector3.UP * 1.0 * p.tall
		var q: PackedVector3Array = Geometry3D.get_closest_points_between_segments(low, tip, p.pos + Vector3.UP * 0.12, top)
		if q[0].distance_to(q[1]) < 0.19:
			_hit_t = 0.28
			Sfx.play("bonk", q[0], 3.0)
			hand.buzz(1.0, 0.10)
			if fore != null:
				fore.buzz(0.8, 0.10)
			Fx.puff(q[0], -v.normalized(), Color(1.0, 0.92, 0.45))
			Game.crowd.knock(p, v.limit_length(9.0) * 0.62 + Vector3.UP * 1.4, float(what["dmg"]) * clampf(fast / 7.0, 0.5, 1.6), "hit")
			return
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(was, tip + v * dt * 0.5, 1 | 2))
	if not h.is_empty() and h["collider"] != self:
		_hit_t = 0.25
		var o: Node = h["collider"]
		if o.has_method("shot_at"):
			o.call("shot_at", h["position"], v.normalized(), 60.0)
		elif o is RigidBody3D:
			(o as RigidBody3D).sleeping = false
			(o as RigidBody3D).linear_velocity += v.limit_length(12.0) * 0.7
		Sfx.play("bonk" if not o is StaticBody3D else "hit_wall", h["position"], 0.0)
		hand.buzz(0.9, 0.08)


# --- belt and saving --------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var d: Dictionary = super.to_dict()
	d["r"] = rounds
	d["m"] = has_mag
	d["l"] = loaded
	return d


func fill_from(d: Dictionary) -> void:
	rounds = clampi(int(d.get("r", rounds)), 0, int(what["holds"]))
	has_mag = bool(d.get("m", true))
	loaded = bool(d.get("l", loaded))
	open = shoots() and not loaded and id in ["pistol", "smg", "rifle"]
	back = 1.0 if open else 0.0


func dist(p: Vector3) -> float:
	# close to the handle or anywhere along the gun
	var l: Vector3 = global_transform.affine_inverse() * p / K
	var a: Vector3 = Vector3(0, -0.02, 0.02)
	var b: Vector3 = Vector3(0, 0.05, float((parts["muzzle"] as Array)[2]) * 0.8)
	return minf(l.distance_to(a) - 0.02, Geometry3D.get_closest_point_to_segment(l, a, b).distance_to(l) + 0.02) * K
