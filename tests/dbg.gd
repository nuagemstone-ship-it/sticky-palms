extends Node3D
## Scratch: who stands inside something?
func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.tune = Game.MOLEHAUL.duplicate()
	Game.resize()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: City = main.get("world")
	pl.scripted = true
	pl.start_at(Vector3(-26, 0.66, -9.9), 0.0)
	for i: int in 400:
		await get_tree().physics_frame
	for p: Person in w.crowd.people:
		var q: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
		q.position = p.pos + Vector3.UP * 0.6
		q.collision_mask = 1
		for h: Dictionary in get_world_3d().direct_space_state.intersect_point(q, 4):
			var rid: RID = h["rid"]
			var k: int = int(h["shape"])
			print(p.pos, " ", p.act, " fixed ", p.fixed, " in ", (h["collider"] as Node).name if h["collider"] != null else "?", " half ", PhysicsServer3D.shape_get_data(PhysicsServer3D.body_get_shape(rid, k)), " at ", PhysicsServer3D.body_get_shape_transform(rid, k).origin, " body ", PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM).origin)
	get_tree().quit()
