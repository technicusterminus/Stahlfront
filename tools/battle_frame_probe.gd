extends "res://tools/large_battle_smoke.gd"
## Zerlegt jedes Bild des laufenden Gefechts in Abschnitte, die zusammen die Bildzeit ergeben.
## tools/godot_still.ps1 -Skript res://tools/battle_frame_probe.gd -Argumente "--seed=41 --live --steps=2"
## --ohne=<Anteil> schaltet einen Anteil alle fünf Bilder ab und wieder an, --andersherum beginnt mit "ab".
## So trifft fremde Rechnerlast beide Seiten gleich. Immer beide Läufe zusammen auswerten: Bild n rechnet
## mit derselben Saat immer dieselben Schritte und kommt dann einmal mit und einmal ohne den Anteil vor.
## --einzelpartikel gibt auch fernen Explosionen eigene Partikelsysteme, wie vor scripts/burst_pool.gd.

## Meldet sich als erster und als letzter Knoten eines Bildes.
class Mark extends Node:
	var owner_probe
	var part := 0
	func _process(_delta: float) -> void:
		owner_probe.mark(part)

const PARTS := ["Rechenschritte","Knoten je Bild","Zeitgeber und Tweens","Zeichnen","Rest"]
var _stamp := 0
var _own := 0
var _row := PackedInt64Array()
var _rows := []
var _begun := 0
var _hidden := {}
var _sun: DirectionalLight3D

## Bucht die Zeit seit der letzten Marke auf einen Abschnitt. Eigene Messarbeit bleibt außen vor.
func mark(part: int) -> void:
	var now := Time.get_ticks_usec()
	if not _row.is_empty():
		_row[part] += now-_stamp-_own
	_own = 0
	_stamp = now

func _yardstick() -> int:
	var us := super()
	_own += us
	_begun += us
	return us

func _sample() -> void:
	super()
	mark(0)
	if _sun == null:
		_prepare()

func _drawn() -> void:
	mark(3)
	var vp := root.get_viewport_rid()
	if not _row.is_empty():
		var now := Time.get_ticks_usec()
		_rows.append([now-_begun]+Array(_row)+[RenderingServer.viewport_get_measured_render_time_cpu(vp)+RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(vp),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000,int(_off)])
	if game.running:
		_alternate()
	_row = PackedInt64Array([0,0,0,0,0]) if game.running else PackedInt64Array()
	_stamp = Time.get_ticks_usec()
	_begun = _stamp

func _spawn(count: int) -> void:
	super(count)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for first in [true,false]:
		var node := Mark.new()
		node.owner_probe = self
		node.part = 4 if first else 1
		node.process_priority = -1000000 if first else 1000000
		current_scene.add_child(node)
	physics_frame.connect(func(): mark(4 if _row.is_empty() or _row[0] == 0 and _row[4] == 0 else 0))
	RenderingServer.frame_pre_draw.connect(mark.bind(2))
	RenderingServer.frame_post_draw.connect(_drawn)

## Erst direkt vor dem Gefecht: Solange es nicht läuft, nimmt das Spiel die Entlastung zurück.
func _prepare() -> void:
	_sun = current_scene.sun
	if current_scene.args.has("einzelpartikel"):
		Engine.set_meta("einzelpartikel",true)
	# Das Spiel entlastet große Schlachten erst nach rund einer Sekunde. Hier gilt das von Anfang an,
	# sonst liegt der Wechsel in jedem Lauf woanders.
	if not current_scene.args.has("vollbild"):
		current_scene._ease_overview()
	var id := String(current_scene.args.get("ohne",""))
	if id != "":
		_parts = _switch(id)
		check(not _parts.is_empty(),"Unbekannter Anteil "+id)

const BLOCK := 5
var _parts := []
var _off := false

## Aus- und Einschalter eines Anteils.
func _switch(id: String) -> Array:
	var env: Environment = current_scene._env
	var scale := root.scaling_3d_scale
	match id:
		"aufloesung": return [func(): root.scaling_3d_scale = scale*0.5, func(): root.scaling_3d_scale = scale]
		"schatten": return [func(): _sun.shadow_enabled = false, func(): _sun.shadow_enabled = true]
		"partikel": return _kind("GPUParticles3D")
		"lichter": return _kind("OmniLight3D")
		"effekte": return [game.fx_root.hide,game.fx_root.show]
		"einheiten": return [func(): _bodies(false), func(): _bodies(true)]
		"einheitenschatten": return [func(): _casting(0), func(): _casting(1)]
		"details": return [func(): _details(false), func(): _details(true)]
		"ssao": return [func(): env.ssao_enabled = false, func(): env.ssao_enabled = true]
		"nebel": return [func(): env.volumetric_fog_enabled = false, func(): env.volumetric_fog_enabled = true]
		"leuchten": return [func(): env.glow_enabled = false, func(): env.glow_enabled = true]
	return []

func _alive() -> Array:
	return troops.filter(func(u): return is_instance_valid(u) and u.alive)

func _bodies(on: bool) -> void:
	for u in _alive():
		u.body.visible = on

func _casting(mode: int) -> void:
	for u in _alive():
		u._infantry_detail.cast_shadow = mode

func _details(on: bool) -> void:
	for u in _alive():
		u._infantry_detail.set_process(on)

## Auch Knoten, die während eines ausgeschalteten Blocks entstehen, bleiben bis zum nächsten Block unsichtbar.
func _kind(kind: String) -> Array:
	node_added.connect(func(n):
		if _off and n.is_class(kind):
			n.visible = false
			_hidden[n] = true)
	var off := func():
		for n in root.find_children("*",kind,true,false):
			if n.visible:
				n.visible = false
				_hidden[n] = true
	var on := func():
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
	return [off,on]

## Schaltet zwischen zwei Bildern um, außerhalb der Messung.
func _alternate() -> void:
	if _parts.is_empty() or _rows.size()%BLOCK != 0:
		return
	var off := (_rows.size()/BLOCK)%2 == (0 if current_scene.args.has("andersherum") else 1)
	if off != _off:
		_off = off
		_parts[0 if off else 1].call()

func _check_motion() -> void:
	super()
	var id := String(current_scene.args.get("ohne","nichts"))
	var off := 0
	for r in _rows:
		off = maxi(off,absi(r[0]-r[1]-r[2]-r[3]-r[4]-r[5]))
		print("TEIL ",id," ",JSON.stringify(r))
	for kind in ["GPUParticles3D","OmniLight3D","Decal","MeshInstance3D","MultiMeshInstance3D","AnimationPlayer"]:
		print("BESTAND ",kind," ",root.find_children("*",kind,true,false).filter(func(n): return not n is Node3D or n.is_visible_in_tree()).size())
	var keys := {}
	for n in root.find_children("*","GPUParticles3D",true,false):
		var key := String(n.process_material.get_meta("key","ohne Namen"))
		keys[key] = keys.get(key,0)+1
	print("PARTIKEL ",keys)
	print("ZERLEGT ohne ",id," Bilder ",_rows.size()," größte Lücke us ",off," Skalierung ",root.scaling_3d_scale)
	var names: Array = ["Bild"]+PARTS+["CPU Zeichnen","GPU","Aufrufe","Tausend Dreiecke"]
	for k in names.size():
		var v := _rows.map(func(r): return r[k])
		v.sort()
		var unit := 1.0 if k > 5 else 1000.0
		print("ANTEIL %-22s Median %8.1f  langsamste 5 %% ab %8.1f" % [names[k],v[v.size()/2]/unit,v[int(v.size()*0.95)]/unit])
