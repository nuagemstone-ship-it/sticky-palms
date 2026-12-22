class_name Fonts
extends RefCounted
## The clean font of every screen in the game (Inter), and helpers for numbers.

static var _f: Dictionary = {}


static func font(weight: int = 600) -> Font:
	var w: int = 700 if weight >= 700 else 500
	if not _f.has(w):
		_f[w] = load("res://fonts/inter_%d.woff2" % w)
	return _f[w]


static func label(s: String, size: float, c: Color = Color.WHITE, weight: int = 500) -> Label3D:
	var l: Label3D = Label3D.new()
	l.font = font(weight)
	l.text = s
	l.font_size = 72
	l.pixel_size = size / 72.0
	l.outline_size = 0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.modulate = c
	l.shaded = false
	return l


## 12500 -> 12,500
static func number(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	for i: int in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" if n < 0 else "") + out
