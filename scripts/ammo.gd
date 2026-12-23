class_name Ammo
extends Item
## A magazine, a shell, a speed loader: bring it to the gun.

var rounds: int = 1


func _held_mask() -> int:
	return 1


func _process(dt: float) -> void:
	super._process(dt)
	if state != HELD or main == null or main.other == null or not main.other.item is Gun:
		return
	var g: Gun = main.other.item
	if g.main != main.other and g.second != main.other:
		return
	if g.feed(self):
		main.item = null
		main = null
		queue_free()


func goal() -> Transform3D:
	var t: Transform3D = super.goal()
	if d.get("models", []).is_empty() and id.begins_with("mag_") and id != "mag_revolver":
		t.origin += t.basis.y * 0.055       # held by the lower end, so the top is free
	return t


func fingers(_p: Paw, _t: float) -> Array[float]:
	return [0.55, 0.62, 0.5]
