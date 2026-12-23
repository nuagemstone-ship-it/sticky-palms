extends Node
## Money, health, stars, movement settings and saving. Change numbers here.

signal changed
signal night_changed(on: bool)

const SAVE := "user://stickypalms.json"
var save_path: String = SAVE

## Loot and other loose things: what it is called and what it is worth. Comes with the first robberies.
const ITEMS: Dictionary = {
	"cash": {"name": "Cash", "value": 45}, "coins": {"name": "Coins", "value": 9}, "soda": {"name": "Soda", "value": 3, "eat": 30}, "chips": {"name": "Chips", "value": 4, "eat": 40}, "candy": {"name": "Candy bar", "value": 2, "eat": 25},
	"coconut": {"name": "Coconut", "value": 6, "eat": 50}, "shades": {"name": "Sunglasses", "value": 16}, "radio": {"name": "Radio", "value": 28},
}
## Things you can hold, wear, drop and lose.
const GOODS: Dictionary = {
	"duffel": {"name": "Duffel bag", "kind": "bag", "slots": 40},
	"pistol": {"name": "Pistol", "kind": "gun"}, "smg": {"name": "SMG", "kind": "gun"}, "shotgun": {"name": "Pump shotgun", "kind": "gun", "long": true},
	"rifle": {"name": "Rifle", "kind": "gun", "long": true}, "taser": {"name": "Taser", "kind": "gun"}, "bat": {"name": "Bat", "kind": "gun", "long": true},
}

## How you move and how big you are. Everything here is in real metres and seconds, the way you feel them; the screen in the hideout changes them.
## The middle steps are the owner's own choice after his first test (23 December 2026): slow, low jumps and strong gravity feel real.
const TUNE_DEFAULT: Dictionary = {"jump": 0.90, "push": 0.90, "max_speed": 7.0, "gravity": 12.0, "air": 0.35,
	"arm": 1.0, "friction": 4.0, "keep": 0.35, "snap": 0.55, "turn": 0.0, "size": 0.68}
## Molehaul's numbers, for the tests that check that moving still works exactly as it did there.
const MOLEHAUL: Dictionary = {"jump": 1.15, "push": 1.0, "max_speed": 10.0, "gravity": 8.5, "air": 0.35,
	"arm": 1.0, "friction": 4.0, "keep": 0.35, "snap": 0.55, "turn": 0.0, "size": 1.0}
const TUNE_LIMITS: Dictionary = {
	"jump": [0.6, 2.5, 0.1], "push": [0.6, 1.6, 0.1], "max_speed": [4.0, 18.0, 1.0], "gravity": [4.0, 18.0, 0.5], "air": [0.0, 1.0, 0.05],
	"arm": [0.8, 1.5, 0.1], "friction": [0.5, 10.0, 0.5], "keep": [0.0, 0.8, 0.05], "snap": [0.2, 0.9, 0.05], "turn": [0.0, 1.0, 1.0], "size": [0.45, 1.0, 0.01],
}
const FEEL: Dictionary = {
	"jump": {"jump": [0.70, 0.80, 0.90, 1.05, 1.25]}, "gravity": {"gravity": [8.5, 10.0, 12.0, 14.0, 16.5]},
	"speed": {"max_speed": [5.5, 6.2, 7.0, 8.5, 10.0], "push": [0.80, 0.85, 0.90, 0.95, 1.0]},
	"size": {"size": [0.50, 0.58, 0.68, 0.82, 1.0]},   # how much of the city one real metre is: at 0.68 doors, cars and floors are life-size
}

var cash: int = 0
var health: float = 100.0
var night: bool = false
var m: float = 0.68          ## how much of the city one of your metres is (your size)
var stars: int = 0:          ## how badly the cops want you, 0 to 6
	set(v):
		var more: bool = v > stars
		stars = clampi(v, 0, 6)
		done()
		if more:
			_dirty = 0.01   # written down at once, so pulling the plug doesn't help either
var tune: Dictionary = TUNE_DEFAULT.duplicate()
var facts: Dictionary = {}   ## everything else worth remembering: which places were robbed, what you wear, ...
var here: Array = []         ## where you stopped playing: x, y, z of your head and which way you faced. Empty = a new game.
var saving: bool = true
var gear_saved: Array = []   ## what the city has to put back when the game starts
var worn: Gear = null        ## the duffel bag on your back
var player: Player = null
var crowd: Crowd = null       ## everybody in the city
var law: Law = null           ## the police
var phase: int = 0            ## what the stars look like, see law.gd
var car: Node3D = null       ## your own car, if you have one
var zones: Array[Dictionary] = []      ## for the wrist map: {"at": Vector3, "r": metres}, where cops search and where it is still hot
var spotted: Array[Vector3] = []       ## cops you have really seen
var _dirty: float = -1.0
var _beat: float = 0.0
var _hurt_t: float = 0.0


func _ready() -> void:
	fresh()
	load_game()


## A brand new game: no money, no stars, an empty bag.
func fresh() -> void:
	cash = 0
	health = 100.0
	night = false
	stars = 0
	phase = 0
	zones = [] as Array[Dictionary]
	spotted = [] as Array[Vector3]
	facts = {}
	here = []
	gear_saved = [{"k": "duffel", "s": "back"}]


# --- things ---------------------------------------------------------------

func name_of(id: String) -> String:
	return ITEMS[id]["name"]


func value_of(id: String) -> int:
	return int(ITEMS[id]["value"])


func has_item(id: String) -> bool:
	return ITEMS.has(id)


## Something hits you. With no health left you wake up in the hideout, with less money and without what you carried.
func hurt(amount: float) -> void:
	if player == null or health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_hurt_t = 6.0
	for h: Hand in player.hands:
		h.buzz(clampf(amount / 30.0, 0.35, 1.0), 0.14)
	if health <= 0.0:
		cash -= int(cash * 0.25)
		for n: Node in get_tree().get_nodes_in_group("gear"):   # weapons stay where you fell
			var g: Gear = n
			if g.kind == "gun" and g.state != Gear.LOOSE:
				g.drop(Vector3.ZERO)
		if law != null:
			law.forget()
		stars = 0
		player.wake_up(City.HOME, Player.Why.DIED)
		health = 100.0
	done()


## Caught or dead: everything you were carrying is gone. The bag itself stays yours, empty.
func lose_loot() -> void:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		var g: Gear = n
		if g.kind == "bag" and g.state != Gear.LOOSE:
			g.empty()
	for n: Node in get_tree().get_nodes_in_group("hands"):
		(n as Hand).lose()
	done()


# --- what you can't do while the cops want you (rule 3) ------------------------

func wanted() -> bool:
	return stars > 0


## Turns day into night and back, and you wake up rested. Not with stars.
func sleep() -> bool:
	if wanted():
		return false
	health = 100.0
	set_night(not night)
	return true


## Loot into money. Gives back what you got for it: nothing with stars.
func sell(value: int) -> int:
	if wanted() or value <= 0:
		return 0
	cash += value
	done()
	return value


func set_night(on: bool) -> void:
	night = on
	night_changed.emit(on)
	done()


# --- movement settings ------------------------------------------------------

func feel(what: String) -> int:
	var key: String = (FEEL[what] as Dictionary).keys()[0]
	var steps: Array = FEEL[what][key]
	var best: int = 0
	for i: int in 5:
		if absf(float(steps[i]) - t(key)) < absf(float(steps[best]) - t(key)):
			best = i
	return best


func set_feel(what: String, step: int) -> bool:
	if wanted():
		return false
	for key: String in (FEEL[what] as Dictionary).keys():
		tune[key] = float(FEEL[what][key][clampi(step, 0, 4)])
	resize()
	done()
	return true


func set_turning(smooth: bool) -> bool:
	if wanted():
		return false
	tune["turn"] = 1.0 if smooth else 0.0
	done()
	return true


func t(key: String) -> float:
	return float(tune[key])


## Works out your size again after a setting has changed.
func resize() -> void:
	m = float(tune["size"])


## How big your body is, compared with how it was first built. Your eyes are about 0.78 of your own metres above the ground,
## so your hands always reach it; only a giant has to bend down.
func body() -> float:
	return minf(1.0, 0.78 * m / 0.56)


# --- saving ---------------------------------------------------------------

func done() -> void:
	changed.emit()
	dirty()


func dirty() -> void:
	if _dirty < 0.0:
		_dirty = 0.8


func _process(dt: float) -> void:
	_beat += dt
	if _hurt_t > 0.0:
		_hurt_t -= dt
	elif health < 60.0:   # you catch your breath, but only a snack makes you as good as new
		health = minf(60.0, health + dt * 4.0)
		changed.emit()
	if _beat > (3.0 if wanted() else 20.0):   # where you are is saved too, more often when they are after you
		_beat = 0.0
		dirty()
	if _dirty > 0.0:
		_dirty -= dt
		if _dirty <= 0.0:
			_dirty = -1.0
			save_game()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_inside_tree() and not get_tree().get_nodes_in_group("gear").is_empty():
		_dirty = -1.0
		save_game()


func to_dict() -> Dictionary:
	var g: Array = []
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if not n.is_queued_for_deletion() and not n.has_meta("peg"):   # what hangs on the wall in the hideout is not yours yet
			g.append((n as Gear).to_dict())
	if player != null and is_instance_valid(player) and player.is_inside_tree():
		var p: Vector3 = player.head_pos()
		here = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(player.yaw, 0.01)]
	return {"v": 2, "cash": cash, "health": health, "night": night, "stars": stars, "here": here, "gear": g, "tune": tune, "facts": facts}


func save_game() -> void:
	if not saving:
		return
	var f: FileAccess = FileAccess.open(save_path + ".new", FileAccess.WRITE)   # write next to it first, so a crash can't eat your save
	if f:
		f.store_string(JSON.stringify(to_dict()))
		f.close()
		DirAccess.rename_absolute(save_path + ".new", save_path)


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if d is Dictionary:
		from_dict(d)


func from_dict(d: Dictionary) -> void:
	cash = maxi(0, int(d.get("cash", 0)))
	health = clampf(float(d.get("health", 100.0)), 1.0, 100.0)
	night = bool(d.get("night", false))
	stars = int(d.get("stars", 0))
	facts = d.get("facts", {})
	here = d.get("here", [])
	if here.size() != 4:
		here = []
	var tn: Dictionary = d.get("tune", {})
	for k: String in TUNE_DEFAULT.keys():
		var lim: Array = TUNE_LIMITS[k]
		tune[k] = clampf(float(tn.get(k, TUNE_DEFAULT[k])), float(lim[0]), float(lim[1]))
	resize()
	gear_saved = []
	for g: Variant in d.get("gear", []):
		if g is Dictionary and GOODS.has(str((g as Dictionary).get("k", ""))):
			gear_saved.append(g)
