class_name TrenchMap
extends Node3D
## The paper map of the Midnight Trench: a glowing crystal where you are, the red X on your hunt. Hangs at both diving bells, and a small one in the submarine.

const LO: Vector2 = Vector2(-96, -108)
const SIZE: Vector2 = Vector2(180, 220)      ## metres it shows

var world: World
var player: Player
var wide: float = 1.30
var _me: Node3D
var _pin: Node3D
var _t: float = 0.0


static func make(w: World, p: Player, width: float, frame: bool) -> TrenchMap:
	var m: TrenchMap = TrenchMap.new()
	m.world = w
	m.player = p
	m.wide = width
	m._build(frame)
	return m


func _build(frame: bool) -> void:
	var h: float = wide * SIZE.y / SIZE.x
	if frame:
		var wood: Color = Color(0.36, 0.17, 0.06)
		var m: MeshLib = MeshLib.new()
		m.box(MeshLib.at(Vector3(0, 0, -0.035)), Vector3(wide + 0.10, h + 0.10, 0.05), Color(0.24, 0.11, 0.05))
		for x: float in [-0.5, 0.5]:
			m.box(MeshLib.at(Vector3(x * (wide + 0.16), -0.36, -0.01)), Vector3(0.10, h + 1.02, 0.12), wood)
		for y: float in [-0.5, 0.5]:
			m.box(MeshLib.at(Vector3(0, y * (h + 0.10), -0.005)), Vector3(wide + 0.34, 0.10, 0.12), wood)
		add_child(m.ink(0.010).node())
		Boards.solid(self, Vector3(wide + 0.3, h + 0.2, 0.10), Vector3(0, 0, -0.03))
	else:
		add_child(MeshLib.new().box(MeshLib.at(Vector3(0, 0, -0.012)), Vector3(wide + 0.03, h + 0.03, 0.02), Color(0.62, 0.38, 0.12)).ink(0.004).node())
	var q: MeshInstance3D = MeshInstance3D.new()
	var pm: QuadMesh = QuadMesh.new()
	pm.size = Vector2(wide, h)
	q.mesh = pm
	var mt: StandardMaterial3D = StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_texture = load("res://cave/map_trench.png")
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	q.material_override = mt
	q.position.z = 0.002
	add_child(q)
	var k: float = wide / 1.3
	_pin = Models.node("xmark", Vector3.ZERO, Vector3(PI * 0.5, 0, 0), Vector3.ONE * 0.10 * k)
	add_child(_pin)
	_me = MeshLib.new().crystal(Vector3.ZERO, Vector3.UP, 0.075 * k, 0.022 * k, MeshLib.glow(Color(0.35, 0.95, 0.85), 0.5)).ink(0.004 * k).node()
	add_child(_me)


func at(p: Vector3) -> Vector3:
	var u: Vector2 = (Vector2(p.x, p.z) - LO) / SIZE
	return Vector3((u.x - 0.5) * wide, (0.5 - u.y) * wide * SIZE.y / SIZE.x, 0.018 * wide)


func _process(dt: float) -> void:
	_t -= dt
	if player == null or _t > 0.0:
		return
	_t = 0.25
	if player.head_pos().distance_to(global_position) > 14.0:
		return
	var p: Vector3 = player.head_pos()
	_me.visible = p.y < Trench.TOP
	_me.position = at(p) + Vector3(0, 0, 0.004)
	var g: Vector3 = world.hunt._goal
	_pin.visible = g != Vector3.INF and g.y < Trench.TOP
	if _pin.visible:
		_pin.position = at(g)
