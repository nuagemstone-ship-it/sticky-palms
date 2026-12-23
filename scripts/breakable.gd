class_name Breakable
extends StaticBody3D
## Something solid that gives way when you shoot it, hit it or throw something at it: glass, tills, cameras.

signal broken(at: Vector3, dir: Vector3)
var hp: float = 20.0
var whole: bool = true
var sound: String = "hit_wall"


func shot_at(at: Vector3, dir: Vector3, harm: float) -> void:
	if not whole:
		return
	hp -= harm
	Sfx.play(sound, at, -2.0)
	if hp <= 0.0:
		whole = false
		broken.emit(at, dir)


## A pane of glass in a frame. It bursts and leaves the way open.
static func glass(size: Vector3, parts: int) -> Breakable:
	var b: Breakable = Breakable.new()
	b.hp = 18.0
	b.sound = "click"
	Screens.box_on(b, size, Vector3(0, size.y * 0.5, 0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Glass.window(size, parts)
	b.add_child(mi)
	b.broken.connect(func(at: Vector3, dir: Vector3) -> void:
		Sfx.play("break_glass", at, 3.0)
		var n: Vector3 = b.global_basis.z.normalized() * (1.0 if b.global_basis.z.dot(dir) > 0.0 else -1.0)
		for i: int in 3:
			var p: Vector3 = b.global_transform * Vector3((i - 1) * size.x * 0.3, size.y * 0.55, 0)
			MeshLib.burst(b.get_parent(), p, n, 16, Color(0.75, 0.93, 1.0), 0.05, 2.6, 8.0, 0.8)
		mi.queue_free()
		b.collision_layer = 0
		if Game.crowd != null:
			Game.crowd.witness(at, 20.0, 0.6, "break", null, true))
	return b
