class_name Flesh
extends RefCounted
## The body as lists of triangles, one list for every body part, so a blade can really cut it.
## A list ("chunk") is a Dictionary: v places, n normals, c colours, u (flesh?, rim), s outline normals, w bones, m middle.

static var skin: Array = []        ## the untouched body: nine chunks
static var bones: Array = []       ## the untouched skeleton
static var organs: Array = []      ## brain, heart, left lung, right lung, stomach
static var skin_mesh: ArrayMesh
static var bone_mesh: ArrayMesh


static func prepare() -> void:
	if skin_mesh != null:
		return
	skin_mesh = load("res://models/body.res")
	bone_mesh = load("res://models/skeleton.res")
	skin = _chunks(skin_mesh)
	bones = _chunks(bone_mesh)
	var o: Array = _chunks(load("res://models/organs.res"))
	organs = [null, null, null, null, null]
	for c: Variant in o:
		if c == null or (c["v"] as PackedVector3Array).is_empty():
			continue
		var w: PackedFloat32Array = c["w"]
		var a: int = 0
		var n: int = (c["v"] as PackedVector3Array).size()
		for i: int in range(0, n + 3, 3):
			if i >= n or w[i * 4 + 3] != w[a * 4 + 3]:
				var one: Dictionary = empty()
				_copy(c, one, a, i)
				organs[int(w[a * 4 + 3])] = one
				a = i
	for k: Dictionary in skin + bones:
		k["sh"] = _shells(k)


## Every closed piece of a chunk: [first corner, last, middle, half size]. A cut can pass whole pieces by.
static func _shells(k: Dictionary) -> Array:
	var v: PackedVector3Array = k["v"]
	var w: PackedFloat32Array = k["w"]
	var out: Array = []
	var a: int = 0
	for i: int in range(0, v.size() + 3, 3):
		if i >= v.size() or w[i * 4 + 3] != w[a * 4 + 3]:
			var lo: Vector3 = v[a]
			var hi: Vector3 = v[a]
			for j: int in range(a, i):
				lo = lo.min(v[j])
				hi = hi.max(v[j])
			out.append([a, i, (lo + hi) * 0.5, (hi - lo) * 0.5])
			a = i
	return out


static func part_of(bone: int) -> int:
	return bone if bone < 9 else (5 if bone < 12 else 8)


static func _chunks(m: ArrayMesh) -> Array:
	var a: Array = m.surface_get_arrays(0)
	var w: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var from: PackedInt32Array = PackedInt32Array()
	var to: PackedInt32Array = PackedInt32Array()
	from.resize(9)
	to.resize(9)
	from.fill(-1)
	for i: int in range(0, n, 3):
		var p: int = part_of(int(w[i * 4]))
		if from[p] < 0:
			from[p] = i
		to[p] = i + 3
	var out: Array = []
	for p: int in 9:
		if from[p] < 0:
			out.append(null)
			continue
		var x: int = from[p]
		var y: int = to[p]
		out.append({"v": (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).slice(x, y), "n": (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).slice(x, y),
			"c": (a[Mesh.ARRAY_COLOR] as PackedColorArray).slice(x, y), "u": (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).slice(x, y),
			"s": (a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).slice(x * 3, y * 3), "w": w.slice(x * 4, y * 4), "m": (a[Mesh.ARRAY_CUSTOM2] as PackedFloat32Array).slice(x * 3, y * 3)})
	return out


static func empty() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "s": PackedFloat32Array(), "w": PackedFloat32Array(), "m": PackedFloat32Array()}


## Puts chunks together again. Null chunks are parts that are gone.
static func build(chunks: Array) -> ArrayMesh:
	var all: Dictionary = empty()
	var v: PackedVector3Array = all["v"]
	var n: PackedVector3Array = all["n"]
	var c: PackedColorArray = all["c"]
	var u: PackedVector2Array = all["u"]
	var s: PackedFloat32Array = all["s"]
	var w: PackedFloat32Array = all["w"]
	var m: PackedFloat32Array = all["m"]
	for k: Variant in chunks:
		if k == null:
			continue
		v.append_array(k["v"])
		n.append_array(k["n"])
		c.append_array(k["c"])
		u.append_array(k["u"])
		s.append_array(k["s"])
		w.append_array(k["w"])
		m.append_array(k["m"])
	var mesh: ArrayMesh = ArrayMesh.new()
	if v.is_empty():
		return mesh
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_CUSTOM0] = s
	a[Mesh.ARRAY_CUSTOM1] = w
	a[Mesh.ARRAY_CUSTOM2] = m
	var fmt: int = (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)
	return mesh


## How far every corner is from a plane, all at once: the x of each entry.
static func distances(k: Dictionary, plane: Plane) -> PackedVector3Array:
	var n: Vector3 = plane.normal
	return Transform3D(Basis(Vector3(n.x, 0, 0), Vector3(n.y, 0, 0), Vector3(n.z, 0, 0)), Vector3(-plane.d, 0, 0)) * (k["v"] as PackedVector3Array)


static func _copy(k: Dictionary, o: Dictionary, a: int, b: int) -> void:
	# through typed variables: "x as PackedArray" would only fill a copy
	var v: PackedVector3Array = o["v"]
	var n: PackedVector3Array = o["n"]
	var c: PackedColorArray = o["c"]
	var u: PackedVector2Array = o["u"]
	var s: PackedFloat32Array = o["s"]
	var w: PackedFloat32Array = o["w"]
	var m: PackedFloat32Array = o["m"]
	v.append_array((k["v"] as PackedVector3Array).slice(a, b))
	n.append_array((k["n"] as PackedVector3Array).slice(a, b))
	c.append_array((k["c"] as PackedColorArray).slice(a, b))
	u.append_array((k["u"] as PackedVector2Array).slice(a, b))
	s.append_array((k["s"] as PackedFloat32Array).slice(a * 3, b * 3))
	w.append_array((k["w"] as PackedFloat32Array).slice(a * 4, b * 4))
	m.append_array((k["m"] as PackedFloat32Array).slice(a * 3, b * 3))


## Cuts one chunk along a plane (in the rest pose). Returns [the side the plane looks away from, the side it looks at],
## or an empty list if the plane only grazes it (thinner than `thin`).
## Both sides get a closed end. out: how far the end sticks out (bones a little, so you see them in the cut).
static func cut(k: Dictionary, plane: Plane, end: Color, out: float, thin: float = 0.0) -> Array:
	var far: PackedVector3Array = distances(k, plane)
	var res: Array = [empty(), empty()]
	var edges: Array = [{}, {}]
	var w: PackedFloat32Array = k["w"]
	var least: float = INF
	var most: float = -INF
	for sh: Array in k.get("sh", [[0, far.size(), Vector3.ZERO, Vector3.INF]]):
		var from: int = sh[0]
		var to: int = sh[1]
		var r: float = plane.normal.abs().dot(sh[3]) if sh[3] != Vector3.INF else INF
		if r != INF:
			var d: float = plane.distance_to(sh[2])
			if absf(d) > r + absf(out) + 0.001:      # all of it on one side
				_copy(k, res[1 if d > 0.0 else 0], from, to)
				least = minf(least, d)
				most = maxf(most, d)
				continue
		var run0: int = -1
		var run1: int = -1
		for i: int in range(from, to, 3):
			var a: float = far[i].x
			var b: float = far[i + 1].x
			var c: float = far[i + 2].x
			var lo: float = minf(a, minf(b, c))
			var hi: float = maxf(a, maxf(b, c))
			if lo < least:
				least = lo
			if hi > most:
				most = hi
			# below
			if hi <= out:
				if run0 < 0:
					run0 = i
			else:
				if run0 >= 0:
					_copy(k, res[0], run0, i)
					run0 = -1
				if lo < out:
					_split(k, res[0], edges[0], i, out - a, out - b, out - c, int(w[i * 4 + 3]))
			# above
			if lo >= -out:
				if run1 < 0:
					run1 = i
			else:
				if run1 >= 0:
					_copy(k, res[1], run1, i)
					run1 = -1
				if hi > -out:
					_split(k, res[1], edges[1], i, a + out, b + out, c + out, int(w[i * 4 + 3]))
		if run0 >= 0:
			_copy(k, res[0], run0, to)
		if run1 >= 0:
			_copy(k, res[1], run1, to)
	if thin > 0.0 and (-least < thin or most < thin):
		return []
	for s: int in 2:
		_close(k, res[s], edges[s], plane.normal * (1.0 if s == 0 else -1.0), end)
		if (res[s]["v"] as PackedVector3Array).is_empty():
			res[s] = null
	res.append(clampf(-least / maxf(most - least, 0.001), 0.08, 0.92))
	return res


## A triangle that crosses the cut: keep the corners on our side (distance >= 0), add new ones on the edge.
static func _split(k: Dictionary, o: Dictionary, edges: Dictionary, i: int, d0: float, d1: float, d2: float, shell: int) -> void:
	var d: Array[float] = [d0, d1, d2]
	var poly: Array = []             # [corner a, corner b, t]
	var cutp: Array = []
	for e: int in 3:
		var f: int = (e + 1) % 3
		if d[e] >= 0.0:
			poly.append([i + e, i + e, 0.0])
		if (d[e] >= 0.0) != (d[f] >= 0.0):
			var q: Array = [i + e, i + f, d[e] / (d[e] - d[f])]
			poly.append(q)
			cutp.append(q)
	for t: int in range(1, poly.size() - 1):
		_corner(k, poly[0], o)
		_corner(k, poly[t], o)
		_corner(k, poly[t + 1], o)
	if cutp.size() == 2:
		if not edges.has(shell):
			edges[shell] = []
		edges[shell].append(cutp)


## Closes every cut shell with a fan around its middle.
static func _close(k: Dictionary, o: Dictionary, edges: Dictionary, nn: Vector3, end: Color) -> void:
	var v: PackedVector3Array = k["v"]
	var w: PackedFloat32Array = k["w"]
	var ov: PackedVector3Array = o["v"]
	var on: PackedVector3Array = o["n"]
	var oc: PackedColorArray = o["c"]
	var ou: PackedVector2Array = o["u"]
	var os: PackedFloat32Array = o["s"]
	var ow: PackedFloat32Array = o["w"]
	var om: PackedFloat32Array = o["m"]
	for sh: int in edges:
		var list: Array = edges[sh]
		var mid: Vector3 = Vector3.ZERO
		var wt: float = 0.0
		var blend: float = 0.0
		var pts: PackedVector3Array = PackedVector3Array()
		for q: Array in list:
			var a: Vector3 = v[q[0][0]].lerp(v[q[0][1]], q[0][2])
			var b: Vector3 = v[q[1][0]].lerp(v[q[1][1]], q[1][2])
			pts.append(a)
			pts.append(b)
			var l: float = a.distance_to(b)
			mid += (a + b) * 0.5 * l
			wt += l
			blend += lerpf(w[int(q[0][0]) * 4 + 2], w[int(q[0][1]) * 4 + 2], q[0][2]) * l
		if wt < 1e-6:
			continue
		mid /= wt
		blend /= wt
		var i0: int = int(list[0][0][0]) * 4
		var tri_s: PackedFloat32Array = PackedFloat32Array([nn.x, nn.y, nn.z, nn.x, nn.y, nn.z, nn.x, nn.y, nn.z])
		var tri_w: PackedFloat32Array = PackedFloat32Array([w[i0], w[i0 + 1], blend, float(sh), w[i0], w[i0 + 1], blend, float(sh), w[i0], w[i0 + 1], blend, float(sh)])
		var tri_m: PackedFloat32Array = PackedFloat32Array([mid.x, mid.y, mid.z, mid.x, mid.y, mid.z, mid.x, mid.y, mid.z])
		var tri_n: PackedVector3Array = PackedVector3Array([nn, nn, nn])
		var tri_u: PackedVector2Array = PackedVector2Array([Vector2(2, 1), Vector2(2, 1), Vector2(2, 0)])
		for q: int in range(0, pts.size(), 2):
			var a: Vector3 = pts[q]
			var b: Vector3 = pts[q + 1]
			if (b - a).cross(mid - a).dot(nn) > 0.0:      # Godot's front side runs clockwise
				ov.append(b)
				ov.append(a)
			else:
				ov.append(a)
				ov.append(b)
			ov.append(mid)
			on.append_array(tri_n)
			var tone: float = 0.92 + 0.16 * fposmod(a.x * 713.0 + a.y * 391.0, 1.0)
			var col: Color = Color(end.r * tone, end.g * tone, end.b * tone, 1.0)
			oc.append(col)
			oc.append(col)
			oc.append(col)
			ou.append_array(tri_u)
			os.append_array(tri_s)
			ow.append_array(tri_w)
			om.append_array(tri_m)


static func _corner(k: Dictionary, q: Array, o: Dictionary) -> void:
	var a: int = q[0]
	var b: int = q[1]
	var t: float = q[2]
	var v: PackedVector3Array = o["v"]
	var n: PackedVector3Array = o["n"]
	var c: PackedColorArray = o["c"]
	var u: PackedVector2Array = o["u"]
	var s: PackedFloat32Array = o["s"]
	var w: PackedFloat32Array = o["w"]
	var m: PackedFloat32Array = o["m"]
	v.append((k["v"][a] as Vector3).lerp(k["v"][b], t))
	n.append(k["n"][a])
	c.append(k["c"][a])
	u.append((k["u"][a] as Vector2).lerp(k["u"][b], t))
	var near: int = a if t < 0.5 else b
	s.append_array((k["s"] as PackedFloat32Array).slice(near * 3, near * 3 + 3))
	var kw: PackedFloat32Array = k["w"]
	w.append_array(PackedFloat32Array([kw[a * 4], kw[a * 4 + 1], lerpf(kw[a * 4 + 2], kw[b * 4 + 2], t), kw[a * 4 + 3]]))
	var km: PackedFloat32Array = k["m"]
	m.append_array(PackedFloat32Array([lerpf(km[a * 3], km[b * 3], t), lerpf(km[a * 3 + 1], km[b * 3 + 1], t), lerpf(km[a * 3 + 2], km[b * 3 + 2], t)]))


## A simple collision shape around a chunk. middle = where the part's origin is in the rest pose.
static func hull(k: Dictionary, middle: Vector3, size: float) -> ConvexPolygonShape3D:
	var v: PackedVector3Array = k["v"]
	var pts: PackedVector3Array = PackedVector3Array()
	var step: int = maxi(1, v.size() / 48)
	var c: Vector3 = Vector3.ZERO
	for i: int in range(0, v.size(), step):
		var p: Vector3 = (v[i] - middle) * size
		pts.append(p)
		c += p
	for i: int in range(maxi(0, v.size() - 36), v.size(), 3):       # the fresh cut comes last: its rim counts
		pts.append((v[i] - middle) * size)
	c /= maxf(1.0, float(ceili(float(v.size()) / step)))
	for a: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:      # never flatter than a finger
		pts.append(c + a * 0.012 * size)
		pts.append(c - a * 0.012 * size)
	var s: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	s.margin = 0.004
	s.points = pts
	return s


## How big a chunk is along a direction: [least, most].
static func span(k: Dictionary, d: Vector3) -> Vector2:
	var lo: float = INF
	var hi: float = -INF
	for p: Vector3 in (k["v"] as PackedVector3Array):
		var x: float = d.dot(p)
		lo = minf(lo, x)
		hi = maxf(hi, x)
	return Vector2(lo, hi)
