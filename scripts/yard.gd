class_name Yard
extends Node3D
## The plate: ground, building, everything lying about, the dummies and who cleans up after them.

const MOST: int = 6               ## whole dummies at the same time
const PIECES: int = 9             ## cut off pieces that may lie about
const ITEMS: Array = [["pistol", "revolver", "smg", "shotgun", "rifle", "nailgun", "launcher", "force"],
	["knife", "machete", "sword", "axe", "bat", "crowbar", "hammer", "pan"], ["grenade", "charge", "thruster", "balloon"]]

var player: Player
var lift: Lift
var how: int = Dummy.STAND
var big: float = 1.0
var again: bool = true            ## finished dummies are replaced by themselves
var jobs: Jobs
var machines: Machines
var tags: Dictionary = {}
var _pads: Array[Vector3] = []
var _pad: int = 0
var _tidy: float = 0.0
var _down: Dictionary = {}
var _label: Dictionary = {}
var ground: StaticBody3D


func _ready() -> void:
	var sky: MeshInstance3D = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 24
	s.rings = 12
	sky.mesh = s
	sky.material_override = Mat.fresh("sky")
	sky.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	ground = _static("world", Mat.ground())
	_static("machines", Mat.solid())
	var far: MeshInstance3D = MeshInstance3D.new()
	far.mesh = Mat.model("skyline")
	far.material_override = Mat.ground()
	add_child(far)
	for i: int in 3:
		for j: int in 3:
			_pads.append(Vector3((j - 1) * 3.4, 0.03, -1.6 - i * 2.8))
	_pads = [_pads[1], _pads[0], _pads[2], _pads[4], _pads[3], _pads[5], _pads[7], _pads[6], _pads[8]]


func _static(n: String, mat: Material) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.friction = 0.9
	b.physics_material_override = pm
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = Mat.model(n)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(m)
	Mat.collide(b, n)
	add_child(b)
	return b


func _exit_tree() -> void:
	for b: BodyMesh in BodyMesh.spares:
		b.free()
	BodyMesh.spares.clear()


func begin(p: Player) -> void:
	player = p
	for i: int in 4:
		BodyMesh.keep_spares()
	for r: int in ITEMS.size():
		var row: Array = ITEMS[r]
		for i: int in row.size():
			_lay(row[i], Vector3((i - (row.size() - 1) / 2.0) * 1.7, 0.0, 9.6 - r * 1.75))
	lift = Lift.new()
	lift.player = p
	lift.position = Vector3(-7.6, 0, -25.0)
	add_child(lift)
	_console()
	_boards()
	_roof()
	jobs = Jobs.new()
	add_child(jobs)
	jobs.position = Vector3(10.6, 0, 6.6)
	jobs.rotation.y = -1.05
	machines = Machines.new()
	machines.yard = self
	machines.player = p
	add_child(machines)
	Sfx.loop("wind", "wind", p.cam, 0.30)
	spawn(1)
	for x: int in 2:
		roof_dummy()


## One weapon on the ground, on its side, handle towards you.
func _lay(id: String, at: Vector3) -> void:
	var i: Item = Item.make(id)
	add_child(i)
	var flat_: bool = i.d.get("hold", "aim") == "fist"
	var b: Basis = Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, PI / 2.0) if not flat_ else Basis(Vector3.UP, 0.0) * Basis(Vector3.BACK, PI / 2.0)
	var len_: float = 0.0
	if flat_:
		len_ = 0.22 if id in ["sword", "bat", "hammer", "crowbar", "axe"] else 0.08
	if id in ["grenade", "thruster", "balloon", "charge"]:
		b = Basis.IDENTITY if id != "thruster" else Basis(Vector3.BACK, PI / 2.0)
	var up: float = {"grenade": 0.055, "charge": 0.02, "balloon": 0.03, "thruster": 0.045, "shotgun": 0.03, "pan": 0.03, "hammer": 0.05}.get(id, 0.028)
	i.home = Transform3D(b, at + Vector3(0.10 if not flat_ else 0.0, up, len_))
	i.has_home = true
	i.global_transform = i.home
	i.sleeping = true
	i.stock = true
	i.shop()


func tag_z(id: String) -> float:
	for r: int in ITEMS.size():
		if (ITEMS[r] as Array).has(id):
			return 9.6 - r * 1.75 + 0.86
	return 0.0


# --- dummies ----------------------------------------------------------------------------

func whole_ones() -> int:
	var n: int = 0
	for d: Dummy in Dummy.all:
		if not d.piece and not d.is_queued_for_deletion():
			n += 1
	return n


func spawn(n: int, at: Vector3 = Vector3.INF) -> Dummy:
	var d: Dummy = null
	for i: int in n:
		while whole_ones() >= MOST:
			if not _remove_oldest(false):
				return d
		var p: Vector3 = at if at != Vector3.INF else _free_pad()
		d = Dummy.make(Transform3D(Basis(Vector3.UP, PI), p + Vector3.UP * (0.35 if at == Vector3.INF else 0.05)), how, big)
		add_child(d)
		Sfx.play("spawn", p, -4.0)
		Fx.dust(p + Vector3.UP * 0.05, 0.7)
	return d


func _free_pad() -> Vector3:
	for k: int in _pads.size():
		_pad = (_pad + 1) % _pads.size()
		var free_: bool = true
		for d: Dummy in Dummy.all:
			if d.middle().distance_to(_pads[_pad]) < 1.5:
				free_ = false
				break
		if free_:
			return _pads[_pad]
	return _pads[_pad]


func _remove_oldest(pieces: bool) -> bool:
	var old: Dummy = null
	for d: Dummy in Dummy.all:
		if d.piece == pieces and not d.kept and d.holders.is_empty() and not d.is_queued_for_deletion() and (old == null or d.age > old.age):
			old = d
	if old == null:
		return false
	remove(old)
	return true


func remove(d: Dummy) -> void:
	Fx.dust(d.middle(), 0.6)
	d.queue_free()
	Dummy.all.erase(d)


## Everything fresh: as many dummies as before, all whole again.
func respawn() -> void:
	var n: int = clampi(whole_ones() - 2, 1, 4)
	clear()
	spawn(n)
	for i: int in 2:
		roof_dummy()


func clear() -> void:
	Fx.clear_nails()
	for d: Dummy in Dummy.all.duplicate():
		remove(d)
	_down.clear()


func roof_dummy() -> void:
	var spots: Array[Vector3] = [Vector3(-1.4, 24.25, -22.6), Vector3(1.4, 24.25, -22.6), Vector3(0.0, 24.30, -20.9)]
	for s: Vector3 in spots:
		var free_: bool = true
		for d: Dummy in Dummy.all:
			if d.middle().distance_to(s) < 1.0:
				free_ = false
		if free_:
			var keep: int = how
			how = Dummy.STAND
			var d: Dummy = spawn(1, s)
			how = keep
			if d != null:
				d.roof = true
			return


func _physics_process(dt: float) -> void:
	_tidy -= dt
	if _tidy > 0.0:
		return
	_tidy = 0.4
	BodyMesh.keep_spares()
	_sweep_up()
	var pieces: int = 0
	for d: Dummy in Dummy.all.duplicate():
		if d.middle().y < -12.0:
			var roof: bool = d.roof
			remove(d)
			if roof:
				roof_dummy()
			elif again and not d.piece and not d.kept and whole_ones() < 3:
				spawn(1)
			continue
		if d.piece:
			pieces += 1
			if d.age > 75.0 and d.holders.is_empty() and _calm_far(d):
				remove(d)
		elif d.life <= 0.0 and not d.kept:
			var id: int = d.get_instance_id()
			_down[id] = float(_down.get(id, 0.0)) + 0.4
			if again and d.holders.is_empty() and float(_down[id]) > (16.0 if _calm_far(d) else 40.0):
				_down.erase(id)
				var roof: bool = d.roof
				remove(d)
				if roof:
					roof_dummy()
				else:
					spawn(1)
	while pieces > PIECES - Pace.spare and _remove_oldest(true):
		pieces -= 1


## Magazines, shells and organs on the ground: the oldest go first.
func _sweep_up() -> void:
	var loose: Array[Item] = []
	for i: Item in Item.all:
		if not i.stock and i.state == Item.LOOSE and not i.freeze and not i.is_queued_for_deletion():
			loose.append(i)
	if loose.size() > 22 - Pace.spare * 2:
		loose.sort_custom(func(a: Item, b: Item) -> bool: return a.idle > b.idle)
		for i: int in loose.size() - 22 + Pace.spare * 2:
			loose[i].queue_free()


func _calm_far(d: Dummy) -> bool:
	return player == null or player.head_pos().distance_to(d.middle()) > 3.0


# --- the desk in front of the dummies --------------------------------------------------------

func _desk(at: Vector3, turn: float, keys: Array, width: float = 1.0) -> Node3D:
	var c: StaticBody3D = StaticBody3D.new()
	c.collision_layer = 1
	c.collision_mask = 0
	var m: MeshInstance3D = Mat.node("console")
	m.rotation.y = PI                 # the low side is yours
	c.add_child(m)
	Mat.collide(c, "console", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	c.position = at
	c.rotation.y = turn
	c.scale = Vector3.ONE
	add_child(c)
	for i: int in keys.size():
		var k: Array = keys[i]
		var b: Push = Push.make(k[0], "button" if k[2] else "button_grey", 1.25, 0.044)
		var x: float = (i - (keys.size() - 1) / 2.0) * (1.68 / keys.size()) * width
		b.position = Vector3(x, 0.792, -0.035)
		b.rotation.x = deg_to_rad(23.0)
		c.add_child(b)
		b.pressed.connect(k[1])
		_label[k[0]] = b.label
	return c


func _console() -> void:
	_desk(Vector3(0, 0, 3.1), 0.0, [
		["+1", func() -> void: spawn(1), true],
		["RESPAWN", respawn, true],
		["CLEAR", clear, true],
		["STAND", _next_mode, false],
		["SIZE M", _next_size, false],
		["AUTO ON", _next_auto, false]])


func _next_mode() -> void:
	how = (how + 1) % 3
	(_label["STAND"] as Label3D).text = ["LIMP", "STAND", "WALK"][how]
	for d: Dummy in Dummy.all:
		if not d.piece and not d.kept and not d.roof:
			d.mode = how
			d.wake()


func _next_size() -> void:
	big = {1.0: 1.6, 1.6: 0.7, 0.7: 1.0}[big]
	(_label["SIZE M"] as Label3D).text = {1.0: "SIZE M", 1.6: "SIZE L", 0.7: "SIZE S"}[big]


func _next_auto() -> void:
	again = not again
	(_label["AUTO ON"] as Label3D).text = "AUTO ON" if again else "AUTO OFF"


func _roof() -> void:
	var up: Push = Push.make("LIFT UP", "button", 1.5, 0.05)
	_post(up, Vector3(-9.3, 0, -23.2), 0.0)
	up.pressed.connect(func() -> void: lift.call_to(lift.position.y < 12.0))
	var down: Push = Push.make("LIFT", "button", 1.5, 0.05)
	_post(down, Vector3(-5.2, 24.17, -23.5), 0.0)
	down.pressed.connect(func() -> void: lift.call_to(lift.position.y < 12.0))
	var more: Push = Push.make("DUMMY", "button", 1.5, 0.05)
	_post(more, Vector3(2.6, 24.17, -22.7), 0.0)
	more.pressed.connect(roof_dummy)


## A button on a short post.
func _post(b: Push, at: Vector3, turn: float) -> void:
	var c: StaticBody3D = StaticBody3D.new()
	c.collision_layer = 1
	c.collision_mask = 0
	c.add_child(Mat.node("lever_base"))
	Mat.collide(c, "lever_base")
	c.position = at
	c.rotation.y = turn
	add_child(c)
	b.position = Vector3(0, 0.852, 0)
	if b.label != null:             # the words stand on the front of the post
		b.label.position = Vector3(0, -0.20, 0.117)
		b.label.rotation = Vector3.ZERO
	c.add_child(b)


# --- the settings board ------------------------------------------------------------------------

func _boards() -> void:
	var b: Settings = Settings.new()
	add_child(b)
	b.position = Vector3(-10.6, 0, 6.6)
	b.rotation.y = 1.05
	_controls()


const CONTROLS: Array = [
	["PUSH OFF THE GROUND", "MOVE AND JUMP"], ["GRIP", "HOLD, CLIMB, PULL APART"], ["TRIGGER", "SHOOT, PULL THE PIN"],
	["A / X", "DROP THE MAGAZINE"], ["GRIP AT YOUR BELLY", "NEW MAGAZINE"], ["LET GO AT HIP / SHOULDER", "PUT A WEAPON AWAY"],
	["TAP B", "SLOW MOTION"], ["LEFT WRIST OR TAP Y", "X-RAY"], ["HOLD B OR Y", "BACK TO THE START"]]


## What every button does, right where you start.
func _controls() -> void:
	var s: StaticBody3D = StaticBody3D.new()
	s.collision_layer = 1
	s.collision_mask = 0
	s.add_child(Mat.node("board"))
	Mat.collide(s, "board")
	add_child(s)
	s.position = Vector3(-5.2, 0, 14.0)
	s.rotation.y = 1.36
	for k: int in 2:                 # two texts, not eighteen: every text is something more to draw
		var l: Label3D = Mat.text("\n".join(CONTROLS.map(func(r: Array) -> String: return r[k])), 0.072)
		l.line_spacing = 46.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if k == 0 else HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector3(-0.05 if k == 0 else 0.07, 1.365, 0.055)
		l.visibility_range_end = 14.0
		if k == 0:
			l.modulate = Color(0.93, 0.66, 0.30)
		s.add_child(l)
