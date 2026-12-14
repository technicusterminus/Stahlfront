extends SceneTree

func _initialize() -> void:
	var file := FileAccess.open("res://export/Stahlfront/Godot-Lizenzen.txt",FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_line(Engine.get_license_text())
	for item in Engine.get_copyright_info():
		file.store_line(item.name)
		for part in item.parts:
			file.store_line("\n".join(part.copyright))
			file.store_line(part.license)
	var licenses := Engine.get_license_info()
	for name in licenses:
		file.store_line(name)
		file.store_line(licenses[name])
	file.close()
	quit()
