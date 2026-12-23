extends Rig
## Pictures of the real game. SHOT=a,b,c

func _ready() -> void:
	start()
	pl.frozen = true
	await frames(3)
	for n: String in OS.get_environment("SHOT").split(","):
		await call(n)
	get_tree().quit()


func from(at: Vector3, to: Vector3, fov: float = 62.0) -> void:
	eye.current = true
	eye.fov = fov
	eye.look_at_from_position(at, to)


func start_view() -> void:
	head(Vector3(0, 1.5, 15.5), 0, -7)
	hand(0, Vector3(-0.35, 1.0, 15.1))
	hand(1, Vector3(0.35, 1.0, 15.1))
	pl.cam.current = true
	pl.cam.fov = 80
	await frames(40)
	await snap("start_view")


func above() -> void:
	from(Vector3(20, 24, 34), Vector3(-2, 2, -8), 60)
	await frames(6)
	await snap("above")


func arsenal() -> void:
	from(Vector3(-3.0, 2.6, 13.4), Vector3(-0.4, 0, 8.0), 62)
	await frames(4)
	await snap("arsenal")


func tower() -> void:
	from(Vector3(9, 27.2, -14.5), Vector3(-2.0, 22.6, -25), 66)
	await frames(30)
	await snap("tower")


func tower_low() -> void:
	from(Vector3(7, 1.2, -4), Vector3(-1, 11, -26), 74)
	await frames(4)
	await snap("tower_low")


func machines() -> void:
	from(Vector3(9.5, 4.6, 8), Vector3(22, 1.0, -6), 66)
	await frames(4)
	await snap("machines")


func west() -> void:
	from(Vector3(-8, 5.0, 17.5), Vector3(-23, 0.6, -4), 66)
	await frames(4)
	await snap("west")


## You from outside, holding things.
func _me(yaw: float = 0.0) -> void:
	head(Vector3(0, 0.62, 12.6), yaw, -4)
	pl._fade.visible = false
	pl._fade_a = 0.0


func hold_pistol() -> void:
	_me()
	var h: Vector3 = Vector3(0.06, 0.50, 12.20)
	hand(1, h, Vector3(0.0, 0.0, -1))
	hand(0, h + Vector3(-0.04, -0.04, 0.02), Vector3(0.12, 0.0, -1))
	await frames(2)
	var g: Gun = give(1, "pistol")
	await frames(20)
	pl.paws[0].grip = true
	g.take(pl.paws[0], "fore")
	press(0, true)
	await frames(16)
	from(Vector3(-0.62, 0.72, 11.75), Vector3(0.0, 0.46, 12.32), 50)
	await frames(6)
	await snap("hold_pistol")
	pl.cam.current = true
	await frames(3)
	await snap("hold_pistol_eyes")
	pl.paws[0].empty()
	pl.paws[1].empty()
	g.queue_free()
	press(0, false)
	press(1, false)


func hold_rifle() -> void:
	_me()
	hand(1, Vector3(0.10, 0.47, 12.36), Vector3(-0.05, 0.0, -1))
	hand(0, Vector3(0.05, 0.50, 12.06), Vector3(0.10, 0.0, -1), Vector3(-0.8, 0.5, 0))
	await frames(2)
	var g: Gun = give(1, "rifle")
	await frames(20)
	press(0, true)
	g.take(pl.paws[0], "fore")
	await frames(16)
	from(Vector3(-0.85, 0.80, 11.62), Vector3(0.02, 0.46, 12.20), 50)
	await frames(6)
	await snap("hold_rifle")
	pl.paws[0].empty()
	pl.paws[1].empty()
	g.queue_free()
	press(0, false)
	press(1, false)


func hold_sword() -> void:
	_me()
	hand(1, Vector3(0.24, 0.46, 12.22), Vector3(-0.2, -0.25, -1), Vector3(0, 1, -0.4))
	hand(0, Vector3(-0.28, 0.30, 12.35), Vector3(0.0, -0.3, -1), Vector3(0.6, 1, 0))
	await frames(2)
	var g: Item = give(1, "sword")
	await frames(24)
	from(Vector3(-0.75, 0.75, 11.45), Vector3(0.02, 0.62, 12.32), 52)
	await frames(6)
	await snap("hold_sword")
	pl.paws[1].empty()
	g.queue_free()
	press(1, false)


func hands() -> void:
	_me()
	hand(1, Vector3(0.20, 0.42, 12.20), Vector3(0, 0.1, -1), Vector3(-0.8, 0.6, 0))
	hand(0, Vector3(-0.20, 0.42, 12.20), Vector3(0, 0.1, -1), Vector3(0.8, 0.6, 0))
	pl.cam.current = true
	pl.cam.fov = 80
	head(Vector3(0, 0.62, 12.6), 0, -28)
	hand(1, Vector3(0.20, 0.38, 12.20), Vector3(0, 0.1, -1), Vector3(-0.8, 0.6, 0))
	hand(0, Vector3(-0.20, 0.38, 12.20), Vector3(0, 0.1, -1), Vector3(0.8, 0.6, 0))
	await frames(20)
	await snap("hands")


func dbg() -> void:
	_me()
	hand(1, Vector3(0.20, 0.38, 12.20), Vector3(0, 0.1, -1), Vector3(-0.8, 0.6, 0))
	await frames(5)
	print("cam ", pl.cam.global_position, " origin ", pl.origin.global_position, " paw ", pl.paws[1].shown(), " target ", pl.paws[1].target(), " ctrl ", pl.paws[1].ctrl.global_position, " chest bone ", pl.look.get_bone(1).origin, " neck ", pl.look.get_bone(1) * Vector3(0, 0.41, 0), " hand ", pl.look.get_bone(8) * BodyMesh.on_arm(1, 0.59))
	print(pl.look.custom_aabb, pl.look.visible, " ", pl.look.is_visible_in_tree())


func rip() -> void:
	main.yard.clear()
	_me()
	var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.22, 11.98)), Dummy.LIMP)
	main.yard.add_child(d)
	hand(0, Vector3(-0.36, 0.40, 12.10), Vector3(0.3, 0, -1))
	hand(1, Vector3(0.36, 0.40, 12.10), Vector3(-0.3, 0, -1))
	await frames(3)
	for i: int in 2:
		var b: int = 8 if i == 0 else 5
		pl.paws[i].hold = Hold.make(d, b, d.parts[b].global_position, pl.paws[i].fist, pl.paws[i])
		pl.paws[i].hold.at = Vector3.ZERO
		pl.paws[i].hold.repin()
		press(i, true)
	await frames(20)
	for k: int in 40:
		var x: float = 0.36 + 0.34 * k / 40.0
		hand(0, Vector3(-x, 0.46, 12.10), Vector3(0.3, 0, -1))
		hand(1, Vector3(x, 0.46, 12.10), Vector3(-0.3, 0, -1))
		await frames(1)
	from(Vector3(-0.35, 1.0, 11.0), Vector3(0.0, 0.36, 12.1), 58)
	await frames(2)
	await snap("rip1")
	for k: int in 40:
		var x: float = 0.70 + 0.22 * k / 40.0
		hand(0, Vector3(-x, 0.46, 12.10), Vector3(0.3, 0, -1))
		hand(1, Vector3(x, 0.46, 12.10), Vector3(-0.3, 0, -1))
		await frames(1)
		if d.state.has(Dummy.OFF):
			break
	await frames(5)
	await snap("rip2")
	for i: int in 2:
		pl.paws[i].empty()
		press(i, false)


func shotgun() -> void:
	main.yard.clear()
	_me()
	var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, PI * 0.94), Vector3(0.0, 0.02, 11.0)), Dummy.STAND)
	main.yard.add_child(d)
	hand(1, Vector3(0.12, 0.44, 12.40), Vector3(-0.05, -0.03, -1))
	hand(0, Vector3(0.08, 0.46, 12.05), Vector3(0.1, 0, -1), Vector3(-0.8, 0.5, 0))
	await frames(30)
	var g: Gun = give(1, "shotgun") as Gun
	await frames(10)
	press(0, true)
	g.take(pl.paws[0], "fore")
	await frames(14)
	from(Vector3(-1.25, 0.95, 11.9), Vector3(0.05, 0.36, 11.55), 58)
	await frames(2)
	press(1, true, true)
	g.use(pl.paws[1], true)
	await frames(2)
	await snap("shotgun")
	await frames(30)
	from(Vector3(-0.35, 0.75, 11.95), Vector3(0.0, 0.25, 11.0), 48)
	await frames(2)
	await snap("shotgun_after")
	pl.paws[0].empty()
	pl.paws[1].empty()
	g.queue_free()
	press(0, false)
	press(1, false)


func sword_cut() -> void:
	main.yard.clear()
	_me()
	var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, PI * 0.95), Vector3(0.0, 0.02, 11.6)), Dummy.STAND)
	main.yard.add_child(d)
	await frames(40)
	var n: Vector3 = Vector3(0.45, 1, 0.12).normalized()
	d.slice(Plane(n, n.dot(d.parts[1].global_position + Vector3(0, 0.01, 0))), [1])
	from(Vector3(-0.55, 0.95, 12.7), Vector3(0.0, 0.26, 11.6), 48)
	await frames(26)
	await snap("sword_cut")
	Game.set_xray(true)
	await frames(3)
	await snap("sword_cut_xray")
	Game.set_xray(false)


func wrist() -> void:
	main.yard.clear()
	main.yard.spawn(1, Vector3(0.0, 0.03, 11.2))
	head(Vector3(0, 0.62, 12.6), 0, -16)
	hand(0, Vector3(-0.10, 0.44, 12.22), Vector3(0.75, 0.1, -1), Vector3(0, 1, 0.3))
	hand(1, Vector3(0.16, 0.50, 12.36), Vector3(-0.75, -0.12, -0.6), Vector3(0, 1, 0))
	pl.cam.current = true
	pl.cam.fov = 70
	Game.set_xray(true)
	await frames(40)
	await snap("wrist")
	Game.set_xray(false)


func press_shot() -> void:
	main.yard.clear()
	from(Vector3(15.2, 1.9, -4.4), Vector3(19.0, 1.4, -8.0), 58)
	main.yard.machines._dummy(Vector3(19.0, 0.42, -8.0), Dummy.LIMP)
	main.yard.machines._press_to = 1.0
	await frames(40)
	await snap("press")
	main.yard.machines._press_to = 0.0


func rig_shot() -> void:
	main.yard.clear()
	from(Vector3(17.4, 1.5, 4.9), Vector3(19.0, 0.85, 2.0), 52)
	await main.yard.machines._rig_load()
	await frames(40)
	for i: int in 46:
		main.yard.machines.rig_lever.value = 1.0
		await frames(1)
	await snap("rig")
	main.yard.machines.rig_lever.value = 0.0


func cannon_shot() -> void:
	main.yard.clear()
	from(Vector3(-21.2, 2.2, 17.6), Vector3(-26.0, 1.6, 9.5), 60)
	main.yard.machines._cannon_load()
	await frames(10)
	main.yard.machines._cannon_fire()
	await frames(6)
	await snap("cannon")


func ball_shot() -> void:
	main.yard.clear()
	from(Vector3(16.2, 2.2, -18.2), Vector3(22.0, 2.6, -24.0), 66)
	for i: int in 3:
		main.yard.machines._dummy(Vector3(21.2 + i * 0.95, 0.05, -24.6), Dummy.STAND, PI)
	main.yard.machines._pull = 1.0
	await frames(200)
	main.yard.machines._pull = 0.0
	await frames(96)
	await snap("ball")


func cart_shot() -> void:
	main.yard.clear()
	var m: Machines = main.yard.machines
	from(Vector3(-11.6, 1.7, -7.6), Vector3(-15.4, 0.8, -12.4), 62)
	m._cart_load()
	await frames(20)
	m._cart_on = true
	while m._cart_on:
		await frames(1)
	await frames(7)
	await snap("cart")


func reload() -> void:
	main.yard.clear()
	_me()
	hand(1, Vector3(0.10, 0.50, 12.20), Vector3(-0.35, 0.05, -1))
	hand(0, Vector3(-0.02, 0.36, 12.18), Vector3(-0.35, 0.35, -1))
	await frames(2)
	var g: Gun = give(1, "pistol") as Gun
	await frames(16)
	g._drop_mag()
	g.chamber = false
	g.locked_back = true
	press(0, true)
	var m: Item = Item.make("mag_pistol")
	main.yard.add_child(m)
	m.global_transform = Transform3D(pl.paws[0].aim(), pl.paws[0].shown())
	m.take(pl.paws[0], "main")
	await frames(18)
	from(Vector3(-0.42, 0.56, 11.85), Vector3(0.03, 0.46, 12.2), 40)
	await frames(3)
	await snap("reload1")
	pl.paws[0].empty()
	pl.paws[1].empty()
	g.queue_free()
	m.queue_free()
	for i: int in 2:
		press(i, false)
	# the pump, pulled back
	hand(1, Vector3(0.12, 0.44, 12.40), Vector3(-0.3, 0.0, -1))
	hand(0, Vector3(0.02, 0.46, 12.08), Vector3(0.0, 0, -1), Vector3(-0.8, 0.5, 0))
	await frames(3)
	var s: Gun = give(1, "shotgun") as Gun
	await frames(10)
	press(0, true)
	s.take(pl.paws[0], "fore")
	await frames(12)
	press(1, true, true)
	s.use(pl.paws[1], true)
	await frames(26)
	press(1, true, false)
	for i: int in 9:
		hand(0, Vector3(0.02, 0.46, 12.08) + Vector3(0.028, 0, 0.0955) * float(i + 1) / 9.0, Vector3(0.0, 0, -1), Vector3(-0.8, 0.5, 0))
		await frames(1)
	from(Vector3(-0.75, 0.70, 11.75), Vector3(0.05, 0.44, 12.2), 46)
	await frames(2)
	await snap("reload2")
	pl.paws[0].empty()
	pl.paws[1].empty()
	s.queue_free()
	for i: int in 2:
		press(i, false)
	# the revolver, open
	hand(1, Vector3(0.10, 0.50, 12.20), Vector3(-0.35, 0.05, -1))
	hand(0, Vector3(-0.06, 0.52, 12.26), Vector3(-0.35, 0.0, -1))
	await frames(3)
	var r: Gun = give(1, "revolver") as Gun
	await frames(10)
	r.mag = 0
	r._flip()
	press(0, true)
	m = Item.make("mag_revolver")
	main.yard.add_child(m)
	m.global_transform = Transform3D(pl.paws[0].aim(), pl.paws[0].shown())
	m.take(pl.paws[0], "main")
	await frames(14)
	from(Vector3(-0.42, 0.62, 11.88), Vector3(0.0, 0.52, 12.2), 40)
	await frames(2)
	await snap("reload3")
	pl.paws[0].empty()
	pl.paws[1].empty()
	r.queue_free()
	m.queue_free()
	for i: int in 2:
		press(i, false)


func roof() -> void:
	main.yard.clear()
	main.yard.roof_dummy()
	main.yard.roof_dummy()
	main.yard.lift.position.y = 24.17
	head(Vector3(-2.6, 24.8, -24.6), -32, -22)
	hand(0, Vector3(-2.7, 24.55, -25.05), Vector3(0.4, 0, -1))
	hand(1, Vector3(-2.25, 24.55, -25.0), Vector3(0.6, 0, -1))
	from(Vector3(4.8, 27.0, -20.2), Vector3(-1.6, 23.0, -25), 66)
	await frames(50)
	await snap("roof")
	head(Vector3(0.0, 24.85, -21.6), 180, -42)
	pl.cam.global_transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-52)), Vector3(0.0, 24.85, -20.4))
	pl.cam.current = true
	pl.cam.fov = 86
	hand(0, Vector3(0.3, 24.5, -20.05), Vector3(0, -0.3, 1))
	hand(1, Vector3(-0.3, 24.5, -20.05), Vector3(0, -0.3, 1))
	pl.yaw = PI
	await frames(4)
	await snap("roof_down")


func desk() -> void:
	from(Vector3(-0.9, 1.35, 4.6), Vector3(0.0, 0.55, 2.2), 60)
	main.yard.clear()
	main.yard.spawn(4)
	await frames(60)
	await snap("desk")
	from(Vector3(-8.9, 1.35, 7.6), Vector3(-10.6, 1.25, 6.6), 74)
	await frames(3)
	await snap("settings")


## Through your eyes: every gun held up to look down its sights.
func sights() -> void:
	main.yard.clear()
	_me()
	for id: String in ["pistol", "revolver", "smg", "shotgun", "rifle", "launcher"]:
		var up: float = {"pistol": 0.092, "revolver": 0.112, "smg": 0.114, "shotgun": 0.092, "rifle": 0.140, "launcher": 0.125}[id]
		head(Vector3(0, 0.62, 12.6), 0, 0)
		var far: float = 0.42 if id in ["pistol", "revolver"] else 0.30
		hand(1, Vector3(0.0, 0.62 - up, 12.6 - far), Vector3(0, 0, -1))
		await frames(2)
		var g: Gun = give(1, id) as Gun
		await frames(14)
		var f: Vector3 = g.d["fore"]
		hand(0, Vector3(0.0, 0.62 - up, 12.6 - far) + f + Vector3(-0.01, 0, 0), Vector3(0.1, 0, -1), Vector3(-0.8, 0.5, 0) if not g.d.has("steady") else Vector3.UP)
		press(0, true)
		g.take(pl.paws[0], "fore")
		await frames(12)
		pl.cam.current = true
		pl.cam.fov = 60
		await frames(2)
		await snap("eye_" + id)
		pl.paws[0].empty()
		pl.paws[1].empty()
		g.queue_free()
		press(0, false)
		press(1, false)


func torn() -> void:
	main.yard.clear()
	var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, PI * 0.9), Vector3(0.0, 0.02, 12.0)), Dummy.STAND)
	main.yard.add_child(d)
	await frames(50)
	d.tear(6)
	d.tear(4)
	await frames(50)
	from(Vector3(0.36, 0.62, 12.62), Vector3(0.10, 0.34, 12.0), 34)
	await frames(2)
	await snap("torn1")
	var p: Vector3 = d.parts[6].global_position
	from(p + Vector3(0.25, 0.34, 0.42), p + Vector3(0.0, 0.0, 0), 34)
	await frames(2)
	await snap("torn2")
	main.yard.clear()
	d = Dummy.make(Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 0.02, 12.0)), Dummy.STAND)
	main.yard.add_child(d)
	await frames(50)
	for i: int in 3:
		var at: Vector3 = d.parts[1].global_position + Vector3([-0.06, 0.05, 0.0][i], [0.05, 0.02, -0.05][i], -0.3)
		var h: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 0, 1), 2))
		var o: Vector3 = Shots._exit(main.get_world_3d().direct_space_state, h["collider"], h["position"], Vector3(0, 0, 1), 0.5)
		d.shot(int((h["collider"] as Object).get_meta(&"part")), h["position"], Vector3(0, 0, 1), 1.0, 0.0088, 0.48, o)
		await frames(3)
	d.ko = 0.0
	await frames(20)
	from(Vector3(-0.30, 0.55, 11.2), Vector3(0.0, 0.32, 12.0), 30)
	await frames(2)
	await snap("in")
	from(Vector3(0.30, 0.55, 12.8), Vector3(0.0, 0.32, 12.0), 30)
	await frames(2)
	await snap("out")
	main.yard.clear()
	d = Dummy.make(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.02, 12.0)), Dummy.STAND)
	main.yard.add_child(d)
	await frames(40)
	for i: int in 9:
		var at: Vector3 = d.parts[1].global_position + Vector3(sin(i * 2.4) * 0.03 + 0.03, cos(i * 2.4) * 0.03 + 0.02, 0.3)
		var h: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 0, -1), 2))
		d.shot(1, h["position"], Vector3(0, 0, -1), 0.2, 0.0062, 0.42)
	for i: int in 4:
		var at: Vector3 = d.parts[2].global_position + Vector3(sin(i * 2.4) * 0.012 - 0.05, cos(i * 2.4) * 0.012 + 0.05, 0.4)
		var h: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 0, -1), 2))
		d.shot(2, h["position"], Vector3(0, 0, -1), 0.2, 0.0062, 0.42)
	from(Vector3(-0.20, 0.62, 12.8), Vector3(0.0, 0.42, 12.0), 34)
	await frames(8)
	await snap("open")


func wound() -> void:
	main.yard.clear()
	var l: Array[Dummy] = []
	for i: int in 3:
		var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, PI), Vector3(-1.1 + i * 1.1, 0.02, 12.0)), Dummy.STAND)
		main.yard.add_child(d)
		l.append(d)
	await frames(60)
	for i: int in 3:
		var b: int = [1, 2, 3][i]
		var spot: Vector3 = l[i].parts[b].global_transform * [Vector3(-0.04, -0.03, -0.1), Vector3(0.06, 0.05, -0.13), Vector3(0, 0, -0.05)][i]
		l[i].shot(b, spot, Vector3(0, 0, -1), 1.5, 0.007, 0.14)
	l[2].tear(4)
	from(Vector3(0, 0.75, 14.2), Vector3(0, 0.3, 12), 46)
	await frames(50)
	await snap("wound1")
	await frames(230)
	await snap("wound2")


func controls() -> void:
	from(Vector3(0, 1.0, 15.0), Vector3(-5.6, 1.1, 12.9), 40)
	await frames(6)
	await snap("controls")
	from(Vector3(0, 0.9, 15.0), Vector3(-3.0, 0.8, 8.0), 90)
	await frames(6)
	await snap("start_left")


func organs() -> void:
	main.yard.clear()
	var x: float = -0.36
	for id: String in ["organ_brain", "organ_heart", "organ_lung_l", "organ_lung_r", "organ_stomach"]:
		var i: Item = Item.make(id)
		main.yard.add_child(i)
		i.freeze = true
		i.global_position = Vector3(x, 0.10, 12.0)
		x += 0.18
	from(Vector3(0.0, 0.26, 12.62), Vector3(0.0, 0.09, 12.0), 46)
	await frames(6)
	await snap("organs")
	for i: Item in Item.all.duplicate():
		if i.id.begins_with("organ_"):
			i.queue_free()
	# a cut through the waist and one through the chest
	var d: Dummy = Dummy.make(Transform3D(Basis(Vector3.UP, PI * 0.95), Vector3(0.0, 0.02, 12.0)), Dummy.STAND)
	main.yard.add_child(d)
	await frames(50)
	var n: Vector3 = Vector3(0.35, 1.0, 0.0).normalized()
	d.slice(Plane(n, n.dot(d.parts[1].global_position + Vector3(0, -0.02, 0))), [1])
	await frames(26)
	from(Vector3(0.25, 0.85, 13.0), Vector3(0.0, 0.22, 12.0), 50)
	await frames(3)
	await snap("half1")
	await frames(60)
	await snap("half2")


## Every blade and tool in the hand, seen from the side.
func tools() -> void:
	main.yard.clear()
	_me()
	for id: String in ["knife", "machete", "sword", "axe", "bat", "crowbar", "hammer", "pan", "grenade", "charge", "thruster", "balloon", "nailgun", "force", "organ_brain", "organ_heart"]:
		_me()
		hand(1, Vector3(0.16, 0.46, 12.20), Vector3(-0.15, 0.15, -1), Vector3(0, 1, 0))
		hand(0, Vector3(-0.35, 0.10, 12.45), Vector3(0, -0.6, -1))
		await frames(2)
		var g: Item = give(1, id)
		await frames(18)
		from(Vector3(-0.42, 0.66, 11.72), Vector3(0.14, 0.50, 12.12), 44)
		await frames(3)
		await snap("tool_" + id)
		pl.paws[1].empty()
		if is_instance_valid(g):
			g.queue_free()
		press(1, false)
		await frames(2)


func skyline() -> void:
	from(Vector3(-4, 25.6, -15.0), Vector3(-60, 6, 30), 74)
	await frames(6)
	await snap("sky1")
	from(Vector3(-20, 24, 24.0), Vector3(-2, 6, -16), 74)
	await frames(6)
	await snap("sky2")
