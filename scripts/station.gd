class_name Station
extends Room
## The police station. When they catch you, you wake up in the cell: pay the fine, or shake the old door until the lock gives.
## Your weapons lie on the desk outside.

var door: StaticBody3D
var open: float = 0.0
var shake: float = 0.0
var desk: Cop = null
var _where: Dictionary = {}
var _fine: Label3D
var _hint: Label3D
var _pay: PushButton
var _rattle: float = 0.0
var _look_t: float = 0.0


func _init() -> void:
	ready_to_enter = true


func _ready() -> void:
	for t: Dictionary in info["things"]:
		_where[t["k"]] = t
	for d: Dictionary in city.data["panes"] + city.data["doors"]:
		if d["at"] != room:
			continue
		var size: Vector3 = Vector3(float(d["w"]), float(d["h"]), 0.05)
		var b: Breakable = Breakable.glass(size, 4 if size.x > 2.0 else 1)
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, float(d["r"])), city.v3(d["p"]))
		if city.data["doors"].has(d):
			b.global_transform = b.global_transform * Transform3D(Basis.IDENTITY, Vector3(-size.x * 0.5, 0, -0.06)) * Transform3D(Basis(Vector3.UP, 1.72), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(size.x * 0.5, 0, 0))
	door = _leaf(_where["cell_door"])
	var other: StaticBody3D = _leaf(_where["cell_open"])
	_swing(other, 1.35)
	var s: Node3D = Screens.plain(1.05, 0.62)
	add_child(s)
	s.global_transform = Transform3D(Basis(Vector3.UP, float(_where["screen_fine"]["r"])), city.v3(_where["screen_fine"]["p"]))
	_fine = Screens.say(s, "", 0.085, Vector3(0, 0.185, 0.03))
	_hint = Screens.say(s, "or shake the door until it gives", 0.040, Vector3(0, 0.085, 0.03), Screens.GREY, 500)
	_pay = PushButton.make_touch(0.62, 0.20, Color(0.10, 0.55, 0.25), "Pay and leave", 0.062)
	_pay.position = Vector3(0, -0.13, 0.03)
	s.add_child(_pay)
	_pay.pressed.connect(_paid)
	Game.changed.connect(_show)
	_show()


func _leaf(t: Dictionary) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	Screens.box_on(b, Vector3(0.92, 1.76, 0.06), Vector3(0.46, 0.90, 0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh("cell_door")
	mi.position.x = 0.46
	b.add_child(mi)
	add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, float(t["r"])), city.v3(t["p"]) + Vector3(-0.46, 0, 0))
	return b


func _swing(b: StaticBody3D, a: float) -> void:
	b.rotation.y = a


func jailed() -> bool:
	return bool(Game.facts.get("jail", false))


func _show() -> void:
	var f: int = int(Game.facts.get("fine", 130))
	_fine.text = "Fine: $%d" % f if jailed() else "You are free to go"
	_pay.tint(Color(0.10, 0.55, 0.25) if Game.cash >= f and jailed() else Color(0.25, 0.28, 0.34))


func _paid() -> void:
	var f: int = int(Game.facts.get("fine", 130))
	if not jailed():
		return
	if Game.cash < f:
		Sfx.play("no", _pay.global_position, -4.0)
		_hint.text = "not enough money: shake the door"
		return
	Game.cash -= f
	Sfx.play("till", _pay.global_position, 0.0)
	_free()


func _free() -> void:
	Game.facts["jail"] = false
	shake = 0.0
	Sfx.play("thud_metal", door.global_position + Vector3.UP, 3.0)
	Game.done()


## Where you wake up.
func cell_at() -> Vector3:
	return city.v3(_where["cell"]["p"]) + Vector3.UP * (0.60 * Game.body() + 0.02)


## What they took from you ends up on the desk by the lockers.
func lock_up(things: Array[Gear]) -> void:
	var i: int = 0
	for g: Gear in things:
		g.leave()
		g.state = Gear.LOOSE
		g._apply()
		g.linear_velocity = Vector3.ZERO
		g.angular_velocity = Vector3.ZERO
		g.global_transform = Transform3D(Basis(Vector3.UP, 0.2) * Basis(Vector3.BACK, PI * 0.5), Vector3(14.3 + 0.42 * (i % 3), 0.80 + 0.14 * (i / 3), -59.9))
		i += 1


func come_and_go(here: bool) -> void:
	if here:
		_at_the_desk()
	elif desk != null and desk.id >= 0 and not Game.wanted():
		city.crowd.remove(desk)
		desk = null


## Somebody always sits at the front desk, and comes after you when you are wanted.
func _at_the_desk() -> void:
	if desk != null and desk.id >= 0:
		return
	var t: Dictionary = _where["desk_cop"]
	desk = city.law.enlist(city.v3(t["p"]))
	if desk != null:
		desk.post = city.v3(t["p"])
		desk.post_yaw = float(t["r"])
		desk.yaw = desk.post_yaw
		desk.job = Cop.POST
		desk.state = Person.WALK
		desk.play("behind", 0.0)


func _process(dt: float) -> void:
	super._process(dt)
	open = move_toward(open, 0.0 if jailed() else 1.0, dt * 2.5)
	door.rotation.y = 1.45 * smoothstep(0.0, 1.0, open) + (0.02 * sin(shake * 60.0) if _rattle > 0.0 else 0.0)
	_rattle = maxf(0.0, _rattle - dt)
	if near and not Game.wanted():
		_look_t -= dt
		if _look_t <= 0.0:   # a new one, when nobody is watching
			_look_t = 2.0
			if (desk == null or desk.id < 0) and city.crowd._unseen(city.v3(_where["desk_cop"]["p"])):
				_at_the_desk()
	if not near or not jailed():
		return
	for h: Hand in city.player.hands:   # both hands on the bars, back and forth
		if h.state == Hand.GRAB and h.pos.distance_to(door.global_transform * Vector3(0.46, 0.9, 0)) < 1.0 and h.speed > 1.3 * Game.m:
			shake += dt * clampf(h.speed / Game.m / 3.0, 0.4, 1.6)
			if _rattle <= 0.0:
				_rattle = 0.22
				Sfx.play("thud_metal", h.pos, -2.0, 0.15)
				h.buzz(0.6, 0.05)
	if shake > 4.5:
		_free()
		city.law.report("escape", cell_at(), false, true)
