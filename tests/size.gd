extends Node3D
## Every size you can choose: your eyes, your hands on the ground, running with your own arms, doors and people around you,
## and no hand ever goes through a street, a wall or a roof.

var main: Node3D
var pl: Player
var w: City
var bad: int = 0
const DT: float = 1.0 / 90.0


func ok(yes: bool, what: String) -> void:
	print("PASS  " if yes else "FAIL  ", what)
	if not yes:
		bad += 1


func ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Hands in your own metres from your eyes: sideways, up, forwards.
func hands(l: Vector3, r: Vector3) -> void:
	var b: Basis = Basis(Vector3.UP, pl.cam.global_rotation.y)
	pl.hands[0].ctrl.global_position = pl.head_pos() + b * Vector3(l.x, l.y, -l.z) * Game.m
	pl.hands[1].ctrl.global_position = pl.head_pos() + b * Vector3(r.x, r.y, -r.z) * Game.m


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	Game.resize()
	Game.gear_saved = [{"k": "duffel", "s": "back"}]
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	w.crowd.on = false
	pl.scripted = true
	ok(absf(Game.m - 0.68) < 0.001 and Game.feel("size") == 2 and Game.feel("jump") == 2 and Game.feel("gravity") == 2 and Game.feel("speed") == 2, "a new game starts life-size, with his settings in the middle")
	for i: int in 5:
		Game.set_feel("size", i)
		pl.start_at(Vector3(-30, 0.75, -9.9), -PI * 0.5)
		hands(Vector3(-0.25, -0.35, 0.2), Vector3(0.25, -0.35, 0.2))
		await ticks(90)
		var high: float = (pl.head_pos().y - 0.08) / Game.m
		ok(high > 0.54 and high < 0.84, "size %d: your eyes are %.2f of your metres above the pavement, a door is %.2f high, a car %.1f long, somebody %.2f tall" % [i + 1, high, 1.62 / Game.m, 2.74 / Game.m, 1.10 * 1.03 / Game.m])
		# both hands down on the pavement at arm's length
		hands(Vector3(-0.22, -0.86, 0.12), Vector3(0.22, -0.86, 0.12))
		await ticks(20)
		ok(pl.hands[0].state == Hand.TOUCH and pl.hands[1].state == Hand.TOUCH, "size %d: your hands reach the ground" % (i + 1))
		var from: Vector3 = pl.head_pos()
		var fast: float = 0.0
		for k: int in 90 * 4:   # running: one hand after the other, a bit further than your feet would be
			var t: float = k * DT * 2.1
			var a: Array[Vector3] = []
			for h: int in 2:
				var u: float = fposmod(t + 0.5 * h, 1.0)
				var side: float = -0.20 if h == 0 else 0.20
				a.append(Vector3(side, -0.80 - 0.06 * sin(u / 0.45 * PI), lerpf(0.42, -0.32, u / 0.45)) if u < 0.45 else Vector3(side, -0.80 + 0.34 * sin((u - 0.45) / 0.55 * PI), lerpf(-0.32, 0.42, smoothstep(0.0, 1.0, (u - 0.45) / 0.55))))
			hands(a[0], a[1])
			await get_tree().physics_frame
			fast = maxf(fast, Vector2(pl.velocity.x, pl.velocity.z).length() / Game.m)
		var went: float = Vector2(pl.head_pos().x - from.x, pl.head_pos().z - from.z).length() / Game.m
		ok(went > 5.0 and fast < 7.6, "size %d: running takes you %.1f of your metres in 4 seconds (fastest %.1f a second)" % [i + 1, went, fast])
		# hands against the ground, walls and roofs all over the city
		var tried: int = 0
		var through: int = 0
		var h1: Hand = pl.hands[1]
		seed(i)
		for k: int in 6000:
			var at: Vector3 = Vector3(randf_range(-116, 107), randf_range(0.15, 0.6), randf_range(-105, 52))
			var to: Vector3 = at + Vector3(randf_range(-0.4, 0.4), -0.9, randf_range(-0.4, 0.4))
			if k % 2 == 1:
				var nav: Array = w.data["nav"][randi() % (w.data["nav"] as Array).size()]
				at = Vector3(float(nav[0]) - 0.35, randf_range(0.3, maxf(0.4, float(nav[4]))), randf_range(float(nav[1]), float(nav[3])))
				to = at + Vector3(0.8, randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
			if w.inside_solid(at) or not w.inside_solid(to) or not h1._wall(at, 0.05).is_empty():
				continue
			tried += 1
			var p: Vector3 = h1._sweep(at, to)[0]
			for q: int in 3:
				p = h1._sweep(p, to)[0]
			if w.inside_solid(p):
				through += 1
		ok(tried > 2000 and through == 0, "size %d: %d hands pressed into streets and walls, %d went through" % [i + 1, tried, through])
	# growing in a low place must not push you through anything
	Game.set_feel("size", 0)
	pl.start_at(Vector3(-20.6, -1.9, -6.8), 0.0)
	await ticks(60)
	var was: Vector3 = pl.head_pos()
	Game.set_feel("size", 4)
	await ticks(60)
	ok(pl.head_pos().distance_to(was) < 1.0 and not w.inside_solid(pl.head_pos()), "growing in the storm drain keeps you where you are")
	print("RESULT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit()
