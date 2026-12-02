extends RefCounted
## Wiederholungen: Partieeinstellungen, alle Befehle mit Takt und die Prüfsummen der Partie. Beim Abspielen rechnet das
## Spiel die Partie neu; weicht es von den gespeicherten Prüfsummen ab, meldet es das.
## Dateien: user://wiederholungen/<Datum>.sfw

const DIR := "user://wiederholungen"
const FORMAT := 1

static var _version := ""

## Kennung des Spielstands aus allen Skripten: nur gleiche Fassungen rechnen gleich.
static func version() -> String:
	if _version == "":
		var names: Array = Array(DirAccess.get_files_at("res://scripts"))
		names.sort()
		var all := ""
		for n in names:
			if String(n).ends_with(".gd"):
				all += String(n) + FileAccess.get_md5("res://scripts/" + String(n))
		_version = all.md5_text().substr(0, 12)
	return _version

static func save(data: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := String(data.get("path", ""))
	if path == "":
		path = "%s/%s_%d.sfw" % [DIR, Time.get_datetime_string_from_system().replace(":", "-"), OS.get_process_id()]
		data["path"] = path
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return ""
	f.store_var({"format": FORMAT, "version": version(), "cfg": data["cfg"], "cmds": data["cmds"], "sums": data["sums"],
		"drops": data["drops"], "ticks": data["ticks"], "date": data["date"]})
	return path

## Leeres Dictionary, wenn die Datei fehlt oder nicht passt.
static func load_file(path: String) -> Dictionary:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var d = f.get_var(false)
	if not d is Dictionary or int(d.get("format", 0)) != FORMAT or not d.get("cfg") is Dictionary or not d.get("cmds") is Array:
		return {}
	d["path"] = path
	return d

static func files() -> Array:
	if not DirAccess.dir_exists_absolute(DIR):
		return []
	var out: Array = []
	for n in DirAccess.get_files_at(DIR):
		if n.ends_with(".sfw"):
			out.append(DIR + "/" + n)
	out.sort()
	out.reverse()
	return out
