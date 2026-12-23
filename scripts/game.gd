extends Node
## Money, levels, what you own, tuning and saving. Change prices, values and what the shop sells here.

signal changed
signal sold(id: String, value: int)
signal bought(id: String)
signal leveled(level: int)
signal restarted
signal picked(id: String, count: int)        ## something went into your bag or hand for the first time
signal discovered(zone: String)

const SAVE := "user://reefhaul.json"

## Loose things. Ores also come small ("copper_s") and big ("copper_b").
const ITEMS: Dictionary = {
	"pebble": {"name": "Pebble", "value": 2, "color": Color(0.72, 0.66, 0.58)},
	"smooth": {"name": "River stone", "value": 4, "color": Color(0.42, 0.62, 0.68)},
	"geode": {"name": "Geode", "value": 12, "color": Color(0.95, 0.60, 0.78)},
	"copper": {"name": "Copper", "value": 6, "color": Color(0.92, 0.52, 0.28)},
	"iron": {"name": "Iron", "value": 9, "color": Color(0.55, 0.62, 0.76)},
	"amber": {"name": "Amber", "value": 12, "color": Color(1.0, 0.62, 0.18)},
	"gold": {"name": "Gold", "value": 24, "color": Color(1.0, 0.78, 0.18)},
	"frost": {"name": "Frostquartz", "value": 30, "color": Color(0.25, 0.78, 0.98)},
	"opal": {"name": "Mint opal", "value": 60, "color": Color(0.36, 0.86, 0.42)},
	"ruby": {"name": "Ruby", "value": 95, "color": Color(0.95, 0.28, 0.24)},
	"star": {"name": "Starheart", "value": 150, "color": Color(0.55, 0.28, 0.95)},
	"moon": {"name": "Moonstone", "value": 230, "color": Color(0.95, 0.91, 1.0)},
	"aurora": {"name": "Aurora crystal", "value": 320, "color": Color(0.24, 0.95, 0.80)},
	# treasure: comes in one size, and one of each belongs on the shelf in camp
	"shell_a": {"name": "Fan shell", "value": 12, "color": Color(1.0, 0.69, 0.63), "rare": 0}, "shell_b": {"name": "Snail shell", "value": 16, "color": Color(0.78, 0.63, 1.0), "rare": 0},
	"bottle": {"name": "Message in a bottle", "value": 22, "color": Color(0.37, 0.84, 0.63), "rare": 0}, "duck": {"name": "Bath duck", "value": 35, "color": Color(1.0, 0.85, 0.18), "rare": 0},
	"anchor": {"name": "Little anchor", "value": 40, "color": Color(1.0, 0.79, 0.24), "rare": 0}, "compass": {"name": "Old compass", "value": 55, "color": Color(0.85, 0.60, 0.23), "rare": 1},
	"vase": {"name": "Painted vase", "value": 70, "color": Color(0.85, 0.44, 0.23), "rare": 1}, "teapot": {"name": "Teapot", "value": 80, "color": Color(0.90, 0.94, 1.0), "rare": 1},
	"spyglass": {"name": "Spyglass", "value": 90, "color": Color(0.85, 0.60, 0.23), "rare": 1}, "ring": {"name": "Ruby ring", "value": 110, "color": Color(1.0, 0.79, 0.24), "rare": 1},
	"pearl": {"name": "Pearl", "value": 90, "color": Color(1.0, 0.95, 0.98), "rare": 1}, "musicbox": {"name": "Music box", "value": 130, "color": Color(0.70, 0.30, 0.45), "rare": 2},
	"doubloons": {"name": "Gold coins", "value": 150, "color": Color(1.0, 0.79, 0.24), "rare": 2}, "mask": {"name": "Jade mask", "value": 180, "color": Color(0.22, 0.78, 0.69), "rare": 2},
	"goblet": {"name": "Golden goblet", "value": 210, "color": Color(1.0, 0.79, 0.24), "rare": 2}, "amulet": {"name": "Sea amulet", "value": 260, "color": Color(0.29, 1.0, 0.69), "rare": 3},
	"trident": {"name": "Golden trident", "value": 320, "color": Color(1.0, 0.79, 0.24), "rare": 3}, "crown": {"name": "Sunken crown", "value": 450, "color": Color(1.0, 0.79, 0.24), "rare": 3},
	# fish: caught with the speargun
	"f_sprat": {"name": "Silver sprat", "value": 6, "color": Color(0.72, 0.88, 0.98)}, "f_stripe": {"name": "Stripefish", "value": 11, "color": Color(1.0, 0.80, 0.22)},
	"f_sunny": {"name": "Sunfin", "value": 15, "color": Color(1.0, 0.55, 0.50)}, "f_puffer": {"name": "Puffer", "value": 34, "color": Color(0.98, 0.74, 0.34)},
	"f_parrot": {"name": "Parrotfish", "value": 38, "color": Color(0.24, 0.80, 0.74)}, "f_bass": {"name": "Kelp bass", "value": 26, "color": Color(0.62, 0.74, 0.36)},
	"f_lantern": {"name": "Lanternfish", "value": 44, "color": Color(0.56, 1.0, 0.92)}, "f_grouper": {"name": "Grouper", "value": 95, "color": Color(0.88, 0.44, 0.30)},
	"f_moon": {"name": "Moonfish", "value": 160, "color": Color(0.82, 0.76, 1.0)}, "f_gold": {"name": "Goldfin", "value": 400, "color": Color(1.0, 0.80, 0.24)},
	"f_jewel": {"name": "Jewel sprat", "value": 28, "color": Color(0.24, 0.74, 1.0)}, "f_hatchet": {"name": "Hatchetfish", "value": 52, "color": Color(0.80, 0.88, 0.96)}, "f_ribbon": {"name": "Ribbonfish", "value": 120, "color": Color(1.0, 0.44, 0.46)},
	"f_ghost": {"name": "Ghost ray", "value": 140, "color": Color(0.84, 0.92, 1.0)}, "f_angler": {"name": "Lampfish", "value": 180, "color": Color(0.50, 0.38, 0.72)},
	# music shells: they go straight to the shell player in camp
	"tune_0": {"name": "Music shell", "value": 0, "color": Color(1.0, 0.48, 0.54)}, "tune_1": {"name": "Music shell", "value": 0, "color": Color(1.0, 0.72, 0.30)}, "tune_2": {"name": "Music shell", "value": 0, "color": Color(0.42, 0.88, 0.63)}, "tune_3": {"name": "Music shell", "value": 0, "color": Color(0.35, 0.69, 1.0)}, "tune_4": {"name": "Music shell", "value": 0, "color": Color(0.69, 0.50, 1.0)}, "tune_5": {"name": "Music shell", "value": 0, "color": Color(1.0, 0.88, 0.44)},
	"kingscale": {"name": "Scale of the King", "value": 2500, "color": Color(1.0, 0.72, 0.26)},
	# treasure maps, and the rock you find them in
	"scroll": {"name": "Treasure scroll", "value": 0, "color": Color(1.0, 0.90, 0.66)}, "scroll2": {"name": "Silver scroll", "value": 0, "color": Color(0.82, 0.90, 1.0)},
	"scroll3": {"name": "Golden scroll", "value": 0, "color": Color(1.0, 0.82, 0.30)}, "scrollrock": {"name": "Rock", "value": 0, "color": Color(0.80, 0.70, 0.54)},
	# the four hearts that open the gate in the Sunken City
	"heart_gold": {"name": "Golden heart", "value": 0, "color": Color(1.0, 0.80, 0.30)}, "heart_green": {"name": "Green heart", "value": 0, "color": Color(0.40, 1.0, 0.62)},
	"heart_violet": {"name": "Violet heart", "value": 0, "color": Color(0.76, 0.52, 1.0)}, "heart_red": {"name": "Red heart", "value": 0, "color": Color(1.0, 0.42, 0.28)},
}
const TREASURE: Array[String] = ["shell_a", "shell_b", "bottle", "duck", "anchor", "compass", "vase", "teapot", "spyglass", "ring", "pearl", "musicbox", "doubloons", "mask", "goblet", "amulet", "trident", "crown"]
const FISH: Array[String] = ["f_sprat", "f_stripe", "f_sunny", "f_bass", "f_puffer", "f_parrot", "f_lantern", "f_grouper", "f_moon", "f_gold", "f_jewel", "f_hatchet", "f_ribbon", "f_ghost", "f_angler"]
## How likely common, good, rare and royal finds are in each place.
const LUCK: Dictionary = {"reef": [0.70, 0.27, 0.03, 0.0], "meadow": [0.58, 0.34, 0.08, 0.0], "cove": [0.80, 0.20, 0.0, 0.0], "kelp": [0.36, 0.44, 0.17, 0.03], "wreck": [0.18, 0.42, 0.33, 0.07], "ruins": [0.12, 0.36, 0.38, 0.14],
	"falls": [0.35, 0.45, 0.17, 0.03], "glow": [0.25, 0.42, 0.27, 0.06], "crystal": [0.10, 0.36, 0.40, 0.14], "ember": [0.05, 0.30, 0.45, 0.20], "vault": [0.0, 0.20, 0.45, 0.35], "heart": [0.0, 0.15, 0.45, 0.40],
	"star": [0.05, 0.35, 0.45, 0.15], "bones": [0.0, 0.30, 0.50, 0.20], "vents": [0.0, 0.25, 0.50, 0.25], "hollow": [0.0, 0.30, 0.50, 0.20], "light": [0.0, 0.25, 0.50, 0.25], "dock": [0.0, 0.35, 0.45, 0.20], "abyss": [0.0, 0.10, 0.45, 0.45], "song": [0.0, 0.0, 0.40, 0.60]}
const SIZE: Dictionary = {"s": 0.5, "b": 1.8}   ## small and big pieces, compared with a normal one
## hp = hits from a stone pickaxe, tier = how good a pickaxe it needs, sound = what it sounds like
const ORES: Dictionary = {
	"copper": {"hp": 5.0, "tier": 1, "sound": "hit_rock"}, "iron": {"hp": 6.0, "tier": 1, "sound": "hit_metal"},
	"amber": {"hp": 5.0, "tier": 1, "sound": "hit_wood"}, "gold": {"hp": 9.0, "tier": 2, "sound": "hit_metal"},
	"frost": {"hp": 9.0, "tier": 2, "sound": "hit_glass"}, "opal": {"hp": 14.0, "tier": 3, "sound": "hit_glass"},
	"ruby": {"hp": 16.0, "tier": 3, "sound": "hit_glass"}, "star": {"hp": 22.0, "tier": 4, "sound": "hit_glass"},
	"moon": {"hp": 26.0, "tier": 4, "sound": "hit_glass"},
	"aurora": {"hp": 24.0, "tier": 4, "sound": "hit_glass"},
	"scrollrock": {"hp": 5.0, "tier": 1, "sound": "hit_rock"},      # any pickaxe will do
	"heart_green": {"hp": 14.0, "tier": 2, "sound": "hit_glass"}, "heart_violet": {"hp": 22.0, "tier": 3, "sound": "hit_glass"}, "heart_red": {"hp": 26.0, "tier": 3, "sound": "hit_glass"},
}
## Everything the shop sells. kind "up" is bought once; the rest are real things you can buy as often as you like.
const GOODS: Dictionary = {
	"pick1": {"name": "Stone pickaxe", "cost": 25, "info": "copper, iron, amber", "kind": "pick", "model": "pick_1", "damage": 1.0, "tier": 1},
	"pick2": {"name": "Iron pickaxe", "cost": 300, "info": "gold, frostquartz", "kind": "pick", "model": "pick_2", "damage": 1.7, "tier": 2},
	"pick3": {"name": "Crystal pickaxe", "cost": 500, "info": "opal, ruby", "kind": "pick", "model": "pick_3", "damage": 2.8, "tier": 3},
	"pick4": {"name": "Starheart pickaxe", "cost": 1200, "info": "breaks everything", "kind": "pick", "model": "pick_4", "damage": 4.6, "tier": 4},
	"bag1": {"name": "Backpack", "cost": 40, "info": "holds 40", "kind": "bag", "model": "bag_1", "slots": 40},
	"bag2": {"name": "Big backpack", "cost": 200, "info": "holds 80", "kind": "bag", "model": "bag_2", "slots": 80},
	"bag3": {"name": "Expedition pack", "cost": 450, "info": "holds 150", "kind": "bag", "model": "bag_3", "slots": 150},
	"bag4": {"name": "Giant pack", "cost": 1000, "info": "holds 300", "kind": "bag", "model": "bag_4", "slots": 300},
	"boom1": {"name": "Dynamite", "cost": 40, "info": "trigger lights it. RUN!", "kind": "boom", "model": "dynamite", "reach": 3.4},
	"boom2": {"name": "Big boom", "cost": 150, "info": "clears a whole room", "kind": "boom", "model": "dynamite", "reach": 7.0, "size": 1.6},
	"hook": {"name": "Hookshot", "cost": 800, "info": "trigger pulls you there", "kind": "hook", "model": "hook"},
	"drill": {"name": "Rock drill", "cost": 2500, "info": "hold trigger, melts ore", "kind": "drill", "model": "drill", "damage": 0.75, "tier": 4},
	"lamp1": {"name": "Bright headlamp", "cost": 100, "info": "light reaches further", "kind": "up", "up": "lamp", "step": 1, "model": "lantern"},
	"lamp2": {"name": "Sun lamp", "cost": 500, "info": "lights up whole caves", "kind": "up", "up": "lamp", "step": 2, "model": "lamp_gem"},
	"detect1": {"name": "Metal detector", "cost": 60, "info": "finds treasure scrolls", "kind": "detector", "model": "detector", "reach": 11.0},
	"detect2": {"name": "Deep detector", "cost": 450, "info": "beeps from 24 m away", "kind": "detector", "model": "detector_2", "reach": 24.0},
	"spear1": {"name": "Speargun", "cost": 60, "info": "trigger shoots, 14 m", "kind": "spear", "model": "speargun", "reach": 14.0, "most": 1, "speed": 30.0},
	"spear2": {"name": "Long speargun", "cost": 650, "info": "24 m, three at once", "kind": "spear", "model": "speargun_2", "reach": 24.0, "most": 3, "speed": 44.0},
	"net": {"name": "Hand net", "cost": 40, "info": "live fish for the aquarium", "kind": "net", "model": "handnet"},
	"scoot1": {"name": "Sea scooter", "cost": 350, "info": "hold trigger, it pulls you", "kind": "scooter", "model": "scooter", "speed": 9.5},
	"scoot2": {"name": "Turbo scooter", "cost": 1100, "info": "hold on tight", "kind": "scooter", "model": "scooter_2", "speed": 15.0},
	"fins1": {"name": "Swim fins", "cost": 180, "info": "stronger strokes", "kind": "up", "up": "fins", "step": 1, "model": "fins"},
	"fins2": {"name": "Shark fins", "cost": 700, "info": "even stronger strokes", "kind": "up", "up": "fins", "step": 2, "model": "fins_2"},
	"glider": {"name": "Leaf glider", "cost": 400, "info": "in the air: both grips, arms wide", "kind": "up", "up": "glider", "step": 1, "model": "leaf"},
	"statue": {"name": "Golden whale", "cost": 10000, "info": "stands in your camp", "kind": "up", "up": "statue", "step": 1, "model": "statue"},
}
## The tabs of the shop: the level you need, and what it unlocks.
const SHOP: Array = [
	[1, ["pick1", "spear1", "detect1", "net"]], [2, ["pick2", "bag2", "fins1"]], [4, ["scoot1", "lamp1", "boom1"]],
	[6, ["pick3", "bag3", "detect2"]], [9, ["hook", "spear2", "fins2"]], [12, ["pick4", "bag4", "scoot2"]], [16, ["drill", "boom2", "statue"]],
]
const PICKS: Array[String] = ["", "pick1", "pick2", "pick3", "pick4"]

## Movement feel. These are the starting values; the board in camp changes them in-game.
## snap = how early a paw lets go once your push slows down. keep = speed carried from push to push.
const TUNE_DEFAULT: Dictionary = {"jump": 1.15, "push": 1.0, "max_speed": 10.0, "gravity": 8.5, "air": 0.35,
	"arm": 1.0, "friction": 4.0, "keep": 0.35, "snap": 0.55, "turn": 0.0}
const TUNE_LIMITS: Dictionary = {
	"jump": [0.8, 2.5, 0.1], "push": [0.6, 1.6, 0.1], "max_speed": [4.0, 18.0, 1.0], "gravity": [4.0, 14.0, 0.5], "air": [0.0, 1.0, 0.05],
	"arm": [0.8, 1.5, 0.1], "friction": [0.5, 10.0, 0.5], "keep": [0.0, 0.8, 0.05], "snap": [0.2, 0.9, 0.05], "turn": [0.0, 1.0, 1.0],
}
## The board in camp only shows these, in five steps each.
const FEEL: Dictionary = {
	"jump": {"jump": [0.9, 1.0, 1.15, 1.35, 1.6]}, "gravity": {"gravity": [6.0, 7.0, 8.5, 10.0, 12.0]},
	"speed": {"max_speed": [7.0, 8.5, 10.0, 12.0, 15.0], "push": [0.90, 0.95, 1.0, 1.06, 1.12]},
}
const UPS: Dictionary = {"lamp": 0, "fins": 0, "glider": 0, "statue": 0}
## Where you are in the adventure. hearts: 0 not found, 1 you have it, 2 on its stone in the Sunken City.
const STORY: Dictionary = {"hunt": 0, "count": 0, "dig": -1, "gate": false, "won": false, "hearts": {}, "shelf": {}, "seen": {}, "chests": {}, "deep": {}, "found": 0, "maps": [], "ask": {}, "owed": 0, "wall": {}}

var coins: int = 0
var level: int = 1
var ups: Dictionary = UPS.duplicate()
var story: Dictionary = STORY.duplicate(true)
var world: World = null
var tune: Dictionary = TUNE_DEFAULT.duplicate()
var saving: bool = true
var gear_saved: Array = []   ## what the world has to put back when the game starts
var worn: Gear = null        ## the backpack on your back
var _dirty: float = -1.0


func _ready() -> void:
	fresh()
	load_game()


func fresh() -> void:
	coins = 0
	level = 1
	ups = UPS.duplicate()
	story = STORY.duplicate(true)
	gear_saved = [{"k": "bag1", "s": "back"}, {"k": "pick1", "s": "belt1"}, {"k": "detect1", "s": "belt0"}]


# --- what things are worth ------------------------------------------------

func base_id(id: String) -> String:
	if id.begins_with("pic_"):      # a picture scroll knows which place it shows: pic_12
		return "scroll"
	return id if TREASURE.has(id) or FISH.has(id) else id.trim_suffix("_s").trim_suffix("_b")


func name_of(id: String) -> String:
	var n: String = ITEMS[base_id(id)]["name"]
	if TREASURE.has(id):
		return n
	return "Small " + n.to_lower() if id.ends_with("_s") else ("Big " + n.to_lower() if id.ends_with("_b") else n)


func color_of(id: String) -> Color:
	return ITEMS[base_id(id)]["color"]


func value_of(id: String) -> int:
	if TREASURE.has(id) or FISH.has(id) or id.begins_with("heart_"):
		return int(ITEMS[id]["value"])
	var k: float = float(SIZE["s"]) if id.ends_with("_s") else (float(SIZE["b"]) if id.ends_with("_b") else 1.0)
	return maxi(1, roundi(float(ITEMS[base_id(id)]["value"]) * k))


func has_item(id: String) -> bool:
	return ITEMS.has(base_id(id))


# --- levels and the shop --------------------------------------------------

func up(kind: String) -> int:
	return int(ups[kind])


func fins() -> float:
	return [1.0, 1.35, 1.75][up("fins")]


func level_cost(from: int = -1) -> int:
	var l: float = float(level if from < 0 else from)
	return int(roundf(30.0 * pow(l, 1.5) / 5.0)) * 5


func needs(id: String) -> int:
	for tab: Array in SHOP:
		if (tab[1] as Array).has(id):
			return int(tab[0])
	return 1


func owned(id: String) -> bool:
	return GOODS[id]["kind"] == "up" and up(GOODS[id]["up"]) >= int(GOODS[id]["step"])


## How good your best pickaxe is, wherever it lies.
func best_tier() -> int:
	var best: int = 0
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).kind == "pick":
			best = maxi(best, int((n as Gear).info["tier"]))
	return best


func can_buy(id: String) -> bool:
	return level >= needs(id) and coins >= int(GOODS[id]["cost"]) and not owned(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	coins -= int(GOODS[id]["cost"])
	if GOODS[id]["kind"] == "up":
		ups[GOODS[id]["up"]] = maxi(up(GOODS[id]["up"]), int(GOODS[id]["step"]))
	bought.emit(id)
	done()
	return true


func level_up() -> bool:
	if coins < level_cost():
		return false
	coins -= level_cost()
	level += 1
	leveled.emit(level)
	done()
	return true


func sell_one(id: String, count: int = 1) -> void:
	coins += value_of(id) * count
	sold.emit(id, value_of(id) * count)
	done()


## Starts over: no money, level 1, only the starter backpack. Your movement settings stay.
func restart() -> void:
	fresh()
	restarted.emit()
	done()


# --- movement tuning ------------------------------------------------------

func nudge(key: String, dir: float) -> void:
	var lim: Array = TUNE_LIMITS[key]
	tune[key] = clampf(snappedf(float(tune[key]) + dir * float(lim[2]), 0.01), float(lim[0]), float(lim[1]))
	done()


## Which of the five steps a setting is on.
func feel(what: String) -> int:
	var key: String = (FEEL[what] as Dictionary).keys()[0]
	var steps: Array = FEEL[what][key]
	var best: int = 0
	for i: int in 5:
		if absf(float(steps[i]) - t(key)) < absf(float(steps[best]) - t(key)):
			best = i
	return best


func set_feel(what: String, step: int) -> void:
	step = clampi(step, 0, 4)
	for key: String in (FEEL[what] as Dictionary).keys():
		tune[key] = float(FEEL[what][key][step])
	done()


func reset_tune() -> void:
	tune = TUNE_DEFAULT.duplicate()
	done()


func t(key: String) -> float:
	return float(tune[key])


# --- saving ---------------------------------------------------------------

func done() -> void:
	changed.emit()
	dirty()


func dirty() -> void:
	if _dirty < 0.0:
		_dirty = 0.8   # save shortly after, not once per ore


## The first time you come somewhere it gets its name written down.
func saw_place(z: String) -> void:
	if z == "blue" or (story["seen"] as Dictionary).has(z):
		return
	story["seen"][z] = true
	if z != "cove":
		coins += 15
	discovered.emit(z)
	done()


## Something you hold for the first time counts for the hunt you are on.
func pick_up(l: Loose) -> void:
	if not l.counted:
		l.counted = true
		if ITEMS[base_id(l.id)].has("rare"):
			story["found"] += 1
		picked.emit(base_id(l.id), l.count)


func is_fish(id: String) -> bool:
	return FISH.has(id)


func is_treasure(id: String) -> bool:
	return TREASURE.has(id)


## What lies buried in a place. Things you never found come up more often.
func treasure_for(zone: String, at_least: int = 0) -> String:
	var luck: Array = LUCK.get(zone, LUCK["reef"])
	var r: float = randf()
	var tier: int = 0
	for i: int in 4:
		if r < float(luck[i]):
			tier = i
			break
		r -= float(luck[i])
	tier = maxi(tier, at_least)
	var all: Array[String] = []
	var fresh_: Array[String] = []
	for t_: String in TREASURE:
		if int(ITEMS[t_]["rare"]) == tier and t_ != "pearl":
			all.append(t_)
			if not (story["shelf"] as Dictionary).has(t_):
				fresh_.append(t_)
	return fresh_.pick_random() if not fresh_.is_empty() and randf() < 0.65 else all.pick_random()


func _process(dt: float) -> void:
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
		if not n.is_queued_for_deletion():
			g.append((n as Gear).to_dict())
	return {"v": 3, "coins": coins, "level": level, "ups": ups, "gear": g, "tune2": tune, "story": story}


func save_game() -> void:
	if not saving:
		return
	var f: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict()))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary:
		from_dict(d)


func from_dict(d: Dictionary) -> void:
	coins = maxi(0, int(d.get("coins", 0)))
	var tn: Dictionary = d.get("tune2", {})
	for k: String in TUNE_DEFAULT.keys():
		var lim: Array = TUNE_LIMITS[k]
		tune[k] = clampf(float(tn.get(k, TUNE_DEFAULT[k])), float(lim[0]), float(lim[1]))
	level = clampi(int(d.get("level", 1)), 1, 999)
	var u: Dictionary = d.get("ups", {})
	for k: String in UPS.keys():
		ups[k] = clampi(int(u.get(k, 0)), 0, 2)
	var st: Dictionary = d.get("story", {})
	for k: String in STORY.keys():
		if st.has(k):
			story[k] = st[k]
	for k: String in ["hunt", "count", "dig", "found", "owed"]:
		story[k] = int(story[k])
	if int(d.get("v", 2)) < 3:      # the hunts were numbered differently before the scrolls and the fish came
		var was: int = int(story["hunt"])
		story["hunt"] = [0, 2, 3, 5, 7, 8, 9, 10, 11, 12, 14, 15, 16, 17, 18, 19][was] if was < 16 else was + 4
		story["count"] = 0
	var maps: Array = []
	for m: Variant in story["maps"]:
		if m is Array and (m as Array).size() >= 2:
			maps.append([int(m[0]), int(m[1])])
	story["maps"] = maps
	gear_saved = []
	for g: Variant in d.get("gear", []):
		if g is Dictionary and GOODS.has(str((g as Dictionary).get("k", ""))):
			gear_saved.append(g)
