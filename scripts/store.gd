class_name Store
extends Room
## The corner store. Fill your bag from the shelves, or get the till open: scare the clerk with a weapon, or smash it.
## The clerk presses the alarm as soon as you look away; cameras see everything until you break them. At night it is locked and nobody is there.

const OUT: float = 0.33                    ## how far the drawer of the till slides out
var clerk: Person = null
var glasses: Array[Breakable] = []
var cams: Array[Dictionary] = []          ## {"n": Breakable, "eye": Vector3, "ok": bool}
var items: Array[Loose] = []
var till: Breakable
var opened: bool = false
var ringing: float = 0.0
var stolen: int = 0                       ## worth of what you took and have not paid
var on_tape: bool = false                 ## a camera saw it
var crime: String = ""                    ## the worst thing that happened in here
var _drawer: MeshInstance3D
var _out: float = 0.0
var _where: Dictionary = {}
var _tick: float = 0.0
var _scared: float = 0.0
var _press: float = 0.0
var _inside: bool = false
var _was_in: bool = false
var _bell: AudioStreamPlayer3D
var _light: MeshInstance3D
var _told: bool = false
var _hello: float = 0.0


func _init() -> void:
	ready_to_enter = true


func at(k: String) -> Dictionary:
	return _where[k]


func _ready() -> void:
	for t: Dictionary in info["things"]:
		match t["k"]:
			"camera": _camera(t)
			"item": pass
			_: _where[t["k"]] = t
	_front()
	_till()
	var a: Node3D = _model("alarm_button", at("alarm"))
	a.name = "Alarm"
	_light = _model("siren", at("siren"))
	Game.night_changed.connect(func(_on: bool) -> void: _new_day())
	city.player.moved.connect(func(why: Player.Why) -> void:   # caught or dead: that settles it
		if why != Player.Why.STUCK:
			crime = ""
			stolen = 0
			on_tape = false
			_was_in = false
			_told = false
			_press = 0.0
			_scared = 0.0
			ringing = minf(ringing, 1.0))
	_new_day.call_deferred()


func _model(n: String, t: Dictionary) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh(n)
	add_child(mi)
	mi.global_transform = Transform3D(Basis(Vector3.UP, float(t["r"])), city.v3(t["p"]))
	return mi


## Windows and the front door. By day the door stands open.
func _front() -> void:
	for g: Breakable in glasses:
		g.queue_free()
	glasses.clear()
	for d: Dictionary in city.data["panes"] + city.data["doors"]:
		if d["at"] != room:
			continue
		var size: Vector3 = Vector3(float(d["w"]), float(d["h"]), 0.05)
		var b: Breakable = Breakable.glass(size, 3 if size.x > 2.0 else 1)
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, float(d["r"])), city.v3(d["p"]))
		if city.data["doors"].has(d) and not Game.night:
			b.global_transform = b.global_transform * Transform3D(Basis.IDENTITY, Vector3(-size.x * 0.5, 0, -0.06)) * Transform3D(Basis(Vector3.UP, 1.72), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(size.x * 0.5, 0, 0))
		b.broken.connect(func(_a: Vector3, _d: Vector3) -> void: _bad("break"))
		glasses.append(b)


func _till() -> void:
	var t: Dictionary = at("till")
	till = Breakable.new()
	till.hp = 30.0
	till.sound = "thud_metal"
	Screens.box_on(till, Vector3(0.42, 0.36, 0.42), Vector3(0, 0.18, 0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh("till")
	till.add_child(mi)
	_drawer = MeshInstance3D.new()
	_drawer.mesh = Models.get_mesh("till_drawer")
	till.add_child(_drawer)
	add_child(till)
	till.global_transform = Transform3D(Basis(Vector3.UP, float(t["r"])), city.v3(t["p"]))
	till.broken.connect(func(_a: Vector3, _d: Vector3) -> void:
		_bad("robbery")
		open_till())


func _camera(t: Dictionary) -> void:
	var b: Breakable = Breakable.new()
	b.hp = 8.0
	b.sound = "clack"
	Screens.box_on(b, Vector3(0.16, 0.20, 0.30), Vector3(0, 0, 0.03))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh("camera")
	b.add_child(mi)
	add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, float(t["r"])), city.v3(t["p"]))
	var c: Dictionary = {"n": b, "ok": true, "mesh": mi}
	cams.append(c)
	b.broken.connect(func(p: Vector3, d: Vector3) -> void:
		c["ok"] = false
		Fx.puff(p, -d, Color(1.0, 0.85, 0.4))
		Sfx.play("break_glass", p, -6.0)
		mi.rotation.x = 1.1)


## Everything is back on the shelves and in the till.
func _new_day() -> void:
	opened = false
	stolen = 0
	crime = ""
	on_tape = false
	ringing = 0.0
	_told = false
	_press = 0.0
	_scared = 0.0
	_out = 0.0
	till.whole = true
	till.hp = 30.0
	Game.facts.erase("gone_" + room)
	for c: Dictionary in cams:
		c["ok"] = true
		(c["n"] as Breakable).whole = true
		(c["n"] as Breakable).hp = 8.0
		(c["mesh"] as MeshInstance3D).rotation.x = 0.0
	_front()
	if near:
		come_and_go(false)
		come_and_go(true)


func come_and_go(here: bool) -> void:
	if not here:
		for l: Loose in items:
			if is_instance_valid(l) and not l.in_hand and l.freeze:
				l.queue_free()
		items.clear()
		if clerk != null and clerk.id >= 0:
			city.crowd.remove(clerk)
		clerk = null
		return
	var gone: Array = Game.facts.get("gone_" + room, [])
	var i: int = 0
	for t: Dictionary in info["things"]:
		if t["k"] != "item":
			continue
		if not gone.has(i) and not gone.has(float(i)):
			var l: Loose = Loose.make(str(t["id"]))
			l.freeze = true
			l.set_meta("shelf", i)
			city.add_child(l)
			l.global_transform = Transform3D(Basis(Vector3.UP, float(t["r"])), city.v3(t["p"]))
			items.append(l)
		i += 1
	if not Game.night and clerk == null and not Game.facts.has("no_clerk_" + room):
		var t: Dictionary = at("clerk")
		clerk = city.crowd.add(Person.new(city.crowd, Looks.clerk(), city.v3(t["p"]), float(t["r"])))
		if clerk != null:
			clerk.fixed = true
			clerk.home = city.v3(t["p"])
			clerk.home_yaw = float(t["r"])
			clerk.state = Person.SPOT
			clerk.brave = randf()
			clerk.play("behind", 0.0)


## The drawer jumps out, full of money.
func open_till() -> void:
	if opened:
		return
	opened = true
	Game.facts["robbed_" + room] = int(Game.facts.get("robbed_" + room, 0)) + 1
	Sfx.play("till", till.global_position, 2.0)
	for i: int in 6:
		var l: Loose = Loose.make("cash" if i < 4 else "coins")
		l.freeze = true
		city.add_child(l)
		l.set_meta("till", Vector3(-0.115 + 0.115 * (i % 3), 0.035, 0.10 - 0.19 * (i / 3)))
		items.append(l)


## Something bad happened in here. The worst of it is what they will call the police for.
func _bad(what: String) -> void:
	if crime == "" or float(Law.BAD[what]) > float(Law.BAD[crime]):
		crime = what
	if Game.night and what in ["break", "robbery"]:
		ring()


func ring() -> void:
	if ringing > 0.0:
		return
	ringing = 26.0
	_told = false
	_press = 2.5
	if _bell == null:
		_bell = Sfx.loop_on(self, "alarm", -2.0)
		_bell.max_distance = 60.0
		_bell.unit_size = 7.0
	_bell.global_position = city.v3(at("siren")["p"])
	_bell.play()
	city.crowd.witness(_bell.global_position, 22.0, 0.5, "robbery", null, true)


func _process(dt: float) -> void:
	super._process(dt)
	_out = move_toward(_out, 1.0 if opened else 0.0, dt * 5.0)
	_drawer.position.z = OUT * _out
	if ringing > 0.0:
		ringing -= dt
		_light.scale = Vector3.ONE * (1.0 + 0.35 * maxf(0.0, sin(ringing * 11.0)))
		if _press > 0.0:
			_press -= dt
			if _press <= 0.0 and not _told:
				_told = true
				city.law.report(crime if crime != "" else "robbery", city.v3(at("till")["p"]), false, on_tape or (clerk != null and clerk.saw))
		if ringing <= 0.0 and _bell != null:
			_bell.stop()
	if not near:
		return
	for l: Loose in items:
		if is_instance_valid(l) and l.has_meta("till") and l.freeze and not l.in_hand:
			l.global_transform = till.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), (l.get_meta("till") as Vector3) + Vector3(0, 0, OUT * _out))
			l.visible = _out > 0.3
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.15
		_think(0.15)


## The clerk, the cameras, and what is missing.
func _think(dt: float) -> void:
	var you: Vector3 = city.player.head_pos()
	_inside = holds(you)
	if _inside and not _was_in:
		Sfx.play("door_bell", city.v3(info["things"][0]["p"]), -6.0, 0.0)
		_hello = 2.2
	# what has left the shelves
	for l: Loose in items.duplicate():
		var gone: bool = not is_instance_valid(l) or l.is_queued_for_deletion() or l.in_hand or not l.freeze
		if gone:
			items.erase(l)
			if is_instance_valid(l) and not l.is_queued_for_deletion():
				if l.in_hand:
					stolen += Game.value_of(l.id)
				if l.has_meta("shelf"):
					var g: Array = Game.facts.get("gone_" + room, [])
					g.append(int(l.get_meta("shelf")))
					Game.facts["gone_" + room] = g
				if l.has_meta("till"):
					_bad("robbery")
	# cameras
	var doing: bool = _inside and (crime != "" or stolen > 0 or (city.crowd.armed() and city.crowd.target == clerk and clerk != null))
	for c: Dictionary in cams:
		var n: Breakable = c["n"]
		if c["ok"] and doing and n.global_position.distance_to(you) < 11.0 and city.crowd.clear(n.global_position + n.global_basis.z * 0.2 + Vector3.DOWN * 0.08, you):
			on_tape = true
	if clerk != null and (clerk.id < 0 or clerk.state == Person.OUT):
		if clerk.id < 0:
			clerk = null
	if clerk != null and clerk.up_and_about():
		_clerk(dt, you)
	# out of the door without paying
	if not _inside and _was_in and stolen > 0 and crime == "":
		_bad("steal")
	if not _inside and crime != "" and not _told and ringing <= 0.0:
		var knows: bool = clerk != null and clerk.up_and_about() and (clerk.saw or crime != "steal")
		if knows or on_tape:
			_told = true
			get_tree().create_timer(randf_range(2.5, 5.0) if knows else 14.0).timeout.connect(func() -> void:
				if crime == "":   # you slept in the meantime
					return
				city.law.report(crime, city.v3(at("till")["p"]), false)
				crime = ""
				stolen = 0
				_told = false)
			if clerk != null and clerk.up_and_about():
				clerk.state = Person.SPOT
				clerk.mood = "worry"
				clerk.talking = true
				clerk.play("call", 0.3)
	_was_in = _inside


func _clerk(dt: float, you: Vector3) -> void:
	var c: Crowd = city.crowd
	_hello = maxf(0.0, _hello - dt)
	if _hello > 0.0 and clerk.state == Person.SPOT and clerk.fear <= 0.0:
		clerk.eyes_on = you
		if clerk.act != "wave":
			clerk.mood = "happy"
			clerk.play("wave", 0.25)
	elif clerk.act == "wave" and clerk.state == Person.SPOT:
		clerk.mood = "fine"
		clerk.play("behind", 0.3)
	var threat: bool = c.aimed_at(clerk)
	if threat and _inside:
		_bad("gun")
		clerk.saw = true
		_scared += dt
		_press = randf_range(2.4, 4.0) / (1.0 + 0.35 * int(Game.facts.get("robbed_" + room, 0)))   # after the first robbery they are quicker
		if _scared > 1.4 and not opened:
			_bad("robbery")
			clerk.play("behind", 0.15)
			open_till()
			clerk.state = Person.HANDS
			clerk.stay = 3.0
			clerk.play("handsup", 0.5)
		return
	_scared = maxf(0.0, _scared - dt * 0.4)
	if stolen > 0 and _inside and crime == "" and clerk.pos.distance_to(you) < 9.0 and c.clear(clerk.eye(), you):
		clerk.saw = true
		clerk.eyes_on = you
		if clerk.mood != "angry":
			clerk.mood = "angry"
			clerk.talking = true
	if crime in ["gun", "robbery", "break", "shot"] and ringing <= 0.0 and clerk.state != Person.DOWN:   # nobody is pointing at me: the button!
		_press -= dt
		if clerk.state != Person.COWER and _press < 1.2:
			clerk.state = Person.COWER
			clerk.stay = 6.0
			clerk.mood = "scared"
			clerk.play("cower", 0.25)
		if _press <= 0.0:
			Sfx.play("click", clerk.pos + Vector3.UP * 0.4, 0.0)
			ring()
