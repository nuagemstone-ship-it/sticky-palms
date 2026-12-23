extends Node

func _ready() -> void:
	Flesh.prepare()
	var n: Vector3 = Vector3(0.3, 1, 0.1).normalized()
	var pl: Plane = Plane(n, n.dot(Vector3(0, 0.3, 0)))
	for r: int in 3:
		var t: int = Time.get_ticks_usec()
		var a: Array = Flesh.cut(Flesh.skin[1], pl, Color.WHITE, 0.0, 0.012)
		var t1: int = Time.get_ticks_usec()
		var b: Array = Flesh.cut(Flesh.bones[1], pl, Color.WHITE, 0.0035)
		var t2: int = Time.get_ticks_usec()
		var m: ArrayMesh = Flesh.build(Flesh.skin)
		var t3: int = Time.get_ticks_usec()
		var m2: ArrayMesh = Flesh.build(Flesh.bones)
		var t4: int = Time.get_ticks_usec()
		var h: Shape3D = Flesh.hull(a[0], Vector3.ZERO, 1.0)
		var t5: int = Time.get_ticks_usec()
		var x: BodyMesh = BodyMesh.new()
		x.open_up()
		var t6: int = Time.get_ticks_usec()
		print("SPEED skin %d  bones %d  build skin %d  build bones %d  hull %d  bodymesh %d us   (%d, %d corners)" % [t1 - t, t2 - t1, t3 - t2, t4 - t3, t5 - t4, t6 - t5, (Flesh.skin[1]["v"] as PackedVector3Array).size(), (Flesh.bones[1]["v"] as PackedVector3Array).size()])
		x.free()
	get_tree().quit()
