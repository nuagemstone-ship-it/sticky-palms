extends Node3D
## Pictures of every place: SHOT=name,name  godot res://tests/shots.tscn   (HANDS=0 hides the hands)
static var VIEWS: Array = [
	["camp", Vector3(-1.0, 2.4, 53.6), Vector3(1.5, 1.6, 64)], ["camp2", Vector3(2.0, 2.0, 66.4), Vector3(-1, 1.2, 50)], ["cove", Vector3(9, 3.4, 45), Vector3(-6, 1.0, 63)], ["pool", Vector3(2, -3.6, 45.5), Vector3(-2, 1.0, 54)], ["board", Vector3(-1.2, 2.1, 64.4), Vector3(-1.7, 1.75, 67)], ["shelf", Vector3(-8.0, 2.2, 60.4), Vector3(-11.2, 1.9, 59.9)], ["shop", Vector3(-3.8, 2.1, 60.6), Vector3(-6.1, 1.7, 58.4)], ["out", Vector3(0, -6.2, 39), Vector3(0, -9.4, 18)],
	["reef", Vector3(6, -8.5, 16), Vector3(-6, -10.5, -6)], ["reef2", Vector3(-7, -8.6, 8), Vector3(12, -10.5, -12)], ["arch", Vector3(12, -9, 3), Vector3(24, -10, 12)], ["up", Vector3(4, -11, 8), Vector3(9, -2, -2)], ["meadow", Vector3(-46, -6.5, 14), Vector3(-66, -9.5, 6)], ["kelp", Vector3(-40, -15, -52), Vector3(-58, -14, -66)],
	["wreck", Vector3(52, -17.5, -3), Vector3(67, -21.5, -13)], ["wreck2", Vector3(69.5, -21.4, -14.5), Vector3(69, -21.6, -5)], ["ruins", Vector3(8, -20, -55), Vector3(8, -26, -80)], ["ruins2", Vector3(-6, -24.6, -86), Vector3(14, -25, -74)], ["mouth", Vector3(5, -10, 5), Vector3(0, -9.5, 24)],
	["falls", Vector3(-31, -8.0, 70), Vector3(-54, -11.5, 70)], ["falls2", Vector3(-41, -12.4, 62), Vector3(-50, -9, 76)], ["fallsw", Vector3(-40, -15.8, 68), Vector3(-34, -14.4, 74)], ["crystal", Vector3(-46, -33, 90), Vector3(-26, -42, 97)], ["crystal2", Vector3(-26, -45.5, 88), Vector3(-42, -40, 98)],
	["glow", Vector3(31, -10, 70), Vector3(48, -19, 72)], ["glow2", Vector3(50, -19.2, 76), Vector3(38, -17, 66)], ["ember", Vector3(-4, -52, 91), Vector3(16, -57.5, 92)], ["ember2", Vector3(22, -55, 97), Vector3(4, -55.5, 90)], ["vault", Vector3(-60, -32.4, 103), Vector3(-67, -34, 105)],
	["heart", Vector3(-8, -47, -88), Vector3(14, -50, -74)], ["heart2", Vector3(24, -50, -70), Vector3(4, -46, -82)], ["air", Vector3(0, 1.4, 12), Vector3(0, 4, 60)], ["blue", Vector3(84, -14, -50), Vector3(112, -30, -80)]]


func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.coins = 640
	for z: String in World.NAMES.keys():      # no signs in the way of the view
		Game.story["seen"][z] = true
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: World = main.get("world")
	pl.flat = false
	pl.frozen = true
	pl.scripted = true
	for c: Node in pl.get_children():
		if c is Label:
			(c as Label).visible = false
	for p: Paw in pl.paws:
		p.visible = OS.get_environment("HANDS") != "0"
	while not w.ready_to_play:
		await get_tree().process_frame
	for i: int in 40:
		await get_tree().physics_frame
	VIEWS.append_array(_things(w))
	for v: Array in VIEWS:
		if OS.has_environment("SHOT") and not (v[0] as String) in OS.get_environment("SHOT").split(","):
			continue
		pl.cam.look_at_from_position(v[1], v[2])
		w._zone = ""
		w._cull_t = 0.0
		w._under = not w._under
		w.motes._show = 1.0
		for i: int in 2:
			var p: Paw = pl.paws[i]
			p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), Vector3(-0.22 if i == 0 else 0.22, -0.17, -0.40))
			if v[0] in ["tools", "tools2", "hunt", "spear", "spear2"]:
				p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.35 if v[0] == "tools2" else 0.1, 0, 0)), Vector3(-0.20 if i == 0 else 0.20, -0.20, -0.42))
				var kind: String = {"tools": "detector", "tools2": "scooter", "hunt": "pick", "spear": "spear", "spear2": "spear"}[v[0]]
				if i == 1:
					var g: Gear = null
					for n: Node in get_tree().get_nodes_in_group("gear"):
						if (n as Gear).kind == kind:
							g = n
					if g == null:
						g = Gear.make("spear1" if kind == "spear" else "scoot1")
						g.player = pl
						w.add_child(g)
					if g.state != Gear.HAND:
						for q: Paw in pl.paws:
							if q.gear != null:
								q.gear.to_belt(0 if pl.belt(0) == null else 1)
						g.hold(p, true)
					if v[0] == "spear2" and g.caught.is_empty():      # with a catch on it
						for s: Shoals.Shoal in w.shoals.all:
							if s.kind == "f_parrot":
								g._got([s, 0, s.node.global_position])
								break
				if v[0] == "hunt" and i == 1:
					w.hunt.banner("YOUR HUNT", str(w.hunt.now()["say"]) + "\nThe orange arrow on your left wrist shows the way", Vector3.INF, 7.0)
			if v[0] == "map" and i == 0 and p.held == null:
				var sc: Scroll = Scroll.make_map(1, "reef")
				w.add_child(sc)
				sc.global_position = p.ctrl.global_position
				p.held = sc
				p.grip = true
				sc.take()
			if v[0] == "wrist":
				p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis(Vector3.BACK, 1.75 if i == 0 else -1.75) * Basis(Vector3.UP, PI * 0.5 if i == 0 else -PI * 0.5), Vector3(0.02 if i == 0 else -0.02, 0.06 if i == 0 else -0.09, -0.26))
			p.pos = p.ctrl.global_position
		for i: int in 4 if not v[0] in ["hunt", "tools", "tools2", "spear", "spear2", "map"] else 24:
			await get_tree().process_frame
			pl._carry_all(0.05)
			w._glide(v[1], 1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % v[0])
		print(v[0], " ", w._zone, " under ", w._under, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()


## Close looks at whatever stands where the generator put it.
func _things(w: World) -> Array:
	var out: Array = []
	var near: Callable = func(n: String, p: Vector3, off: Vector3) -> void: out.append([n, p + off, p + Vector3.UP * 0.3])
	near.call("dig", w.hunt.digs[int(Game.story["dig"])].global_position, Vector3(0.9, 1.1, 1.4))
	near.call("clam", (get_tree().get_nodes_in_group("clams")[0] as Node3D).global_position, (get_tree().get_nodes_in_group("clams")[0] as Node3D).global_basis * Vector3(0.6, 0.9, 1.7))
	near.call("captain", w.hunt.captain.global_position, w.hunt.captain.global_basis * Vector3(0.5, 0.9, 1.5))
	for c: String in ["green", "violet", "red"]:
		near.call("heart_" + c, (w.hunt.altars[c] as Node3D).global_position, Vector3(1.5, 0.5, 1.7))
	for n: Node in w.find_children("*", "HandModel", true, false):
		if not n.get_parent() is Paw:   # the demo hands on the help board
			var b: Node3D = n.get_parent().get_parent()
			out.append(["help", b.global_transform * Vector3(0, 1.0, 1.7), b.global_transform * Vector3(0, 0.72, 0)])
	out.append(["stone", w.hunt.stone.global_transform * Vector3(0.5, 1.35, 2.2), w.hunt.stone.global_transform * Vector3(0, 1.0, 0)])
	for n: Node in w.find_children("*", "Museum", true, false):
		if (n as Museum).fish:
			out.append(["wall", (n as Node3D).global_transform * Vector3(0.3, 1.4, 2.6), (n as Node3D).global_transform * Vector3(0, 1.05, 0)])
	out.append(["rock1", World.HOME + Vector3(0.6, 1.5, 0.5), w.hunt.rocks[-1].global_position])
	near.call("rock2", w.hunt.rocks[0].global_position, Vector3(1.2, 1.2, 1.8))
	out.append(["fishy", Vector3(6, -8.5, 16), Vector3(-6, -10.5, -6)])
	for s: Shoals.Shoal in w.shoals.all:
		if not out.any(func(o: Array) -> bool: return o[0] == s.kind):
			near.call(s.kind, s.node.global_position, Vector3(0.9, 0.3, 1.3) * (1.0 + float(s.info["r"])))
	var from: Vector3 = Vector3(6, -8.5, 16)
	var fish: Vector3 = Vector3(-6, -10.5, -6)
	for q: Shoals.Shoal in w.shoals.all:
		for k: int in 12:
			var c: Vector3 = q.node.global_position
			var t: Vector3 = c + Vector3(cos(k * 0.52), 0.15, sin(k * 0.52)) * 3.4
			if q.kind == "f_stripe" and w.shoals._free(t, 0.8) and w.shoals._clear(t, c, 0.5):
				from = t
				fish = c
	out.append(["spear", from, fish])
	out.append(["spear2", out[-1][1], out[-1][2]])
	out.append(["map", World.HOME + Vector3(0, 1.0, 0.5), World.HOME + Vector3(0, 0.6, -10)])
	out.append(["wrist", Vector3(-1, 2.2, 63), Vector3(-1, 1.2, 60)])
	for q: Array in [["t_falls", Vector3(-14, 3.6, 62), Vector3(-24, -1.5, 67)], ["t_glow", Vector3(27, -4, 68), Vector3(40, -14, 73)], ["t_cryst", Vector3(-59, -14, 86), Vector3(-60, -22, 90)], ["t_sea", Vector3(-60, -19, 53), Vector3(-80, -17, 43)], ["isle", Vector3(-30, 2.0, 26), Vector3(4, 6, 50)], ["isle2", Vector3(20, 9, 88), Vector3(-10, 8, 60)], ["reef3", Vector3(26, -8, -14), Vector3(8, -12, -30)], ["reef4", Vector3(-24, -7, -20), Vector3(-10, -11, -34)], ["kelp2", Vector3(-62, -18, -50), Vector3(-46, -16, -70)], ["wreck3", Vector3(80, -18, -24), Vector3(66, -21, -12)], ["mead2", Vector3(-76, -6, -6), Vector3(-58, -11, 14)], ["ruins3", Vector3(22, -22, -90), Vector3(2, -26, -72)]]:
		out.append(q)
	var dg: Vector3 = w.hunt.digs[int(Game.story["dig"])].global_position
	out.append(["tools", dg + Vector3(1.6, 1.5, 2.6), dg])
	out.append(["tools2", dg + Vector3(3.0, 1.8, 6.0), dg + Vector3(0, 0.5, 0)])
	out.append(["hunt", World.HOME + Vector3(0, 1.0, 0.5), World.HOME + Vector3(0, 0.9, -10)])
	near.call("gate", Vector3(8, w.gate_y, -78), Vector3(3.5, 4.0, 9.5))
	near.call("great", w.hunt.gate._great_at, Vector3(3.0, 0.2, 7.5))
	var o: Node3D = null
	for n: Node in get_tree().get_nodes_in_group("ores"):
		if (n as Ore).id == "copper" and w.zone_at((n as Node3D).global_position) == "reef":
			o = n
			break
	near.call("ore", o.global_position, (o as Ore).out * 1.4 + Vector3(0.2, 0.3, 0.2))
	return out
