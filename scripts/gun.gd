class_name Gun
extends Item
## Guns: chamber, magazine, slide, pump or drum. You load them with your hands.
## A / X: drops the magazine; if the slide is locked back and a fresh one is in, it closes the slide.

var chamber: bool = true
var spent: bool = false            ## an empty shell is still in there (pump guns)
var mag: int = 0                   ## rounds in the magazine, -1 = there is none
var locked_back: bool = false
var slide: float = 0.0             ## 0 closed .. 1 all the way back
var open: bool = false             ## revolver: drum swung out
var barrel_t: float = 0.0
var _slide_v: float = 0.0
var _down: bool = false
var _rack_from: float = 0.0
var _racked: bool = false
var _drum: float = 0.0
var _swing_out: float = 0.0
var _bloom: float = 0.0
var _flame: MeshInstance3D
var _flame_t: float = 0.0
var _mag_node: Node3D
var _quick: float = -1.0
var _heat: float = 0.0


func _build() -> void:
	super._build()
	mag = int(d["rounds"]) - (0 if d.has("drum") else 1)
	if d.has("mag") and not d.has("drum") and not d.has("single"):
		_mag_node = Mat.node(d["mag"])
		_mag_node.position = d["well"]
		visual.add_child(_mag_node)
	_flame = MeshInstance3D.new()
	_flame.mesh = Mat.model("flame")
	_flame.material_override = Mat.fresh("flame")
	_flame.name = "flame"
	_flame.position = d["muzzle"]
	_flame.visible = false
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(_flame)


func refill() -> void:
	mag = int(d["rounds"]) - (0 if d.has("drum") else 1)
	chamber = true
	spent = false
	locked_back = false
	open = false
	slide = 0.0
	if _mag_node != null:
		_mag_node.visible = true


func _edge() -> Array:
	return [d["muzzle"], Vector3(0, 0.07, -0.06)]


func status() -> String:
	if d.has("endless"):
		return "NAILS"
	if d.has("drum"):
		return "OPEN" if open else "%d / %d" % [mag, d["rounds"]]
	if spent:
		return "PUMP"
	if mag < 0:
		return "%d\nNO MAG" % int(chamber)
	if locked_back:
		return "CLOSE\nSLIDE" if mag > 0 else "EMPTY"
	return "%d / %d" % [mag + int(chamber), d["rounds"]]


func ready_to_fire() -> bool:
	if d.has("endless"):
		return true
	if d.has("drum"):
		return mag > 0 and not open
	return chamber and not locked_back and slide < 0.2


# --- hands ---------------------------------------------------------------------

func _second_reach(at: Vector3, xf: Transform3D) -> Array:
	var fore: float = (xf * (d["fore"] as Vector3)).distance_to(at)
	var best: Array = [fore * (0.8 if not d.has("steady") else 1.0), "fore"]
	if d.has("rack"):
		var r: float = (xf * ((d["rack"] as Vector3) + Vector3(0, 0, slide * float(d["travel"])))).distance_to(at)
		if r < float(best[0]) + 0.02:
			best = [r, "rack"]
	return best


func take(p: Paw, how: String) -> void:
	super.take(p, how)
	if how == "rack":
		_rack_from = _along(p) - slide * float(d["travel"])
		_racked = false
	elif how == "fore":
		fore_at = d["fore"]
		_rack_from = _along(p)


func _two_handed() -> bool:
	return not d.has("steady")


## How far a hand has moved back along the barrel.
func _along(p: Paw) -> float:
	var g: Transform3D = Transform3D(_hand_basis(main), main.shown()) if second_how == "rack" else visual.global_transform
	return (g.affine_inverse() * p.shown()).z


func leave(p: Paw) -> void:
	if p == second and second_how == "rack":
		_slide_v = 0.0
	super.leave(p)


func _fore_spot() -> Vector3:
	if second_how == "rack":
		return (d["rack"] as Vector3) + Vector3(0, 0, slide * float(d["travel"]))
	if d.has("pump"):
		return (d["fore"] as Vector3) + Vector3(0, 0, slide * float(d["travel"]))
	return d["fore"]


func fingers(p: Paw, t: float) -> Array[float]:
	if p == second:
		return [0.55, 0.60, 0.5]
	return [0.38 + 0.42 * t, 0.86, 0.62]


func button(p: Paw) -> void:
	if p != main:
		return
	if d.has("endless"):
		return
	if d.has("drum"):
		_flip()
		return
	if Game.t("hand_reload") < 0.5:
		_quick = 0.7
		_drop_mag()
		return
	if locked_back and mag > 0:
		_close()
	elif not d.has("single") and mag >= 0:
		_drop_mag()
	else:
		Sfx.play("click", global_position, -6.0)


func _drop_mag() -> void:
	if d.has("single") or mag < 0:
		return
	var m: Ammo = Item.make(d["mag"]) as Ammo
	m.rounds = mag
	mag = -1
	get_parent().add_child(m)
	m.global_transform = visual.global_transform * Transform3D(Basis.IDENTITY, d["well"])
	m.linear_velocity = linear_velocity * 0.5 + visual.global_basis.y * -1.4
	m.add_collision_exception_with(self)
	_mag_node.visible = false
	Sfx.play("mag_out", global_position, -2.0)
	if main != null:
		main.buzz(0.4, 0.04)


func fresh_ammo() -> Item:
	if d.has("endless"):
		return null
	var m: Ammo = Item.make(d["mag"]) as Ammo
	m.rounds = int(d["rounds"]) if not d.has("single") else 1
	return m


## Magazines, shells and speed loaders click in when they get close. Returns true if it took it.
func feed(m: Ammo) -> bool:
	if m.id != d.get("mag", ""):
		return false
	var at: Vector3 = visual.global_transform * (d["well"] as Vector3)
	if m.visual.global_position.distance_to(at) > (0.075 if not d.has("single") else 0.10):
		return false
	if d.has("drum"):
		if not open or mag > 0:
			return false
		mag = int(d["rounds"])
	elif d.has("single"):
		if mag + int(chamber) >= int(d["rounds"]):
			return false
		if not chamber and not spent and not d.has("pump"):
			chamber = true
		else:
			mag = maxi(mag, 0) + 1
	else:
		if mag >= 0:
			return false
		mag = m.rounds
		_mag_node.visible = true
	Sfx.play("mag_in" if not d.has("single") else "shell_in", at, 0.0)
	if main != null:
		main.buzz(0.7, 0.05)
	if m.main != null:
		m.main.buzz(0.7, 0.05)
	return true


func _flip() -> void:
	open = not open
	Sfx.play("drum_open" if open else "drum_close", global_position, -1.0)
	main.buzz(0.5, 0.05)
	if open:
		var out: int = int(d["rounds"]) - mag
		for i: int in out:
			Fx.casing(visual.global_transform * (d["eject"] as Vector3), visual.global_basis * Vector3(randf_range(-0.3, 0.3), 0.2, 1.6), "casing")
		if out > 0:
			mag = 0
	elif Game.t("hand_reload") < 0.5 and mag == 0:
		mag = int(d["rounds"])


## The slide springs forward and takes a round with it.
func _close() -> void:
	locked_back = false
	_slide_v = 0.0
	if mag > 0 and not chamber:
		mag -= 1
		chamber = true
	Sfx.play("slide_close", global_position, 0.0)
	if main != null:
		main.buzz(0.6, 0.05)


# --- firing -----------------------------------------------------------------------

func use(p: Paw, on: bool) -> void:
	if p != main:
		return
	if on:
		_down = true
		if ready_to_fire():
			if barrel_t <= 0.0:
				_fire()
		elif d.has("drum") and open:
			_flip()
		else:
			Sfx.play("dry", global_position, -3.0)
			p.buzz(0.25, 0.02)
	else:
		_down = false


func _fire() -> void:
	barrel_t = 60.0 / float(d["rpm"])
	var x: Transform3D = visual.global_transform
	var from: Vector3 = x * (d["muzzle"] as Vector3)
	var dir: Vector3 = -x.basis.z.normalized()
	var spread: float = deg_to_rad(float(d["spread"]) + _bloom)
	_bloom = minf(_bloom + 0.35, 2.2)
	if d.has("bombs"):
		var g: Gadget = Item.make("grenade") as Gadget
		get_parent().add_child(g)
		g.global_transform = Transform3D(x.basis, from)
		g.linear_velocity = dir * 17.0 + (player.velocity if player != null else Vector3.ZERO)
		g.shell()
	else:
		# from inside the gun, so nothing right in front of the barrel is skipped
		var start: Vector3 = x * Vector3(0, (d["muzzle"] as Vector3).y, -0.02)
		for i: int in int(d.get("pellets", 1)):
			var a: float = randf() * TAU
			var r: float = sqrt(randf()) * spread
			var b: Vector3 = (dir + x.basis.x * cos(a) * r + x.basis.y * sin(a) * r).normalized()
			Shots.fire(self, start, from, b, d)
	# recoil
	var k: Vector3 = d["kick"]
	var hands: float = 0.45 if second != null and second_how == "fore" else 1.0
	kick.z = minf(kick.z + k.z * (0.6 + 0.4 * hands), 0.16)
	_kv += Vector3(randf_range(-1.0, 1.0) * k.x, k.y * randf_range(0.85, 1.15), k.z * 0.6) * 22.0 * hands
	if player != null and not player.on_ground:
		player.velocity -= dir * k.y * 3.2
	if main != null:
		main.buzz(1.0, 0.05 + k.y * 0.22)
	if second != null:
		second.buzz(0.8, 0.05 + k.y * 0.15)
	# flash, smoke, noise
	var f: float = d["flash"]
	if f > 0.0:
		Fx.flash(from + dir * 0.12, 7.0 * f)
		_flame.visible = true
		_flame.scale = Vector3.ONE * (0.55 + f * 0.55) * randf_range(0.85, 1.15)
		_flame.rotation.z = randf() * TAU
		_flame_t = 0.034
		Fx.puff(from, dir, 3 + int(f * 5.0), Color(1.0, 0.72, 0.35), 0.007, 9.0 * f, 1.0, 0.16)
	Fx.smoke(from + dir * 0.06, dir * 1.3 + Vector3.UP * 0.2, 0.05 + 0.05 * f, Color(0.62, 0.60, 0.60, 0.38), 0.9, 3.2)
	_heat = minf(_heat + 0.25 * f, 1.0)
	Sfx.shot(d["sound"], from, f)
	Game.tell("fired", {"id": id})
	# what happens in the gun
	if d.has("endless"):
		pass
	elif d.has("drum"):
		mag -= 1
		_drum += 1.0
	elif d.has("pump"):
		chamber = false
		spent = true
	elif d.has("single"):
		chamber = mag > 0
		mag = maxi(0, mag - 1)
	else:
		_eject()
		_slide_v = 26.0
		if mag > 0:
			mag -= 1
			chamber = true
		else:
			chamber = false
			locked_back = true


func _eject() -> void:
	var x: Transform3D = visual.global_transform
	Fx.casing(x * (d["eject"] as Vector3), linear_velocity * 0.3 + x.basis * Vector3(randf_range(1.6, 2.4), randf_range(1.2, 2.0), randf_range(0.2, 0.9)), d.get("casing", "casing"))


func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if d.has("nails"):
		return


func _process(dt: float) -> void:
	super._process(dt)
	barrel_t -= dt
	_bloom = maxf(0.0, _bloom - dt * 3.0)
	_heat = maxf(0.0, _heat - dt * 0.35)
	if _flame_t > 0.0:
		_flame_t -= dt / maxf(Engine.time_scale, 0.2)
		if _flame_t <= 0.0:
			_flame.visible = false
	if _heat > 0.35 and randf() < dt * 14.0 * _heat:
		Fx.smoke(visual.global_transform * (d["muzzle"] as Vector3), Vector3.UP * 0.35, 0.02, Color(0.75, 0.73, 0.73, 0.22), 1.1, 4.0)
	if _quick > 0.0:
		_quick -= dt
		if _quick <= 0.0:
			mag = int(d["rounds"]) - 1
			if _mag_node != null:
				_mag_node.visible = true
			chamber = true
			spent = false
			locked_back = false
			Sfx.play("mag_in", global_position, 0.0)
			Sfx.play("slide_close", global_position, 0.0)
	if state == HELD and _down and d["auto"] and barrel_t <= 0.0:
		if ready_to_fire():
			_fire()
	if d.has("drum"):
		_swing_out = move_toward(_swing_out, 1.0 if open else 0.0, dt * 9.0)
		var n: Node3D = part("revolver_drum")
		n.position = Vector3(0, 0.069, -0.057) + Vector3(-0.044, -0.012, 0) * _swing_out
		n.rotation.z = lerp_angle(n.rotation.z, _drum * TAU / 6.0, 1.0 - exp(-30.0 * dt))
		part("revolver_hammer").rotation.x = 0.55 * clampf(main.ctrl.get_float("trigger") if main != null and not main.fake.has("trigger") else 0.0, 0.0, 1.0)
	_move_slide(dt)


func _move_slide(dt: float) -> void:
	if not d.has("slide"):
		return
	var travel: float = d["travel"]
	if second != null and second_how == "rack":
		var to: float = clampf((_along(second) - _rack_from) / travel, 0.0, 1.0)
		var was: float = slide
		slide = to
		if to > 0.92 and not _racked:
			_racked = true
			locked_back = false
			Sfx.play("slide_open", global_position, -1.0)
			second.buzz(0.6, 0.04)
			if chamber:
				chamber = false
				_eject()
		if _racked and to < 0.15 and was > to:
			_racked = false
			_close()
	elif d.has("pump"):
		if second != null and second_how == "fore":
			var to: float = clampf((_along(second) - _rack_from) / travel, 0.0, 1.0)
			if _along(second) < _rack_from:
				_rack_from = _along(second)
			if not (spent or not chamber or slide > 0.05) and to < 0.5:      # nothing to do: it only gives a little
				to *= 0.25
			slide = to
			if to > 0.85 and not _racked:
				_racked = true
				Sfx.play("pump_back", global_position, 0.0)
				second.buzz(0.7, 0.05)
				if spent or chamber:
					_eject()
				if chamber and not spent:
					chamber = false
				spent = false
			elif to < 0.18 and _racked:
				_racked = false
				Sfx.play("pump_front", global_position, 0.0)
				second.buzz(0.7, 0.05)
				if mag > 0 and not chamber:
					mag -= 1
					chamber = true
		else:
			slide = move_toward(slide, 0.0, dt * 6.0)
	elif locked_back:
		slide = move_toward(slide, 1.0, dt * 40.0)
	else:
		if _slide_v > 0.0:
			slide += _slide_v * dt
			if slide >= 1.0:
				slide = 1.0
				_slide_v = -18.0
		elif slide > 0.0:
			if _slide_v == 0.0:
				if slide > 0.5:
					_close()
				_slide_v = -18.0
			slide = maxf(0.0, slide + _slide_v * dt)
			if slide <= 0.0:
				_slide_v = 0.0
	part(d["slide"]).position.z = slide * travel
