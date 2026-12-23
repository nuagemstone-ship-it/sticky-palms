extends Rig


func _ready() -> void:
	start(int(OS.get_environment("HZ")))
	await frames(20)
	var m: Machines = main.yard.machines
	for k: int in 24:
		main.yard.clear()
		await frames(6)
		Game.best.erase("throw")
		m._cannon_load()
		await frames(30)
		var d: Dummy = m._load
		m._cannon_fire()
		var s: String = ""
		for i: int in 14:
			await frames(int(OS.get_environment("HZ")) / 4)
			if is_instance_valid(d) and d.parts[1] != null:
				s += "%.0f/%.1f(%.0f) " % [d.middle().distance_to(m.barrel.global_position), d.middle().y, d.parts[1].linear_velocity.length()]
		print("CANNON %.1f   " % float(Game.best.get("throw", 0.0)), s, " gone ", not is_instance_valid(d))
	get_tree().quit()
