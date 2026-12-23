extends Node
## Compares the solid shape of each body part with its skin.


func _ready() -> void:
	var a: Array = (load("res://models/body.res") as Mesh).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var n: int = c.size() / v.size()
	for b: int in 15:
		var l: Array[float] = []
		var lo: Vector3 = Vector3.ONE * 9.0
		var hi: Vector3 = -lo
		var along: Array[float] = []
		var o: Vector3 = Dummy.rest_centre(b)
		var dir: Vector3 = BodyMesh.dir(-1 if b in [3, 4, 5] else 1)
		for i: int in v.size():
			if int(c[i * n] + 0.5) == b:
				var r: Vector3 = v[i] - o
				lo = lo.min(r)
				hi = hi.max(r)
				along.append(r.dot(dir))
				l.append((r - dir * r.dot(dir)).length())
		if l.is_empty():
			continue
		l.sort()
		along.sort()
		print(b, "  box ", lo.snappedf(0.001), " .. ", hi.snappedf(0.001), "   round the axis: middle %.3f  90%% %.3f  most %.3f   along %.3f..%.3f" % [l[l.size() / 2], l[int(l.size() * 0.9)], l[-1], along[0], along[-1]])
	get_tree().quit()
