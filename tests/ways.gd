extends Node3D
## Can people get everywhere, and how long does it take to find a way?

func _ready() -> void:
	var w: Ways = Ways.new()
	add_child(w)
	var t0: int = Time.get_ticks_usec()
	var n: int = 0
	while not w.ready_yet() and Time.get_ticks_usec() - t0 < 15000000:
		n += 1
		await get_tree().physics_frame
	print("ready after ", n, " ticks, ", (Time.get_ticks_usec() - t0) / 1000, " ms; places: ", w.spots.size())
	seed(4)
	var worst: int = 0
	var sum: int = 0
	var lost: int = 0
	for i: int in 300:
		var a: Vector3 = w.spots[randi() % w.spots.size()]
		var b: Vector3 = w.spots[randi() % w.spots.size()]
		var u: int = Time.get_ticks_usec()
		var p: PackedVector3Array = w.way(a, b, i % 2 == 0)
		u = Time.get_ticks_usec() - u
		worst = maxi(worst, u)
		sum += u
		if p.is_empty() or p[-1].distance_to(b) > 0.6:
			lost += 1
			if lost < 6:
				print("no way from ", a, " to ", b, " ends ", p[-1] if not p.is_empty() else Vector3.ZERO)
	print("ways: average ", sum / 300, " us, worst ", worst, " us, lost ", lost)
	for i: int in 200:
		var a: Vector3 = w.somewhere(Vector3(-30, 0, -5), 10, 40)
		var u: int = Time.get_ticks_usec()
		w.way(Vector3(-30, 0, -8), a)
		sum += Time.get_ticks_usec() - u
	print("PASS" if lost < 6 else "FAIL", " people can get around   ", lost, " of 300 ways not found, ready: ", w.ready_yet())
	print("RESULT: ", "ALL PASSED" if lost < 6 else "SOMETHING FAILED")
	get_tree().quit()
