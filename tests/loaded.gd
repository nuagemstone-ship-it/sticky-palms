extends Node3D
## Starts the game with a save where everything in the trench is done, and checks that it is still done.


var fails: int = 0


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	fails += int(not good)


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	var d: Dictionary = Game.to_dict()
	d["story"]["won"] = true
	d["story"]["gate"] = true
	d["story"]["hunt"] = 24
	d["story"]["deep"] = {"sub": 3, "at": [30.0, -100.0, 10.0, 1.2], "beam": true, "sunroom": true, "whale": true, "song": true, "king": true, "tank": {"f_sprat": 2, "f_gold": 1}, "tank3": true, "tunes": [0, 3, 5], "run": 61.4, "medal": 1}
	Game.from_dict(JSON.parse_string(JSON.stringify(d)))
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var w: World = main.get("world")
	var pl: Player = main.get("player")
	pl.flat = false
	pl.scripted = true
	while not w.ready_to_play:
		await get_tree().process_frame
	for i: int in 60:
		await get_tree().physics_frame
	var t: Trench = w.trench
	ok("the submarine waits where you left it", t.dock.sub.working and t.dock.sub.global_position.distance_to(Vector3(30, -100, 10)) < 0.5 and absf(t.dock.sub.rotation.y - 1.2) < 0.02, "%s" % t.dock.sub.global_position)
	ok("the lighthouse is awake and the sun door open", t.light.awake and t.light.won and t.light._open >= 1.0 and t.light._beams[3].visible and t.light._loot.is_empty())
	ok("the whale swims free", t.whale.free and t.whale._hold.live and t.whale._ropes.is_empty())
	ok("the Singing Cave is open", t.song.won and t.song._roll >= 1.0)
	ok("the king is beaten", t.king.beaten)
	ok("three fish in the tank", t.tank.many() == 3 and t.tank._swim.size() == 3)
	ok("three music shells left to find", t.tunes.size() == 3 and ShellPlayer.has_tune(3) and not ShellPlayer.has_tune(1))
	ok("your best time stands on the post", t.run._board.text.contains("61.4"), t.run._board.text.replace("\n", " "))
	ok("the way down is open", t._open >= 1.0 and t._lid_solid.disabled)
	ok("the hunt goes on where it was", w.hunt.now().get("what", "") == "beam", "%s" % [w.hunt.now()])
	for i: int in 600:
		await get_tree().physics_frame
	ok("... and moves on because that is done already", int(Game.story["hunt"]) == 25, "%d" % int(Game.story["hunt"]))
	print("RESULT: ALL PASSED" if fails == 0 else "RESULT: %d FAILED" % fails)
	get_tree().quit()
