extends SceneTree
## Misst die längsten Bilder eines KI-Gefechts und gibt sie mit der Spielzeit aus (Ruckler der KI-Wellen).
## godot --headless --audio-driver Dummy --script res://tools/frame_spikes.gd -- --demo --enemies=1 --map=41 --speed=4 --quit=400
var _last := 0
var _worst: Array = []

func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/main.tscn")

func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	if _last > 0 and root.has_node("Game"):
		var ms := (now - _last) / 1000.0
		_worst.append([ms, root.get_node("Game").time])
		_worst.sort_custom(func(a, b): return a[0] > b[0])
		if _worst.size() > 6:
			_worst.resize(6)
	_last = now
	return false

func _finalize() -> void:
	for w in _worst:
		print("RUCKLER %.0f ms bei Spielzeit %.0f s" % [w[0], w[1]])
