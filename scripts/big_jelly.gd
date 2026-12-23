class_name BigJelly
extends Node3D
## A jellyfish as big as a trampoline. Land on top of it and it throws you up.

var player: Player
var home: Vector3
var color: Color
var _mm: MultiMesh
var _t: float = 0.0
var _hit: float = 0.0
var _cool: float = 0.0
var _paw_cool: float = 0.0


func _ready() -> void:
	_t = randf() * 20.0
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = Models.get_mesh("bigjelly")
	_mm.instance_count = 1
	_mm.set_instance_transform(0, Transform3D.IDENTITY)
	_mm.set_instance_color(0, color)
	var n: MultiMeshInstance3D = MultiMeshInstance3D.new()
	n.multimesh = _mm
	n.custom_aabb = AABB(Vector3(-2.2, -3.4, -2.2), Vector3(4.4, 5.2, 4.4))
	n.visibility_range_end = 46.0
	add_child(n)


func _process(dt: float) -> void:
	if player == null:
		return
	var d: Vector3 = player.head_pos() - global_position
	if d.length_squared() > 2200.0:
		return
	_t += dt
	_cool -= dt
	_paw_cool -= dt
	_hit = maxf(0.0, _hit - dt * 1.3)
	var beat: float = sin(_t * 1.5)      # it pumps itself up and sinks again
	global_position = home + Vector3(sin(_t * 0.13) * 1.4, sin(_t * 1.5 - 1.2) * 0.22 + sin(_t * 0.21) * 0.9, cos(_t * 0.11) * 1.4) + Vector3.DOWN * 0.5 * sin(_hit * PI) * _hit
	var w: float = 0.09 * beat + _hit * sin(_hit * 22.0) * 0.22
	_mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, _t * 0.1) * Basis.from_scale(Vector3(1.0 + w, 1.0 - w * 1.2, 1.0 + w)), Vector3.ZERO))
	if player.ride != null:
		return
	var foot: Vector3 = d + Vector3.DOWN * 0.62
	if _cool <= 0.0 and Vector2(foot.x, foot.z).length() < 1.45 and foot.y > 0.35 and foot.y < 1.25 and player.velocity.y < 2.0:
		_cool = 0.7
		_hit = 1.0
		player.velocity = Vector3(player.velocity.x * 0.6, 10.5, player.velocity.z * 0.6)
		player._powered = true
		Sfx.play("boing", global_position + Vector3.UP, 0.0, 0.1, 0.75)
		MeshLib.burst(get_parent(), global_position + Vector3.UP * 1.1, Vector3.UP, 22, color, 0.05, 3.0, -0.3, 1.2)
		for p: Paw in player.paws:
			p.buzz(0.8, 0.12)
	for p: Paw in player.paws:      # poke it and it wobbles
		var l: Vector3 = p.pos - global_position
		if _paw_cool <= 0.0 and p.speed > 0.6 and Vector3(l.x / 1.45, (l.y - 0.2) / 0.95, l.z / 1.45).length() < 1.0:
			_paw_cool = 0.8
			_hit = maxf(_hit, 0.45)
			p.buzz(0.4, 0.08)
			Sfx.play("pop", p.pos, -6.0, 0.1, 0.6)
