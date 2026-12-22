class_name Looks
extends RefCounted
## Who somebody is on the outside: skin, hair, clothes, bags. Everybody in the city gets a different mix.
## A look is a Dictionary of numbers and colours; row() turns it into what the graphics chip reads.

const PARTS: Array[String] = ["body", "torso_m", "torso_f", "skirt", "dress", "crop", "quiff", "bob", "long", "tail", "afro", "bun", "spikes", "fringe", "beard", "tash", "cap", "straw", "beanie", "copcap", "shades", "glasses", "phone", "hood",
	"bag", "pack", "phones", "cup", "shopping", "belt", "badge", "tie", "collar", "apron"]
const SKIN: Array[String] = ["ffd9bd", "f7c6a0", "e8ad82", "d1905f", "b0713f", "8a5230", "643a22", "f2bd94", "c98655"]
const HAIR: Array[String] = ["1b1512", "2c1d15", "4a2d1b", "6d4222", "a8702f", "d9a441", "efcf76", "b5442a", "8d8a88", "d8d4cd"]
const TOPS: Array[String] = ["f2503f", "ff9330", "ffd23c", "54bf5b", "1fb3a6", "3aa0f0", "3d5bd1", "8c5fe0", "f277b0", "fdf6e8", "2b2f3b", "e8e1d2", "7ed3e8", "c9e265"]
const LOWS: Array[String] = ["2d3f66", "3f5c94", "20232c", "6b6f7a", "c9b183", "8a6a48", "f4efe2", "4d6b4a", "b24a3e", "5a4a7d"]
const SHOES: Array[String] = ["fbf8f0", "23262f", "f0503e", "3a86e8", "8b5a36", "ffcb3a", "e874ab"]


static func pick(a: Array) -> Color:
	return Color(a[randi() % a.size()])


static func any(a: Array) -> String:
	return a[randi() % a.size()]


## A new person for this part of the city.
static func someone(zone: String) -> Dictionary:
	var woman: bool = randf() < 0.5
	var beach: bool = zone == "beach"
	var l: Dictionary = {"woman": woman, "skin": pick(SKIN), "hair": pick(HAIR.slice(0, 8) if randf() < 0.85 else HAIR.slice(8)), "top": pick(TOPS), "two": pick(TOPS), "low": pick(LOWS), "shoe": pick(SHOES), "extra": pick(TOPS),
		"sleeve": 0.42, "leg": 1.0, "pattern": 0, "lips": woman and randf() < 0.7, "belly": clampf(randfn(0.12, 0.28), 0.0, 1.0), "tall": clampf(randfn(0.985 if woman else 1.03, 0.035), 0.92, 1.12), "wide": clampf(randfn(1.0, 0.05), 0.90, 1.16), "head": randf_range(0.97, 1.06)}
	var w: Array[String] = ["body", "torso_f" if woman else "torso_m"]
	w.append(any(["bob", "long", "tail", "bun", "afro", "crop", "long", "tail", "bob"]) if woman else any(["crop", "quiff", "spikes", "fringe", "afro", "crop", "quiff", "tail"]))
	if not woman:
		var r: float = randf()
		if r < 0.24:
			w.append("beard")
		if r > 0.12 and r < 0.40:
			w.append("tash")
	# hats squash big hair, so only on short hair
	if w[2] in ["crop", "fringe", "tail", "long", "bob"] and randf() < (0.45 if beach else 0.22):
		w.append(any(["cap", "straw", "straw"] if beach else ["cap", "cap", "beanie", "straw"]))
		if w[2] == "bob" or w[2] == "long":
			w[2] = "tail"
	if randf() < (0.40 if beach else 0.16):
		w.append("shades")
	elif randf() < 0.14:
		w.append("glasses")
	var style: float = randf()
	if beach:
		if woman and style < 0.55:
			w.append("dress" if style < 0.20 else "skirt")
			l["leg"] = 0.10
		else:
			l["leg"] = randf_range(0.34, 0.50)
			l["low"] = pick(TOPS)
		l["sleeve"] = 0.05 if randf() < 0.55 else 0.40
		l["pattern"] = [0, 1, 3, 3, 6, 2][randi() % 6]
		if randf() < 0.5:
			l["shoe"] = l["skin"]
	elif woman and style < 0.38:
		var dress: bool = style < 0.20
		w.append("dress" if dress else "skirt")
		l["leg"] = 0.08
		l["sleeve"] = [0.06, 0.30, 0.42][randi() % 3]
		l["pattern"] = [0, 0, 1, 3, 2][randi() % 5]
	elif style < 0.56:   # suit or shirt for the office
		l["sleeve"] = 1.05
		l["low"] = pick(["20232c", "2d3f66", "6b6f7a", "c9b183"])
		w.append("collar")
		if randf() < 0.55:
			l["pattern"] = 4
			l["top"] = l["low"]
			l["two"] = Color("fdf6e8")
			if not woman:
				w.append("tie")
				l["extra"] = pick(["f0503e", "3a86e8", "54bf5b", "ffcb3a"])
		else:
			l["pattern"] = 5
			l["two"] = Color("fdf6e8")
	elif style < 0.72:   # hoodie
		w.append("hood")
		l["sleeve"] = 1.05
		l["pattern"] = [0, 6, 7][randi() % 3]
		l["leg"] = 1.0 if randf() < 0.7 else 0.5
	else:
		l["pattern"] = [0, 0, 1, 2, 3, 6, 7, 8][randi() % 8]
		l["leg"] = 1.0 if randf() < 0.55 else randf_range(0.42, 0.56)
	var carry: float = randf()
	if carry < 0.16:
		w.append("pack")
	elif carry < 0.34 and woman:
		w.append("bag")
	elif carry < 0.42:
		w.append("phones")
	l["wear"] = w
	return l


## The clerk behind a counter.
static func clerk() -> Dictionary:
	var l: Dictionary = someone("street")
	var w: Array = l["wear"]
	for x: String in ["pack", "bag", "phones", "tie", "straw", "beanie", "shades", "hood", "dress", "skirt"]:
		w.erase(x)
	w.append("apron")
	l["extra"] = Color("e8503c")
	l["top"] = Color("fdf6e8")
	l["pattern"] = 0
	l["sleeve"] = 0.42
	l["leg"] = 1.0
	return l


## The police of Sticky Palms: light blue shirt, dark trousers, gold star, wide cap.
static func cop() -> Dictionary:
	var l: Dictionary = someone("street")
	var woman: bool = l["woman"]
	var w: Array[String] = ["body", "torso_f" if woman else "torso_m", "tail" if woman else "crop", "copcap", "belt", "badge", "tie", "collar"]
	if randf() < 0.5:
		w.append("shades")
	if not woman and randf() < 0.45:
		w.append("tash")
	l.merge({"wear": w, "top": Color("8fc0ee"), "two": Color("2c3a58"), "low": Color("27324d"), "shoe": Color("15171d"), "extra": Color("27324d"), "sleeve": 0.44, "leg": 1.0, "pattern": 5, "belly": clampf(randfn(0.15, 0.35), 0.0, 1.0)}, true)
	return l


static func has(l: Dictionary, part: String) -> bool:
	return part in (l["wear"] as Array)


## Rows 8 to 15 of what the graphics chip reads about somebody. phone, cup and shopping bag come and go while they do things.
static func row(l: Dictionary, held: String = "") -> PackedFloat32Array:
	var lo: float = 0.0
	var hi: float = 0.0
	var wear: Array = (l["wear"] as Array).duplicate()
	if held != "":
		wear.append(held)
	for p: String in wear:
		var i: int = PARTS.find(p)
		if i < 24:
			lo += pow(2.0, i)
		else:
			hi += pow(2.0, i - 24)
	var o: PackedFloat32Array = PackedFloat32Array([lo, hi, float(l["sleeve"]), float(l["leg"])])
	for q: Array in [["skin", l["belly"]], ["top", 0.0], ["two", l["pattern"]], ["low", 1.0 if l["lips"] else 0.0], ["shoe", 0.0], ["hair", 0.0], ["extra", 0.0]]:
		var c: Color = (l[q[0]] as Color).srgb_to_linear()
		o.append_array(PackedFloat32Array([c.r, c.g, c.b, float(q[1])]))
	return o
