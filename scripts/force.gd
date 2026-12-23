class_name Force
extends Item
## Trigger: pulls the nearest body or thing you point at and carries it. Let go: drops it. A / X while carrying: shoots it away.

var target: RigidBody3D = null
var far: float = 1.3
var _on: bool = false
var _beam: MeshInstance3D
var _bm: ShaderMaterial


func _build() -> void:
	super._build()
	_beam = MeshInstance3D.new()
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	_beam.mesh = c
	_bm = ShaderMaterial.new()
	_bm.shader = load("res://shaders/beam.gdshader")
	_beam.material_override = _bm
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)


func use(p: Paw, on: bool) -> void:
	if p != main:
		return
	if on and not _on:
		_find()
	elif not on and target != null:
		_drop(false)
	_on = on


func button(_p: Paw) -> void:
	if target != null:
		_drop(true)


func _find() -> void:
	var from: Vector3 = visual.global_transform * Vector3(0, 0.066, -0.28)
	var dir: Vector3 = -visual.global_basis.z.normalized()
	var best: float = 0.93
	target = null
	for x: Dummy in Dummy.all:
		for b: int in Dummy.N:
			if x.parts[b] == null:
				continue
			var v: Vector3 = x.parts[b].global_position - from
			if v.length() < 22.0 and v.normalized().dot(dir) - v.length() * 0.001 > best:
				best = v.normalized().dot(dir) - v.length() * 0.001
				target = x.parts[b]
	for i: Item in all:
		if i.state != LOOSE or i == self:
			continue
		var v: Vector3 = i.global_position - from
		if v.length() < 16.0 and v.normalized().dot(dir) - 0.012 > best:      # bodies come first
			best = v.normalized().dot(dir) - 0.012
			target = i
	if target == null:
		Sfx.play("dry", from, -4.0)
		return
	far = clampf(target.global_position.distance_to(from), 1.0, 1.7)
	Sfx.play("force_on", from, -2.0)


func _drop(shoot: bool) -> void:
	if target != null and is_instance_valid(target):
		var dir: Vector3 = -visual.global_basis.z.normalized()
		if shoot:
			if target.has_meta(&"dummy"):
				(target.get_meta(&"dummy") as Dummy).fling(target.get_meta(&"part"), dir * 19.0 + Vector3.UP * 1.5)
			else:
				target.linear_velocity = dir * 20.0
			Sfx.play("force_shoot", global_position, 1.0)
			_kv += Vector3(0, 4.0, 0.8)
			if main != null:
				main.buzz(1.0, 0.12)
	target = null
	Sfx.loop("force%d" % get_instance_id(), "", null, 0.0)


func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if target != null and (state != HELD or not is_instance_valid(target)):
		target = null
		Sfx.loop("force%d" % get_instance_id(), "", null, 0.0)
	if target == null:
		return
	var goal_: Vector3 = visual.global_transform * Vector3(0, 0.066, -0.30 - far)
	var err: Vector3 = goal_ - target.global_position
	target.sleeping = false
	target.linear_velocity = target.linear_velocity.lerp((err * 9.0).limit_length(16.0), 0.45)
	target.angular_velocity *= 0.92
	if target.has_meta(&"dummy"):
		var x: Dummy = target.get_meta(&"dummy")
		x.wake()
		x.ko = maxf(x.ko, 0.4)
		for p: RigidBody3D in x.parts:
			if p != null and p != target:
				p.apply_central_force(Vector3.UP * p.mass * 9.0 - p.linear_velocity * p.mass * 0.6)
	main.buzz(0.12, 0.03)
	Sfx.loop("force%d" % get_instance_id(), "loop_force", self, 0.5, clampf(0.9 + err.length() * 0.3, 0.7, 1.8))


func _process(dt: float) -> void:
	super._process(dt)
	_beam.visible = target != null and is_instance_valid(target)
	if _beam.visible:
		var a: Vector3 = visual.global_transform * Vector3(0, 0.066, -0.28)
		var b: Vector3 = target.global_position
		var y: Vector3 = b - a
		var l: float = maxf(y.length(), 0.01)
		y /= l
		var x: Vector3 = y.cross(Vector3(0.2, 0.1, 0.97)).normalized()
		_beam.global_transform = Transform3D(Basis(x * 0.022, y * l, x.cross(y) * 0.022), (a + b) * 0.5)
