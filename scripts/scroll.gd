class_name Scroll
extends Loose
## A rolled-up treasure map. Take it in your hand and it opens: there is the sea, and a red X on it.
## Let go and it is gone, but the X stays: the orange arrow leads you there.

const WIDE: float = 0.40
const HIGH: float = 0.35

var tier: int = 0               ## 0 to 3: how good the treasure is at least
var from: String = ""           ## where it was found
var owed: bool = false          ## came from the old stone: you get it again if you lose it before you read it
var spot: int = -1              ## which place it shows
var picture: bool = false       ## a picture of the place instead of a map: it stays, and fits in your backpack
var _open: float = 0.0
var _bye: float = -1.0
var _map: Node3D
var _sheet: MeshInstance3D
var _rods: Array[MeshInstance3D] = []


static func make_map(t: int, where: String) -> Scroll:
	var s: Scroll = Scroll.new()
	s.tier = t
	s.from = where
	s.id = ["scroll", "scroll", "scroll2", "scroll3"][clampi(t, 0, 3)]
	return s


## A picture you already looked at once.
static func make_picture(k: int) -> Scroll:
	var s: Scroll = Scroll.new()
	s.spot = k
	s.picture = true
	s.id = "pic_%d" % k
	s.counted = true
	return s


func take() -> void:
	if picture and (spot >= Game.world.hunt.digs.size() or not Game.world.hunt.digs[spot].marked):      # its treasure is gone
		super.take()
		MeshLib.burst(get_parent(), global_position, Vector3.UP, 16, Color(1.0, 0.88, 0.52), 0.016, 1.2, 0.4, 0.9)
		collect()
		return
	if picture and _map == null:
		_unroll()
	if spot < 0:
		spot = Game.world.hunt.new_map(tier, from)
		if spot < 0:      # you have all the pictures there are: it shows a place in the old sea
			spot = Game.world.hunt.new_map(tier, "")
		picture = Game.world.hunt.digs[spot].zone in Trench.ZONES
		if picture:
			id = "pic_%d" % spot
		if owed:
			Game.story["owed"] = 0
		_unroll()
	_bye = -1.0
	super.take()


## Straight into the backpack is not possible: you read it and that is that.
func read_quickly() -> void:
	take()
	_open = 1.0
	in_hand = false
	_bye = 1.6


func let_go(v: Vector3) -> void:
	super.let_go(v)
	_bye = -1.0 if picture else 0.5


func _unroll() -> void:
	Sfx.play("paper", global_position, 0.0)
	_map = Node3D.new()
	_map.top_level = true
	add_child(_map)
	_sheet = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(WIDE, HIGH)
	_sheet.mesh = q
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = load(Game.world.hunt.picture(spot) if picture else "res://cave/map.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_sheet.material_override = m
	_map.add_child(_sheet)
	for i: int in 2:
		var r: MeshInstance3D = Models.node("map_rod")
		r.scale = Vector3.ONE * 0.87
		_map.add_child(r)
		_rods.append(r)
	var d: Vector3 = Game.world.hunt.digs[spot].global_position
	var x: MeshInstance3D = Models.node("xmark", Hunt.map_at(d) * Vector3(WIDE, HIGH, 0) + Vector3(0, 0, 0.008), Vector3(PI * 0.5, 0, 0), Vector3.ONE * 0.045)
	x.name = "X"
	x.visible = not picture
	_sheet.add_child(x)
	var t: Label3D = MeshLib.text("Where is this?" if picture else World.NAMES[Game.world.hunt.digs[spot].zone], 0.044, Color(1.0, 0.90, 0.60))
	t.position = Vector3(0, -0.232, 0.01)
	_map.add_child(t)


func _process(dt: float) -> void:
	if _map == null:
		return
	if _bye >= 0.0:
		_bye -= dt
		if _bye < 0.0:
			MeshLib.burst(get_parent(), _map.global_position, Vector3.UP, 16, Color(1.0, 0.88, 0.52), 0.016, 1.2, 0.4, 0.9)
			collect()
			return
	_open = move_toward(_open, 1.0 if (_bye < 0.0 or _bye > 0.3) and (in_hand or not picture) else 0.0, dt * (2.4 if _bye < 0.0 else 4.0))
	var k: float = smoothstep(0.0, 1.0, _open)
	(get_child(0) as Node3D).visible = _open < 0.12
	_map.visible = _open > 0.03
	var head: Vector3 = Game.world.player.head_pos()
	var at: Vector3 = global_position + Vector3.UP * 0.17
	var to: Vector3 = at - head
	if to.length() > 0.05 and absf(to.normalized().y) < 0.98:
		_map.global_transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP), at)
	_sheet.scale.x = maxf(0.02, k)
	for i: int in 2:
		_rods[i].position = Vector3((-0.5 if i == 0 else 0.5) * WIDE * k, 0, 0.004)
	var x: Node3D = _sheet.get_node("X")
	x.scale = Vector3.ONE * 0.045 * (1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.006))
