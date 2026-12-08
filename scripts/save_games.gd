extends RefCounted
## Jeder Speichervorgang legt einen neuen Stand an. Erst eine vollständig geschriebene Datei
## erscheint im Lademenü. Das Verzeichnis kann im Spieltest durch ein isoliertes Verzeichnis ersetzt werden.

const State = preload("res://scripts/match_state.gd")
const MAGIC := 0x53465331
const FORMAT := 1
const MAX_BYTES := 128 * 1024 * 1024
static var directory := "user://spielstaende"

static func available() -> bool:
	return Game.running and not Game.game_over and not Game.spectator and not Game.lockstep.online and not Game.lockstep.replaying and not Game.get_tree().current_scene.match_config.has("net") and (Game.mission == null or (Game.mission.started and not Game.mission.finished and not Game.mission._cine))

static func list_files() -> Array:
	var entries := []
	if not DirAccess.dir_exists_absolute(directory):
		return entries
	var files := DirAccess.get_files_at(directory)
	files.sort()
	files.reverse()
	for filename in files:
		if filename.ends_with(".sfs"):
			var path := directory.path_join(filename)
			var f := FileAccess.open(path, FileAccess.READ)
			var entry := _header(f)
			if not entry.is_empty():
				entry.path = path
				entries.append(entry)
	return entries

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

static func save(main) -> String:
	if not available() or DirAccess.make_dir_recursive_absolute(directory) != OK:
		return ""
	var state := State.capture(main)
	var packed := var_to_bytes(state)
	if packed.is_empty() or packed.size() > MAX_BYTES:
		return ""
	var data := packed.compress(FileAccess.COMPRESSION_ZSTD)
	var title: String = Game.mission.m.title if Game.mission != null else Game.map_spec.name
	var meta := var_to_bytes({"title": title, "date": Time.get_datetime_string_from_system().replace("T", " "), "time": int(Game.time)})
	var path := directory.path_join("%d_%d_%d.sfs" % [int(Time.get_unix_time_from_system() * 1000000), OS.get_process_id(), Time.get_ticks_usec()])
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_32(MAGIC)
	f.store_32(FORMAT)
	f.store_32(meta.size())
	f.store_buffer(meta)
	f.store_32(packed.size())
	f.store_buffer(_digest(data))
	f.store_buffer(data)
	f.flush()
	var ok := f.get_error() == OK and f.get_position() == 48 + meta.size() + data.size()
	f.close()
	if ok and DirAccess.rename_absolute(tmp, path) == OK:
		return path
	DirAccess.remove_absolute(tmp)
	return ""

static func _header(f: FileAccess) -> Dictionary:
	if f == null or f.get_length() < 48 or f.get_32() != MAGIC:
		return {}
	var version := f.get_32()
	var size := f.get_32()
	if size > 4096 or size + 48 > f.get_length():
		return {}
	var meta = bytes_to_var(f.get_buffer(size))
	if not meta is Dictionary or not meta.get("title") is String or not meta.get("date") is String or not meta.get("time") is int:
		return {}
	meta.version = version
	return meta

static func read_state(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var meta := _header(f)
	if meta.get("version", -1) != FORMAT:
		return {}
	var size := f.get_32()
	var expected := f.get_buffer(32)
	var length := f.get_length() - f.get_position()
	if size <= 0 or size > MAX_BYTES or length <= 0 or length > MAX_BYTES:
		return {}
	var bytes := f.get_buffer(length)
	if _digest(bytes) != expected:
		return {}
	var raw := bytes.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return {}
	var state = bytes_to_var(raw)
	if not state is Dictionary or not State.valid(state):
		return {}
	return state

static func open_menu(hud) -> void:
	var layer = hud._dim_layer()
	layer.name = "Spielstaende"
	var panel = hud._center_panel(layer, 660)
	var box = panel.get_child(0)
	box.add_child(hud._label("Spielstand laden", 26))
	var entries := list_files()
	var status: Label = hud._label("Noch keine Spielstände vorhanden." if entries.is_empty() else "", 15)
	box.add_child(status)
	if not entries.is_empty():
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = 260
		box.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for entry in entries:
			var label := "%s   ·   %d:%02d   ·   %s" % [entry.title, entry.time / 60, entry.time % 60, entry.date]
			var button = hud._button(label, func(): _load_entry(entry.path, hud, status), Vector2(0, 42))
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.tooltip_text = label
			if entry.version != FORMAT:
				button.disabled = true
				button.text += "  (andere Fassung)"
			list.add_child(button)
	box.add_child(hud._button("Zurück", layer.queue_free, Vector2(0, 38)))

static func _load_entry(path: String, hud, status: Label) -> void:
	var state := read_state(path)
	if state.is_empty():
		status.text = "Dieser Spielstand ist beschädigt oder nicht kompatibel."
		return
	var tree: SceneTree = hud.get_tree()
	Game.pending_save = state
	await hud.show_loading(String(state.get("cfg", {}).get("faction", hud.cur_faction)))
	var error := tree.reload_current_scene()
	if error == OK:
		tree.paused = false
	else:
		Game.pending_save = {}
		status.text = "Spielstand konnte nicht geöffnet werden."
