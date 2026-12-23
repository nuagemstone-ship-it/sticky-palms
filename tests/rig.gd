class_name Rig
extends Node3D
## Shared by tests and pictures: the real game with hands that a script moves.

var main: Main
var pl: Player
var eye: Camera3D            ## a second camera, to look at you from outside


func start(hz: int = 72) -> void:
	Game.saving = false
	Game.points = 0
	Game.unlocked = {}
	Game.free_all = true
	Game.hz = hz
	Engine.physics_ticks_per_second = hz
	Main.shots = true
	seed(7)
	main = Main.new()
	add_child(main)
	pl = Main.player
	pl.scripted = true
	pl.origin.global_transform = Transform3D.IDENTITY
	eye = Camera3D.new()
	eye.near = 0.03
	eye.far = 400.0
	eye.fov = 62.0
	add_child(eye)


func frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Head at p, looking along yaw / pitch (degrees). Hands relative to the head, in body directions.
func head(p: Vector3, yaw: float = 0.0, pitch: float = 0.0) -> void:
	pl.cam.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)), p)
	pl.body.global_position = p
	pl.yaw = deg_to_rad(yaw)
	pl.velocity = Vector3.ZERO


## Hand i to a place in the world, pointing along dir with the thumb side towards up.
func hand(i: int, at: Vector3, dir: Vector3 = Vector3.FORWARD, up: Vector3 = Vector3.UP) -> void:
	var b: Basis = Basis.looking_at(dir.normalized(), up)
	var p: Paw = pl.paws[i]
	p.point.global_transform = Transform3D(b, at)
	# the grip pose that belongs to it: -z runs along the handle, towards the thumb
	p.ctrl.global_transform = Transform3D(Basis(b.x, b.z, -b.y), at)
	if pl.frozen:
		p.pos = at
		p.state = Paw.FREE


func press(i: int, grip: bool, trigger: bool = false) -> void:
	var p: Paw = pl.paws[i]
	p.grip_edge = grip and not p.grip
	p.trigger_edge = trigger and not p.trigger
	p.grip = grip
	p.trigger = trigger
	p.fake = {"grip": 1.0 if grip else 0.0, "trigger": 1.0 if trigger else 0.0}


func give(i: int, id: String) -> Item:
	var it: Item = Item.make(id)
	main.yard.add_child(it)
	it.global_position = pl.paws[i].shown()
	it.visual.global_transform = it.global_transform
	press(i, true)
	it.take(pl.paws[i], "main")
	return it


func item(id: String) -> Item:
	for i: Item in Item.all:
		if i.id == id and i.stock:
			return i
	return null


func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://tests/raw")
	get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % n)
	print("saved ", n)
