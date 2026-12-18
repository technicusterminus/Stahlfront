extends SceneTree
## Startet die Hauptszene mit den Testschaltern nach "--" (für godot_still.ps1, z. B. mit --shot=Datei.png).
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/main.tscn")
