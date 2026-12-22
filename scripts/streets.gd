class_name Streets
extends RefCounted
## The way from one place to another along the streets, for the map on your wrist.

var _ax: Array = []
var _sz: Array = []
var _net: AStar2D = AStar2D.new()


func _init(ax: Array, sz: Array) -> void:
	_ax = ax
	_sz = sz
	for i: int in ax.size():
		for j: int in sz.size():
			_net.add_point(i * 10 + j, Vector2(float(ax[i]), float(sz[j])))
	for i: int in ax.size():
		for j: int in sz.size():
			if i > 0:
				_net.connect_points(i * 10 + j, i * 10 + j - 10)
			if j > 0:
				_net.connect_points(i * 10 + j, i * 10 + j - 1)


## The closest spot on a street, and the two crossings on either side of it.
func _onto(p: Vector2) -> Array:
	var best: Array = []
	var d: float = INF
	for i: int in _ax.size():
		var q: Vector2 = Vector2(float(_ax[i]), clampf(p.y, float(_sz[0]), float(_sz[-1])))
		if q.distance_to(p) < d:
			d = q.distance_to(p)
			var j: int = 0
			while j < _sz.size() - 2 and q.y > float(_sz[j + 1]):
				j += 1
			best = [q, i * 10 + j, i * 10 + j + 1]
	for j: int in _sz.size():
		var q: Vector2 = Vector2(clampf(p.x, float(_ax[0]), float(_ax[-1])), float(_sz[j]))
		if q.distance_to(p) < d:
			d = q.distance_to(p)
			var i: int = 0
			while i < _ax.size() - 2 and q.x > float(_ax[i + 1]):
				i += 1
			best = [q, i * 10 + j, i * 10 + j + 10]
	return best


## From a to b, corner by corner.
func way(a: Vector3, b: Vector3) -> PackedVector2Array:
	var p: Vector2 = Vector2(a.x, a.z)
	var q: Vector2 = Vector2(b.x, b.z)
	if p.distance_to(q) < 16.0:
		return PackedVector2Array([p, q])
	var u: Array = _onto(p)
	var v: Array = _onto(q)
	var best: PackedVector2Array = PackedVector2Array()
	var least: float = INF
	if u[1] == v[1] and u[2] == v[2]:   # the same piece of street
		best = PackedVector2Array([p, u[0], v[0], q])
	else:
		for s: int in [u[1], u[2]]:
			for e: int in [v[1], v[2]]:
				var mid: PackedVector2Array = _net.get_point_path(s, e)
				var path: PackedVector2Array = PackedVector2Array([p, u[0]])
				path.append_array(mid)
				path.append(v[0])
				path.append(q)
				if long(path) < least:
					least = long(path)
					best = path
	var out: PackedVector2Array = PackedVector2Array()   # no double points and nothing in the middle of a straight line
	for c: Vector2 in best:
		if not out.is_empty() and out[-1].distance_to(c) < 0.5:
			continue
		if out.size() > 1 and absf((out[-1] - out[-2]).normalized().cross((c - out[-1]).normalized())) < 0.01 and (out[-1] - out[-2]).dot(c - out[-1]) > 0.0:
			out[-1] = c
		else:
			out.append(c)
	return out


static func long(p: PackedVector2Array) -> float:
	var d: float = 0.0
	for i: int in p.size() - 1:
		d += p[i].distance_to(p[i + 1])
	return d
