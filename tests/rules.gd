extends Node3D
## The hard rules in CLAUDE.md, checked. Run: godot --headless --fixed-fps 90 --path . res://tests/rules.tscn
## 1. The game never moves you more than 3 metres at once, except when you are caught, die, or are stuck / fell out of the world.
## 2. Quitting, sleeping and selling never get rid of stars.

const FAR: float = 3.0
var main: Node3D
var pl: Player
var w: City
var fails: int = 0
var last: Vector3 = Vector3.INF
var allowed: bool = false          # the test itself, or one of the three cases, is moving you right now
var jumps: PackedStringArray = PackedStringArray()
var whys: Array[int] = []


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	if not good:
		fails += 1


func tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func secs(t: float) -> void:
	await tick(int(t * 90.0))


## Watches where you are, all the time.
func _process(_dt: float) -> void:
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree():
		last = Vector3.INF
		return
	var p: Vector3 = pl.head_pos()
	if last != Vector3.INF and p.distance_to(last) > FAR and not allowed:
		jumps.append("%s -> %s" % [last.snappedf(0.1), p.snappedf(0.1)])
	last = p
	allowed = false


func begin() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	last = Vector3.INF
	add_child(main)
	pl = main.get("player")
	w = main.get("world")
	pl.moved.connect(func(why: Player.Why) -> void:
		allowed = true
		whys.append(why))
	await tick(20)


func end() -> void:
	pl = null
	main.queue_free()
	await tick(6)


func place(p: Vector3) -> void:
	allowed = true
	last = Vector3.INF
	pl._put(p)
	last = pl.head_pos()


func idle() -> void:
	for i: int in 2:
		pl.hands[i].fake = {}
		pl.hands[i].ctrl.position = pl.cam.position + Vector3(-0.22 if i == 0 else 0.22, -0.30, -0.30)


func _ready() -> void:
	seed(7)
	process_priority = 1000   # look after the player has moved, like your eyes do
	Game.save_path = "user://rules_test.json"
	Game.fresh()
	Game.tune = Game.MOLEHAUL.duplicate()   # measured in the city's own metres; tests/size.gd tries the other sizes
	Game.resize()
	Game.saving = true
	code()
	await begin()
	await buttons()
	await bag_stays()
	await out_of_the_world()
	await recentre()
	await three_cases()
	await stars_stay()
	await end()
	ok("the game never moved you more than 3 m at once outside the three cases", jumps.is_empty(), "%s" % ", ".join(jumps))
	DirAccess.remove_absolute(Game.save_path)
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


## Reads the code itself: only two places may put you somewhere.
func code() -> void:
	var bad: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"):
			continue
		var inside: String = ""
		for l: String in FileAccess.get_file_as_string("res://scripts/" + f).split("\n"):
			if l.begins_with("func ") or l.begins_with("static func "):
				inside = l.get_slice("(", 0).trim_prefix("static ").trim_prefix("func ")
			for word: String in ["teleport(", "go_home", "bring_back", "lost_spot", "magnet", "claws"]:
				if word in l:
					bad.append("%s: %s" % [f, l.strip_edges()])
			var moves: bool = "origin.global_position" in l or "origin.global_transform =" in l or "origin.position" in l or "body.global_position =" in l
			if moves and not (f == "player.gd" and inside in ["_put", "_vr_move", "turn", "fit"]):   # fit: growing lifts your head a little, sliding along whatever is in the way
				bad.append("%s moves you: %s" % [f, l.strip_edges()])
			if "_put(" in l and not l.begins_with("func ") and not (f == "player.gd" and inside in ["start_at", "wake_up"]):
				bad.append("%s: %s" % [f, l.strip_edges()])
			if ".start_at(" in l and f != "main.gd":
				bad.append("%s: %s" % [f, l.strip_edges()])
	ok("the code has only two places that can put you somewhere", bad.is_empty(), "; ".join(bad))


## Every button, held for a long time, alone and together, in seven places. Flailing about with your arms as well.
func buttons() -> void:
	pl.scripted = false
	w.law.set_physics_process(false)   # they don't give up here: this is only about tricks
	Game.stars = 3
	var spots: Array = [["hideout", City.HOME], ["street", Vector3(-62, 0.7, -4.4)], ["park", Vector3(-40, 0.7, -66)], ["a roof", Vector3(-15, 12.6, -36)], ["the drains", Vector3(-20, -1.7, -6.8)], ["the beach", Vector3(-30, -1.1, 62)], ["the sea", Vector3(-30, -3.4, 104)]]
	var names: Array[String] = ["by_button", "ax_button", "grip", "trigger", "primary_click", "menu_button", "by_touch", "ax_touch"]
	for s: Array in spots:
		place(s[1])
		idle()
		await tick(20)
		for combo: int in 5:
			for h: Hand in pl.hands:
				h.fake = {"primary": Vector2(0, 0)}
				for i: int in names.size():
					var on: bool = combo == 0 and i == 0 or combo == 1 or combo > 1 and randf() < 0.5
					h.fake[names[i]] = (1.0 if on else 0.0) if names[i] in ["grip", "trigger"] else on
			for i: int in 2:
				if pl.hands[i].pressed("ax_button"):
					pl._on_button("ax_button", i)
				pl._on_button("by_button", i)
			for k: int in int(2.4 * 90):
				if combo > 2:
					for i: int in 2:
						var t: float = k / 90.0 * (3.0 + i) + i * 2.0
						pl.hands[i].ctrl.position = pl.cam.position + Vector3((-0.25 if i == 0 else 0.25) + 0.1 * sin(t * 1.7), -0.50 - 0.30 * sin(t * 2.0), -0.10 - 0.40 * cos(t * 2.0))
				await tick()
		idle()
	ok("no button takes you anywhere", jumps.is_empty() and whys.is_empty(), "%s" % ", ".join(jumps))
	ok("your stars are still on after all that", Game.stars == 3)
	w.law.set_physics_process(true)
	Game.stars = 0
	pl.scripted = true


## Where the bag falls, there it stays. Nothing brings it back.
func bag_stays() -> void:
	place(Vector3(-62, 0.7, -4.4))
	idle()
	await tick(30)
	var bag: Gear = Game.worn
	if bag == null:
		for n: Node in get_tree().get_nodes_in_group("gear"):
			bag = n
	bag.player = pl
	bag.drop(Vector3(0.5, 0.5, -1.0))
	bag.global_position = pl.head_pos() + Vector3(0, 0.1, -0.7)
	await secs(3.0)
	var p: Vector3 = bag.global_position
	place(Vector3(40, 0.7, 46.5))
	for x: float in [40.0, 44.0, 48.0]:
		place(Vector3(x, 0.7, 46.5))
		await secs(4.0)
	Game.sleep()
	await secs(1.0)
	Game.sleep()
	ok("a dropped bag stays where it fell", bag.state == Gear.LOOSE and bag.global_position.distance_to(p) < 0.10 and Game.worn == null, "moved %.2f m in 13 s" % bag.global_position.distance_to(p))
	bag.global_position = Vector3(p.x, -16.0, p.z)   # even if it slips through the ground
	await secs(1.0)
	ok("a bag that slips through the ground comes back to where it lay, not to you", bag.global_position.distance_to(p) < 1.5, "%.1f m from there, %.0f m from you" % [bag.global_position.distance_to(p), bag.global_position.distance_to(pl.head_pos())])
	bag.to_back()


## Fall out of the world, or get stuck in a wall: the nearest street, stars and all.
func out_of_the_world() -> void:
	Game.stars = 4
	whys.clear()
	for s: Array in [["fell out of the world under the park", Vector3(-31, -20, -71)], ["fell out of the world under a tower", Vector3(57, -20, -19)], ["stuck inside a wall", Vector3(31, 9.0, -37)]]:
		place(s[1])
		idle()
		await secs(2.6)
		var p: Vector3 = pl.head_pos()
		var d: float = 1e9
		for a: Variant in w.data["ax"]:
			d = minf(d, absf(p.x - float(a)))
		for b: Variant in w.data["sz"]:
			d = minf(d, absf(p.z - float(b)))
		var away: float = Vector2(p.x - (s[1] as Vector3).x, p.z - (s[1] as Vector3).z).length()
		ok("%s: you land on the nearest street" % s[0], d < 5.2 and p.y > 0.3 and p.y < 1.2 and away < 34.0 and not w.inside_solid(p), "at %s, %.0f m from where it happened" % [p.snappedf(0.1), away])
	ok("... each time as 'stuck', with all your stars", whys == [Player.Why.STUCK, Player.Why.STUCK, Player.Why.STUCK] and Game.stars == 4, "%s, %d stars" % [whys, Game.stars])
	Game.stars = 0


## Recentring the headset must not carry you through a wall.
func recentre() -> void:
	place(Vector3(-62, 0.7, -4.4))
	idle()
	await tick(40)
	var a: Vector3 = pl.head_pos()
	for d: Vector3 in [Vector3(4, 0, 0), Vector3(-6, 0.3, 5), Vector3(0, 0, -9)]:
		pl.cam.position += d
		for h: Hand in pl.hands:
			h.ctrl.position += d
		await tick(12)
	ok("recentring the headset leaves you where you were", pl.head_pos().distance_to(a) < 0.25, "%.2f m off" % pl.head_pos().distance_to(a))


## Caught and dead: these do move you, and always cost what you carried.
func three_cases() -> void:
	var bag: Gear = Game.worn
	for c: Array in [["caught", Player.Why.CAUGHT, Vector3(6, 0.7, -52)], ["dead", Player.Why.DIED, City.HOME]]:
		bag.stuff = {"test": 5}
		pl.wake_up(c[2], c[1])
		ok("%s: you wake up there and the loot is gone" % c[0], pl.head_pos().distance_to(c[2]) < 0.1 and bag.count() == 0)
		await tick(10)
	bag.stuff = {"test": 5}
	place(Vector3(-31, -20, -71))
	await tick(10)
	ok("stuck: you keep your loot", bag.count() == 5)
	bag.empty()


func bed() -> Vector3:
	for t: Dictionary in w.data["rooms"]["hideout"]["things"]:
		if t["k"] == "bed":
			return w.v3(t["p"]) + Vector3.UP * 0.95
	return Vector3.ZERO


func stars_stay() -> void:
	# sleeping
	Game.stars = 3
	Game.cash = 100
	var was_night: bool = Game.night
	place(bed())
	idle()
	await secs(7.0)
	ok("with stars you can't sleep", Game.night == was_night and Game.stars == 3 and not Game.sleep())
	# selling
	ok("with stars you can't sell", Game.sell(500) == 0 and Game.cash == 100 and Game.stars == 3)
	# movement settings: press the real buttons on the screen
	var before: Dictionary = Game.tune.duplicate()
	var pressed_n: int = 0
	for n: Node in get_tree().get_nodes_in_group("push_buttons"):
		if n.name.begins_with("Feel_") or n.name.begins_with("Turn_"):
			(n as PushButton).press()
			pressed_n += 1
			await tick(2)
	ok("with stars the movement settings are locked", pressed_n >= 17 and Game.tune == before, "%d buttons pressed" % pressed_n)
	# quitting, three ways, in three places
	for s: Array in [["on a roof", Vector3(-15, 12.6, -36)], ["in the drains", Vector3(-20, -1.7, -6.8)], ["in the hideout", City.HOME]]:
		place(s[1])
		idle()
		await secs(1.2)
		var at: Vector3 = pl.head_pos()
		if s[0] == "on a roof":
			Game._notification(NOTIFICATION_APPLICATION_PAUSED)   # the headset's own menu
		elif s[0] == "in the drains":
			await secs(4.0)                                         # pulled the plug: only what was written by itself
			at = pl.head_pos()
		else:
			Game._notification(NOTIFICATION_WM_CLOSE_REQUEST)
		Game.saving = false
		await end()
		Game.fresh()
		Game.saving = true
		Game.load_game()
		await begin()
		ok("quit %s with 3 stars: same place, same stars" % s[0], Game.stars == 3 and pl.head_pos().distance_to(at) < 0.35, "%d stars, %.2f m from where you were" % [Game.stars, pl.head_pos().distance_to(at)])
	Game.stars = 0
	place(Vector3(50, 0.7, -4.4))
	await secs(1.0)
	Game.save_game()
	var p: Vector3 = pl.head_pos()
	Game.saving = false
	await end()
	Game.fresh()
	Game.saving = true
	Game.load_game()
	await begin()
	ok("without stars quitting is no way home either", pl.head_pos().distance_to(p) < 0.35, "%.2f m" % pl.head_pos().distance_to(p))
	# and when nobody is after you, all of it works
	was_night = Game.night
	place(bed())
	idle()
	await secs(5.0)
	ok("without stars you can sleep, sell and change the settings", Game.night != was_night and Game.sell(50) == 50 and Game.set_feel("jump", 4) and Game.set_turning(true))
