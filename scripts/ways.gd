class_name Ways
extends Node
## Finds the way for people and cops: around houses, cars and benches, over the crossings, down the stairs to the beach.
## The free ground was worked out by tools/ways.py.

var calm: RID            ## keeps to pavements and crossings
var rush: RID            ## shortest way, straight across the street
var spots: PackedVector3Array = PackedVector3Array()       ## places to stand or stroll to
var room: PackedFloat32Array = PackedFloat32Array()        ## how much space there is around each of them
var _regions: Array[RID] = []
var _cells: Dictionary = {}
var _ready_yet: bool = false
var _jobs: Array[Dictionary] = []                          # ways being looked for, on another processor core
const CELL: float = 12.0


func _ready() -> void:
	calm = _map(7.0)
	rush = _map(1.0)
	var a: PackedFloat32Array = (load("res://city/spots.res") as Resource).get_meta("at")
	for i: int in a.size() / 4:
		var p: Vector3 = Vector3(a[i * 4], a[i * 4 + 1], a[i * 4 + 2])
		spots.append(p)
		room.append(a[i * 4 + 3])
		var k: Vector2i = Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		var l: PackedInt32Array = _cells.get(k, PackedInt32Array())
		l.append(i)
		_cells[k] = l


func _map(cost: float) -> RID:
	var m: RID = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(m, 0.1)
	NavigationServer3D.map_set_cell_height(m, 0.1)
	NavigationServer3D.map_set_use_edge_connections(m, false)
	if NavigationServer3D.has_method("map_set_use_async_iterations"):   # newer engine: build it once, right now, while the city loads anyway
		NavigationServer3D.call("map_set_use_async_iterations", m, false)
	NavigationServer3D.map_set_active(m, true)
	for k: String in ["walk", "road"]:
		var r: RID = NavigationServer3D.region_create()
		if NavigationServer3D.has_method("region_set_use_async_iterations"):
			NavigationServer3D.call("region_set_use_async_iterations", r, false)
		NavigationServer3D.region_set_map(r, m)
		NavigationServer3D.region_set_travel_cost(r, cost if k == "road" else 1.0)
		NavigationServer3D.region_set_navigation_mesh(r, load("res://city/ways_%s.res" % k))
		_regions.append(r)
	return m


func _exit_tree() -> void:
	for j: Dictionary in _jobs:
		if int(j["job"]) >= 0:
			WorkerThreadPool.wait_for_task_completion(int(j["job"]))
	_jobs.clear()
	for r: RID in _regions:
		NavigationServer3D.free_rid(r)
	NavigationServer3D.free_rid(calm)
	NavigationServer3D.free_rid(rush)


func ready_yet() -> bool:
	if not _ready_yet and NavigationServer3D.map_get_iteration_id(calm) > 0 and NavigationServer3D.map_get_iteration_id(rush) > 0:
		_ready_yet = true   # a map can count as built while its ground is still missing, so look for real ground
		for m: RID in [calm, rush]:
			for i: int in 5:
				var p: Vector3 = spots[i * (spots.size() / 5)]
				_ready_yet = _ready_yet and NavigationServer3D.map_get_closest_point(m, p).distance_to(p) < 0.8
	return _ready_yet


## The way from a to b. Empty if there is none.
func way(a: Vector3, b: Vector3, hurry: bool = false) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(rush if hurry else calm, a, b, true)


## Looks for a way without making the game wait. Calls back with it, usually a picture or two later.
func ask(a: Vector3, b: Vector3, hurry: bool, back: Callable) -> void:
	_jobs.append({"a": a, "b": b, "map": rush if hurry else calm, "back": back, "job": -1, "way": PackedVector3Array()})


func _process(_dt: float) -> void:
	var busy: int = 0
	var i: int = 0
	while i < _jobs.size() and busy < 2:
		var j: Dictionary = _jobs[i]
		if int(j["job"]) < 0:
			j["job"] = WorkerThreadPool.add_task(func() -> void: j["way"] = NavigationServer3D.map_get_path(j["map"], j["a"], j["b"], true))
			busy += 1
		elif WorkerThreadPool.is_task_completed(int(j["job"])):
			WorkerThreadPool.wait_for_task_completion(int(j["job"]))
			_jobs.remove_at(i)
			if (j["back"] as Callable).is_valid():   # they may be gone by now
				(j["back"] as Callable).call(j["way"])
			continue
		else:
			busy += 1
		i += 1


## The closest free ground.
func ground(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(rush, p)


## A place to go between near and far metres away from p, or Vector3.INF.
func somewhere(p: Vector3, near: float, far: float, space: float = 0.25) -> Vector3:
	for i: int in 14:
		var a: float = randf() * TAU
		var d: float = sqrt(randf_range(near * near, far * far))
		var q: Vector2 = Vector2(p.x + cos(a) * d, p.z + sin(a) * d)
		var l: PackedInt32Array = _cells.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), PackedInt32Array())
		if l.is_empty():
			continue
		var k: int = l[randi() % l.size()]
		var e: float = Vector2(spots[k].x - p.x, spots[k].z - p.z).length()
		if e >= near * 0.8 and e <= far * 1.2 and room[k] >= space:
			return spots[k]
	return Vector3.INF
