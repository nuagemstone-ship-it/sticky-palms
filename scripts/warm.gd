class_name Warm
extends Node3D
## Shows every kind of material once while the view is still dark, so nothing has to be prepared in the middle of a fight.

var player: Player
var _n: int = 0


func _ready() -> void:
	var at: Array[MeshInstance3D] = []
	for s: String in ["solid", "ground", "ink", "flame"]:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = Mat.model("casing")
		m.material_override = Mat.fresh(s)
		at.append(m)
	for s: String in ["beam"]:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = Mat.model("casing")
		var b: ShaderMaterial = ShaderMaterial.new()
		b.shader = load("res://shaders/%s.gdshader" % s)
		m.material_override = b
		at.append(m)
	var i: int = 0
	for m: MeshInstance3D in at:
		add_child(m)
		m.position = Vector3(-0.1 + i * 0.03, 0, -1.0)
		i += 1


func _process(_dt: float) -> void:
	_n += 1
	global_transform = player.cam.global_transform
	player._fade_a = 1.2
	var p: Vector3 = global_transform * Vector3(0, 0, -2.0)
	if _n == 2:
		var d: Dummy = Dummy.make(Transform3D(Basis.IDENTITY, p), Dummy.LIMP)
		get_parent().add_child(d)
		Sfx.quiet = true
		d.worth = 0.0
		d.give(4)
		d.tear(3)
		d.look.set_xray(true)
		_d = d
	if _n < 8:
		Fx.puff(p, Vector3.UP, 1, Color.WHITE, 0.01, 0.1)
		Fx.smoke(p, Vector3.ZERO, 0.02, Color(1, 1, 1, 0.1), 0.2)
		Fx.tracer(p, p + Vector3(3, 0, 0))
		Fx.bullet_hole(p + Vector3.DOWN * 40.0, Vector3.UP, 0.01)
		Fx.casing(p, Vector3.ZERO, "casing")
	if _n > 12:
		Sfx.quiet = false
		Game.points = _points
		Game.touch()
		if is_instance_valid(_d):
			_d.queue_free()
		queue_free()


var _d: Dummy
var _points: int = Game.points
