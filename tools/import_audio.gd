extends SceneTree
## Turns .mdl/audio/*.wav into audio/*.res.  godot --headless -s tools/import_audio.gd

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://audio")
	for f: String in DirAccess.get_files_at("res://audio"):
		DirAccess.remove_absolute("res://audio/" + f)
	var n: int = 0
	for f: String in DirAccess.get_files_at("res://.mdl/audio"):
		if not f.ends_with(".wav"):
			continue
		var s: AudioStreamWAV = AudioStreamWAV.load_from_file("res://.mdl/audio/" + f, {"compress/mode": 2, "force/mono": true})
		if f.begins_with("loop_") or f in ["strain.wav", "wind.wav"]:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = roundi(s.get_length() * s.mix_rate)
		ResourceSaver.save(s, "res://audio/%s.res" % f.get_basename())
		n += 1
	print(n, " sounds written")
	quit()
