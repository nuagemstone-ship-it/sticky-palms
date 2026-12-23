class_name Flesh
extends RefCounted
## The body as lists of triangles, one list for every body part, so a blade can really cut it.
## A list ("chunk") is a Dictionary: v places, n normals, c colours, u (flesh?, rim), s outline normals, w bones, m middle.

static var skin: Array = []        ## the untouched body: nine chunks
static var bones: Array = []       ## the untouched skeleton
static var skin_mesh: ArrayMesh
static var bone_mesh: ArrayMesh


static func prepare() -> void:
	if skin_mesh != null:
		return
	skin_mesh = load("res://models/body.res")
	bone_mesh = load("res://models/skeleton.res")
	skin = _chunks(skin_mesh)
	bones = _chunks(bone_mesh)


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


## Cuts one chunk along a plane (in the rest pose). Returns [the side the plane looks away from, the side it looks at].
## Both sides get a closed end. out: how far the end sticks out (bones a little, so you see them in the cut).
static func cut(k: Dictionary, plane: Plane, end: Color, out: float) -> Array:
	var v: PackedVector3Array = k["v"]
	var n: PackedVector3Array = k["n"]
	var c: PackedColorArray = k["c"]
	var u: PackedVector2Array = k["u"]
	var s: PackedFloat32Array = k["s"]
	var w: PackedFloat32Array = k["w"]
	var m: PackedFloat32Array = k["m"]
	var res: Array = []
	var pn: Vector3 = plane.normal
	var total: int = v.size()
	for side: int in 2:
		var sg: float = -1.0 if side == 0 else 1.0
		var lift: float = plane.d + out * (1.0 if side == 0 else -1.0)       # keep a little more than half
		var o: Dictionary = empty()
		var ov: PackedVector3Array = o["v"]
		var on: PackedVector3Array = o["n"]
		var oc: PackedColorArray = o["c"]
		var ou: PackedVector2Array = o["u"]
		var os: PackedFloat32Array = o["s"]
		var ow: PackedFloat32Array = o["w"]
		var om: PackedFloat32Array = o["m"]
		var edges: Dictionary = {}          # shell -> [a, b, wa, wb, ma, mb, ...]
		var run: int = -1                   # whole triangles are copied in stretches, that is quick
		for i: int in range(0, total + 3, 3):
			var d0: float = 0.0
			var d1: float = 0.0
			var d2: float = 0.0
			var whole: bool = false
			var none: bool = false
			if i < total:
				d0 = (pn.dot(v[i]) - lift) * sg
				d1 = (pn.dot(v[i + 1]) - lift) * sg
				d2 = (pn.dot(v[i + 2]) - lift) * sg
				whole = d0 >= 0.0 and d1 >= 0.0 and d2 >= 0.0
				none = d0 < 0.0 and d1 < 0.0 and d2 < 0.0
			if whole:
				if run < 0:
					run = i
				continue
			if run >= 0:
				ov.append_array(v.slice(run, i))
				on.append_array(n.slice(run, i))
				oc.append_array(c.slice(run, i))
				ou.append_array(u.slice(run, i))
				os.append_array(s.slice(run * 3, i * 3))
				ow.append_array(w.slice(run * 4, i * 4))
				om.append_array(m.slice(run * 3, i * 3))
				run = -1
			if none or i >= total:
				continue
			# this triangle crosses the cut: keep the corners on our side, add new ones on the edge
			var d: Array[float] = [d0, d1, d2]
			var poly: Array = []             # [corner a, corner b, t]
			var cutp: Array = []
			for e: int in 3:
				var f: int = (e + 1) % 3
				if d[e] >= 0.0:
					poly.append([i + e, i + e, 0.0])
				if (d[e] >= 0.0) != (d[f] >= 0.0):
					var t: float = d[e] / (d[e] - d[f])
					var q: Array = [i + e, i + f, t]
					poly.append(q)
					cutp.append(q)
			for t2: int in range(1, poly.size() - 1):
				for q: Array in [poly[0], poly[t2], poly[t2 + 1]]:
					_corner(k, q, o)
			if cutp.size() == 2:
				var sh: int = int(w[i * 4 + 3])
				if not edges.has(sh):
					edges[sh] = []
				edges[sh].append(cutp)
		# close every cut shell with a fan around its middle
		for sh: int in edges:
			var list: Array = edges[sh]
			var mid: Vector3 = Vector3.ZERO
			var wt: float = 0.0
			var blend: float = 0.0
			for q: Array in list:
				var a: Vector3 = v[q[0][0]].lerp(v[q[0][1]], q[0][2])
				var b: Vector3 = v[q[1][0]].lerp(v[q[1][1]], q[1][2])
				var l: float = a.distance_to(b)
				mid += (a + b) * 0.5 * l
				wt += l
				blend += lerpf(w[int(q[0][0]) * 4 + 2], w[int(q[0][1]) * 4 + 2], q[0][2]) * l
			if wt < 1e-6:
				continue
			mid /= wt
			blend /= wt
			var nn: Vector3 = -pn * sg
			var bn: PackedFloat32Array = PackedFloat32Array([nn.x, nn.y, nn.z])
			var i0: int = int(list[0][0][0])
			for q: Array in list:
				var a: Vector3 = v[q[0][0]].lerp(v[q[0][1]], q[0][2])
				var b: Vector3 = v[q[1][0]].lerp(v[q[1][1]], q[1][2])
				if (b - a).cross(mid - a).dot(nn) > 0.0:      # Godot's front side runs clockwise
					var x: Vector3 = a
					a = b
					b = x
				ov.append_array([a, b, mid])
				on.append_array([nn, nn, nn])
				var tone: float = 0.92 + 0.16 * fposmod(a.x * 713.0 + a.y * 391.0, 1.0)
				var col: Color = Color(end.r * tone, end.g * tone, end.b * tone, 1.0)
				oc.append_array([col, col, col])
				ou.append_array([Vector2(2, 1), Vector2(2, 1), Vector2(2, 0)])
				for x: int in 3:
					os.append_array(bn)
					ow.append_array([w[i0 * 4], w[i0 * 4 + 1], blend, float(sh)])
					om.append_array([mid.x, mid.y, mid.z])
		res.append(o if not ov.is_empty() else null)
	return res


static func _corner(k: Dictionary, q: Array, o: Dictionary) -> void:
	var a: int = q[0]
	var b: int = q[1]
	var t: float = q[2]
	(o["v"] as PackedVector3Array).append((k["v"][a] as Vector3).lerp(k["v"][b], t))
	(o["n"] as PackedVector3Array).append(k["n"][a])
	(o["c"] as PackedColorArray).append(k["c"][a])
	(o["u"] as PackedVector2Array).append((k["u"][a] as Vector2).lerp(k["u"][b], t))
	var near: int = a if t < 0.5 else b
	(o["s"] as PackedFloat32Array).append_array((k["s"] as PackedFloat32Array).slice(near * 3, near * 3 + 3))
	var w: PackedFloat32Array = k["w"]
	(o["w"] as PackedFloat32Array).append_array([w[a * 4], w[a * 4 + 1], lerpf(w[a * 4 + 2], w[b * 4 + 2], t), w[a * 4 + 3]])
	var m: PackedFloat32Array = k["m"]
	(o["m"] as PackedFloat32Array).append_array([lerpf(m[a * 3], m[b * 3], t), lerpf(m[a * 3 + 1], m[b * 3 + 1], t), lerpf(m[a * 3 + 2], m[b * 3 + 2], t)])


## A simple collision shape around a chunk. middle = where the part's origin is in the rest pose.
static func hull(k: Dictionary, middle: Vector3, size: float) -> ConvexPolygonShape3D:
	var v: PackedVector3Array = k["v"]
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in 26:                       # the furthest corner in 26 directions
		var y: float = 1.0 - 2.0 * (i + 0.5) / 26.0
		var a: float = i * 2.399963
		var r: float = sqrt(1.0 - y * y)
		var d: Vector3 = Vector3(cos(a) * r, y, sin(a) * r)
		var best: float = -INF
		var p: Vector3 = Vector3.ZERO
		for j: int in range(0, v.size(), 2):
			var x: float = d.dot(v[j])
			if x > best:
				best = x
				p = v[j]
		pts.append((p - middle) * size)
	var s: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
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
