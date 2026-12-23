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
