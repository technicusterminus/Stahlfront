extends Node
const Strongholds = preload("res://scripts/strongholds.gd")
const Heroes = preload("res://scripts/heroes.gd")
const Transport = preload("res://scripts/transport.gd")
const Capture = preload("res://scripts/capture.gd")
## Spielereingaben: Auswahl, Befehle, Bauplatzierung, Zielmodi, Kontrollgruppen.

const FX = preload("res://scripts/fx.gd")
const Models = preload("res://scripts/models.gd")

signal selection_changed

var selection: Array = []
var groups = {}
var mode = ""            # "", "place", "attackmove", "power", "super"
var ability_choice := ""
var place_id = ""
var place_ok = ""
var place_center = Vector2i.ZERO
var ghost: Node3D
var power_data = null
var super_bld = null
var hover = null
var hover_ground = null
var hover_house := -1     # besetzbares Haus unter der Maus, nur mit ausgewählter Infanterie
var raze_house := false   # das Haus unter der Maus wird beschossen statt besetzt
var drag_start = Vector2.ZERO
var dragging = false
var box_active = false
var _press_t = 0.0
var _last_click_t = -1.0
var _last_click_obj = null
var _last_group_t = {}
var hint = ""

func cam() -> Camera3D:
	return Game.cam.cam

func ground_at(mp: Vector2):
	var c = cam()
	return Game.terrain.raycast(c.project_ray_origin(mp), c.project_ray_normal(mp))

func pick(mp: Vector2):
	var c = cam()
	var best = null
	var bd = 1e9
	for u in Game.units:
		if not u.alive or not u.visible:
			continue
		var ap: Vector3 = u.aim_point()
		if c.is_position_behind(ap):
			continue
		var sp = c.unproject_position(ap)
		var sp2 = c.unproject_position(ap + c.global_basis.x * u.radius)
		var rpx: float = max(13.0, sp.distance_to(sp2) * 1.25)
		var d = sp.distance_to(mp)
		if d < rpx and d < bd:
			bd = d
			best = u
	if best != null:
		return best
	var o = c.project_ray_origin(mp)
	var n = c.project_ray_normal(mp)
	for b in Game.buildings + Game.depots:
		if not b.alive or not b.visible:
			continue
		var h: float = b.height if b.is_building else 2.5
		var hx: float = b.half if b.is_building else 2.6
		for frac in [0.0, 0.5, 0.95]:
			var y: float = b.position.y + h * frac
			if abs(n.y) < 0.001:
				continue
			var t = (y - o.y) / n.y
			if t <= 0.0:
				continue
			var p = o + n * t
			if abs(p.x - b.position.x) <= hx and abs(p.z - b.position.z) <= hx:
				return b
	return null

func own(o) -> bool:
	return o != null and is_instance_valid(o) and not o.is_depot and o.owner_id == Game.human and not Game.spectator

# ---------------------------------------------------------------- Auswahl

func set_selection(arr: Array) -> void:
	for o in selection:
		if is_instance_valid(o):
			o.set_selected(false)
	selection = []
	for o in arr:
		if is_instance_valid(o) and o.alive:
			selection.append(o)
			if not o.is_depot:
				o.set_selected(true)
	selection_changed.emit()
	_select_sound()

func _select_sound() -> void:
	if Game.spectator or selection.is_empty():
		return
	var us = selected_units()
	if not us.is_empty():
		Audio.voice(us[randi() % us.size()], "select")
	else:
		var b = single_building()
		if b != null:
			Audio.building_click(b)

## Einheitenstimme für einen Befehl: eine zufällige der betroffenen Einheiten spricht.
func _say(us: Array, kind: String) -> void:
	if not us.is_empty():
		Audio.voice(us[randi() % us.size()], kind)

## Gebäude hat den Besitzer gewechselt: aus Auswahl und Gruppen nehmen.
func forget(o) -> void:
	selection.erase(o)
	for k in groups:
		groups[k].erase(o)
	if super_bld == o:
		cancel_mode()

func selected_troopers() -> Array:
	return selected_units().filter(func(u): return Capture.is_trooper(u))

func begin_capture() -> void:
	if selected_troopers().is_empty():
		return
	if not Capture.knows(Game.human) or Game.mission != null:
		Game.notify(Capture.why_not(_any_enemy_building(), Game.human), Color(1, 0.6, 0.4))
		return
	cancel_mode()
	mode = "capture"

func _any_enemy_building():
	for b in Game.buildings:
		if b.alive and Game.enemies(Game.human, b.owner_id) and not Game.players[b.owner_id].get("neutral", false):
			return b
	return null

func capture_at(b) -> bool:
	var why: String = Capture.why_not(b, Game.human)
	if why != "":
		Game.notify(why, Color(1, 0.6, 0.4))
		return false
	var men := selected_troopers()
	Game.issue(["capture", Game.nids(men), Game.nid(b)])
	FX.marker(b.position, Color(1.0, 0.85, 0.4))
	_say(men, "move")
	return true

func clean_selection() -> void:
	var changed = false
	for o in selection.duplicate():
		if not is_instance_valid(o) or not o.alive or Transport.aboard(o) or (not own(o) and not o.visible):
			selection.erase(o)
			changed = true
	if changed:
		selection_changed.emit()

func selected_units() -> Array:
	return selection.filter(func(o): return own(o) and o.is_unit)

func selected_dozer():
	for o in selection:
		if own(o) and o.is_unit and o.def["role"] == "dozer":
			return o
	return null

func single_building():
	if selection.size() == 1 and own(selection[0]) and selection[0].is_building:
		return selection[0]
	return null

# ---------------------------------------------------------------- Ablauf

## Letzte bekannte Mausposition aus den Eingabeereignissen. Sie gilt auch für eingespeiste Ereignisse (Tests, Fernsteuerung),
## wenn das Fenster keinen Fokus hat und die echte Maus nicht bewegt wird.
var _mouse := Vector2.ZERO
var _mouse_seen := false

func mouse_pos() -> Vector2:
	return _mouse if _mouse_seen else get_viewport().get_mouse_position()

func _match_input_active() -> bool:
	return Game.running or (not Game.game_over and Game.lockstep.waiting_for_peer())

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = (event as InputEventMouse).position
		_mouse_seen = true
	if event is InputEventMouseButton and _match_input_active() and dragging:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and Game.hud != null and Game.hud.mouse_over_ui(mb.position):
			_finish_drag(mb, false)

## Haus beschießen statt betreten: mit Strg immer, ohne Strg wenn sichtbar der Gegner darin sitzt.
func wants_raze(idx: int, ctrl: bool) -> bool:
	if not selected_units().any(func(u): return u.can_raze() and u.garrison != idx):
		return false
	var us: Array = Strongholds.inside(idx)
	return ctrl or (not us.is_empty() and us[0].visible and Game.enemies(Game.human, us[0].owner_id))

func _update_hover(mp: Vector2) -> void:
	var over_ui: bool = Game.hud != null and Game.hud.mouse_over_ui(mp)
	hover = null if over_ui else pick(mp)
	hover_ground = null if over_ui else ground_at(mp)
	hover_house = -1
	raze_house = false
	if not over_ui and hover == null and selected_units().any(func(u): return Strongholds.can_enter(u) or u.can_raze()):
		hover_house = Strongholds.pick(cam(), mp)
		raze_house = hover_house >= 0 and wants_raze(hover_house, Input.is_key_pressed(KEY_CTRL))
		if hover_house >= 0 and not raze_house and not selected_units().any(func(u): return Strongholds.can_enter(u)):
			hover_house = -1

func _process(_delta: float) -> void:
	if not _match_input_active() or Game.cam == null:
		return
	clean_selection()
	_update_hover(mouse_pos())
	hint = ""
	_update_ghost()
	_update_cursor()

func _update_cursor() -> void:
	var shape = Input.CURSOR_ARROW
	match mode:
		"place":
			shape = Input.CURSOR_DRAG
			if place_ok != "":
				hint = place_ok
		"attackmove":
			shape = Input.CURSOR_CROSS
			hint = "Angriffsbewegung: Ziel anklicken (Rechtsklick bricht ab)"
		"rally":
			shape = Input.CURSOR_CROSS
			hint = "Sammelpunkt im Gelände oder auf der Minikarte wählen · Rechtsklick bricht ab"
		"guard":
			shape = Input.CURSOR_CROSS
			hint = "Wachposten wählen · Rechtsklick bricht ab"
		"capture":
			shape = Input.CURSOR_CROSS
			var no: String = Capture.why_not(hover, Game.human)
			hint = "Einnehmen: %s" % ("Linksklick schickt die Infanterie hin" if no == "" else no)
		"unload":
			shape = Input.CURSOR_CROSS
			hint = "Absetzen: Ort anklicken · Rechtsklick bricht ab"
		"face":
			shape = Input.CURSOR_CROSS
			hint = "Richtung wählen · Rechtsklick bricht ab"
		"ability":
			shape = Input.CURSOR_CROSS
			var hero = selected_hero()
			var ability := Heroes.ability_of(hero, ability_choice)
			if not ability.is_empty():
				var reason := Heroes.why_not(hero, hover, ability_choice)
				hint = "%s · %s" % [ability.name, reason if reason != "" else "Linksklick zum Einsatz"]
		"power", "super":
			shape = Input.CURSOR_CROSS
			hint = "Ziel anklicken (Rechtsklick oder Esc bricht ab)"
		_:
			if hover_house >= 0 and raze_house:
				shape = Input.CURSOR_CROSS
				hint = "Rechtsklick: Haus beschießen (steht noch zu %d %%)" % maxi(1, roundi(Strongholds.hp_frac(hover_house) * 100.0))
			elif hover_house >= 0:
				shape = Input.CURSOR_POINTING_HAND
				hint = "Rechtsklick: Haus besetzen (%d/%d) · Strg+Rechtsklick: beschießen" % [Strongholds.inside(hover_house).size(), Strongholds.CAP]
			elif not loading_at(hover).is_empty():
				var t = loading_at(hover)[0]
				shape = Input.CURSOR_POINTING_HAND
				hint = "Rechtsklick: Einsteigen (%d/%d)" % [t.passengers.size(), int(t.def["transport"])]
			elif hover != null and not hover.is_depot and Game.enemies(Game.human, hover.owner_id) and not selected_units().is_empty():
				shape = Input.CURSOR_CROSS
				if hover.is_building and not selected_troopers().is_empty() and Capture.why_not(hover, Game.human) == "":
					hint = "Rechtsklick: angreifen · Strg+Rechtsklick: einnehmen"
			elif hover != null:
				shape = Input.CURSOR_POINTING_HAND
	Input.set_default_cursor_shape(shape)

# ---------------------------------------------------------------- Platzierung

func begin_place(def_id: String) -> void:
	cancel_mode()
	var p: Dictionary = Game.players[Game.human]
	var d: Dictionary = Defs.buildings[def_id]
	var why = Game.afford_why(Game.human, d)
	if why != "":
		Game.notify("%s: %s." % [d["name"], why], Color(1, 0.6, 0.4))
		return
	mode = "place"
	place_id = def_id
	var m = Models.build_building(d, p["color"])
	ghost = m["root"]
	var gm = StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.3, 1.0, 0.4, 0.4)
	_ghostify(ghost, gm)
	ghost.set_meta("mat", gm)
	Game.fx_root.add_child(ghost)

func _ghostify(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		if c is GPUParticles3D or c is OmniLight3D:
			c.free()
		else:
			_ghostify(c, m)

func _update_ghost() -> void:
	if mode != "place" or ghost == null:
		return
	if hover_ground == null:
		ghost.visible = false
		return
	ghost.visible = true
	place_center = Game.world_to_cell(hover_ground)
	var d: Dictionary = Defs.buildings[place_id]
	var p = Game.footprint_center(place_center, d["size"])
	p.y = Game.terrain.height_at(p.x, p.z)
	ghost.global_position = p
	place_ok = Game.can_place(place_id, place_center, Game.human)
	if place_ok == "":
		place_ok = Game.afford_why(Game.human, d)
	var gm: StandardMaterial3D = ghost.get_meta("mat")
	gm.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if place_ok == "" else Color(1.0, 0.25, 0.2, 0.45)

func _try_place(keep: bool) -> void:
	if place_ok != "" or hover_ground == null:
		Game.notify(place_ok if place_ok != "" else "Kein Bauplatz unter dem Mauszeiger.", Color(1, 0.6, 0.4))
		return
	var d: Dictionary = Defs.buildings[place_id]
	var dozers = selection.filter(func(o): return own(o) and o.is_unit and o.def["role"] == "dozer")
	Game.issue(["place", place_id, place_center, Game.nids(dozers)])
	FX.marker(Game.footprint_center(place_center, d["size"]), Color(0.4, 1, 0.5))
	Audio.sfx("place")
	_say(dozers, "build")
	Game.notify("Bau von %s begonnen. Rechtsklick auf die Baustelle mit Bauarbeitern setzt fort; Abbrechen erstattet alles." % d["name"], Color(0.7, 0.9, 1.0))
	if not keep:
		cancel_mode()

func cancel_mode() -> void:
	if ghost != null:
		ghost.queue_free()
		ghost = null
	mode = ""
	ability_choice = ""
	place_id = ""
	power_data = null
	super_bld = null

func begin_power(pw: Dictionary) -> void:
	cancel_mode()
	mode = "power"
	power_data = Game.powers.by_id(Game.human, String(pw["id"]))   # mit Ausbaustufe: der Kreis zeigt das echte Gebiet

func begin_super(b) -> void:
	cancel_mode()
	mode = "super"
	super_bld = b

## Erster ausgewählter eigener Held (für Fähigkeitsknopf und Taste D), sonst null.
func selected_hero():
	for u in selected_units():
		if Heroes.is_hero(u):
			return u
	return null

func next_character():
	var first = null
	var after_selected := false
	for u in Game.units:
		if not u.alive or not own(u) or u.character_id.is_empty():
			continue
		if first == null:
			first = u
		if after_selected:
			return u
		after_selected = selection.size() == 1 and selection[0] == u
	return first

func focus_character() -> void:
	if Game.game_over or (Game.mission != null and (not Game.mission.started or Game.mission._cine)):
		return
	var u = next_character()
	if u != null:
		cancel_mode()
		set_selection([u])
		Game.cam.look_at_pos(u.position)

func begin_ability(choice := "") -> void:
	var h = selected_hero()
	var ability := Heroes.ability_of(h, choice)
	if ability.is_empty():
		return
	var left: float = Heroes.cooldown_left(h)
	if left > 0.0:
		Game.notify("%s: noch %d s bis zum nächsten Einsatz." % [ability.name, int(ceil(left))], Color(1, 0.75, 0.4))
		return
	cancel_mode()
	mode = "ability"
	ability_choice = choice
	Game.notify("%s: Ziel anklicken (Rechtsklick bricht ab)." % ability.name, Color(1.0, 0.85, 0.4))

func begin_attackmove() -> void:
	if selected_units().is_empty():
		return
	cancel_mode()
	mode = "attackmove"

func begin_rally(clear := false) -> void:
	var b = single_building()
	if b == null or b.def.produces.is_empty() or b.def.role == "supply":
		return
	cancel_mode()
	if clear:
		Game.issue(["rally", Game.nid(b), null])
		Game.notify("Sammelpunkt entfernt.", Color.SKY_BLUE)
	else:
		mode = "rally"

func begin_guard() -> void:
	if selected_units().any(func(u): return u.weapon != null):
		cancel_mode()
		mode = "guard"

func guard_at(g: Vector3) -> void:
	var guards := selected_units().filter(func(u): return u.weapon != null)
	if not guards.is_empty():
		_formation_move(guards, g, false, false, true)
		FX.marker(g, Color(0.4, 0.8, 1.0))
		_say(guards, "move")

func begin_face() -> void:
	if selected_units().any(func(u): return u.can_face()):
		cancel_mode()
		mode = "face"

func face_at(point: Vector3) -> void:
	var vehicles := selected_units().filter(func(u): return u.can_face())
	if not vehicles.is_empty():
		var offset := formation_face_offset(point, vehicles)
		if offset.is_finite() and offset.length_squared() < 0.25:
			return
		if offset.is_finite():
			Game.issue(["face", Game.nids(vehicles), offset, true])
		else:
			Game.issue(["face", Game.nids(vehicles), point])
		FX.marker(point, Color(0.9, 0.76, 0.36))

func formation_face_offset(point: Vector3, vehicles: Array) -> Vector3:
	if not formation_locked(vehicles):
		return Vector3.INF
	var center := Vector3.ZERO
	for vehicle in vehicles:
		center += Vector3(vehicle.position.x, 0.0, vehicle.position.z)
	return Vector3(point.x, 0.0, point.z) - center / vehicles.size()

func formation_locked(us: Array) -> bool:
	if us.size() < 2 or not us[0].has_meta("march_layout"):
		return false
	var layout: Dictionary = us[0].get_meta("march_layout")
	return us.all(func(u): return u.has_meta("march_layout") and is_same(u.get_meta("march_layout"), layout))

func toggle_formation() -> void:
	var us := selected_units()
	if us.size() < 2:
		return
	if formation_locked(us):
		for u in us:
			u.remove_meta("march_layout")
		Game.notify("Formation gelöst.", Color.WHITE)
	else:
		var layout := {}
		for u in us:
			layout[Game.nid(u)] = Vector3(u.position.x, 0.0, u.position.z)
		for u in us:
			u.set_meta("march_layout", layout)
		Game.notify("Aufstellung für die nächsten Marschbefehle gespeichert.", Color.WHITE)
	selection_changed.emit()

# ---------------------------------------------------------------- Eingabe

func _unhandled_input(event: InputEvent) -> void:
	if not _match_input_active():
		return
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event is InputEventMouseButton:
		_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and dragging:
		var mp = (event as InputEventMouseMotion).position
		box_active = mp.distance_to(drag_start) > 7.0
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event as InputEventKey)

func box_rect() -> Rect2:
	var mp = mouse_pos()
	return Rect2(drag_start, mp - drag_start).abs()

func _mouse_button(mb: InputEventMouseButton) -> void:
	_update_hover(mb.position)
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			match mode:
				"place":
					_update_ghost()
					_try_place(mb.shift_pressed)
					return
				"attackmove":
					if hover_ground != null:
						command_at(hover_ground, hover, true, mb.shift_pressed)
					cancel_mode()
					return
				"rally":
					if hover_ground != null and single_building() != null:
						command_at(hover_ground, null, false)
					cancel_mode()
					return
				"guard":
					if hover_ground != null:
						guard_at(hover_ground)
					cancel_mode()
					return
				"capture":
					if capture_at(hover):
						cancel_mode()
					return
				"unload":
					if hover_ground != null:
						Game.issue(["unload", Game.nids(selected_carriers(true)), hover_ground])
						FX.marker(hover_ground, Color(1.0, 0.85, 0.4))
						_say(selected_carriers(true), "move")
						cancel_mode()
					return
				"face":
					if hover_ground != null:
						face_at(hover_ground)
						cancel_mode()
					return
				"ability":
					var h = selected_hero()
					if h != null:
						var why: String = Heroes.why_not(h, hover, ability_choice)
						if why != "":
							Game.notify(why, Color(1, 0.6, 0.4))
							return
						Game.issue(["ability", Game.nid(h), Game.nid(hover), ability_choice])
						FX.marker(hover.position, Color(1.0, 0.82, 0.3))
					cancel_mode()
					return
				"power":
					if hover_ground != null:
						Game.issue(["power", String(power_data["id"]), hover_ground])
						FX.marker(hover_ground, Color(1, 0.85, 0.3))
					cancel_mode()
					return
				"super":
					if hover_ground != null:
						Game.issue(["super", Game.nid(super_bld), hover_ground])
					cancel_mode()
					return
			dragging = true
			box_active = false
			drag_start = mb.position
		else:
			_finish_drag(mb, true)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		if mode != "":
			cancel_mode()
			return
		if hover_house >= 0 and raze_house and not mb.shift_pressed:
			var guns: Array = selected_units().filter(func(u): return u.can_raze())
			Game.issue(["raze", Game.nids(guns), hover_house])
			FX.marker(Game.strongholds[hover_house]["pos"], Color(1.0, 0.35, 0.25))
			_say(guns, "attack")
			return
		if hover_house >= 0 and not mb.shift_pressed:
			var inf: Array = selected_units().filter(func(u): return Strongholds.can_enter(u))
			var other: Array = selected_units().filter(func(u): return not Strongholds.can_enter(u))
			var why: String = Strongholds.why_not(hover_house, Game.human)
			if why != "":
				Game.notify(why, Color(1, 0.6, 0.4))
				return
			Game.issue(["garrison", Game.nids(inf), hover_house])
			if not other.is_empty() and hover_ground != null:
				_formation_move(other, hover_ground, false)
			FX.marker(Game.strongholds[hover_house]["pos"], Color(1.0, 0.85, 0.4))
			_say(inf, "move")
			return
		if mb.ctrl_pressed and hover != null and hover.is_building and Game.enemies(Game.human, hover.owner_id) and not selected_troopers().is_empty():
			capture_at(hover)
			return
		var lift: Array = loading_at(hover) if not mb.shift_pressed else []
		if not lift.is_empty():
			var full: String = Transport.why_not(lift[0], Game.human)
			if full != "":
				Game.notify(full, Color(1, 0.6, 0.4))
				return
			Game.issue(["load", Game.nids(lift[1]), Game.nid(lift[0])])
			FX.marker(lift[0].position, Color(1.0, 0.85, 0.4))
			_say(lift[1], "move")
			return
		if hover_ground != null or hover != null:
			command_at(hover_ground if hover_ground != null else hover.position, hover, false, mb.shift_pressed)

func _finish_drag(mb: InputEventMouseButton, allow_click: bool) -> void:
	if not dragging:
		return
	dragging = false
	if mb.position.distance_to(drag_start) > 7.0:
		_box_select(Rect2(drag_start, mb.position - drag_start).abs(), mb.shift_pressed)
	elif allow_click:
		_click_select(mb.shift_pressed, mb.ctrl_pressed)
	box_active = false

func _click_select(shift: bool, ctrl: bool) -> void:
	var o = hover
	var now = Time.get_ticks_msec() / 1000.0
	var dbl = o != null and o == _last_click_obj and now - _last_click_t < 0.35
	_last_click_t = now
	_last_click_obj = o
	if o == null:
		if not shift:
			set_selection([])
		return
	if dbl or ctrl:
		if own(o) and o.is_unit:
			select_same_type_on_screen(o.def["id"])
			return
	if shift and own(o):
		var arr = selection.duplicate()
		if arr.has(o):
			arr.erase(o)
		else:
			arr = arr.filter(func(x): return own(x))
			arr.append(o)
		set_selection(arr)
	else:
		set_selection([o])

func select_same_type_on_screen(def_id: String) -> void:
	var vs = get_viewport().get_visible_rect()
	var arr: Array = []
	for u in Game.units:
		if own(u) and u.def["id"] == def_id:
			var ap: Vector3 = u.aim_point()
			if not cam().is_position_behind(ap) and vs.has_point(cam().unproject_position(ap)):
				arr.append(u)
	set_selection(arr)

func _box_select(r: Rect2, shift: bool) -> void:
	var arr: Array = selection.duplicate() if shift else []
	arr = arr.filter(func(x): return own(x) and x.is_unit)
	var found: Array = []
	for u in Game.units:
		if not own(u):
			continue
		var ap: Vector3 = u.aim_point()
		if cam().is_position_behind(ap):
			continue
		if r.has_point(cam().unproject_position(ap)) or r.has_point(cam().unproject_position(u.position)):
			found.append(u)
	# Kampfeinheiten bevorzugen, wenn gemischt mit Sammlern
	var combat = found.filter(func(u): return u.def["role"] == "combat")
	if not combat.is_empty() and combat.size() != found.size():
		found = combat
	for u in found:
		if not arr.has(u):
			arr.append(u)
	set_selection(arr)

# ---------------------------------------------------------------- Befehle

## Was ein Rechtsklick verladen würde: [Transporter, Mitfahrer], leer wenn nichts zum Verladen unter der Maus ist.
func loading_at(obj) -> Array:
	if not own(obj) or not obj.is_unit or selection.has(obj):
		return []
	if Transport.is_carrier(obj):
		var riders: Array = selected_units().filter(func(u): return Transport.can_ride(u))
		return [] if riders.is_empty() else [obj, riders]
	if Transport.can_ride(obj):
		var carriers: Array = selected_units().filter(func(u): return Transport.is_carrier(u) and Transport.free_seats(u) > 0)
		return [] if carriers.is_empty() else [carriers[0], [obj]]
	return []

func selected_carriers(loaded := false) -> Array:
	return selected_units().filter(func(u): return Transport.is_carrier(u) and (not loaded or not u.passengers.is_empty()))

func unload_here() -> void:
	var full := selected_carriers(true)
	if full.is_empty():
		if not selected_carriers().is_empty():
			Game.notify("Niemand an Bord.", Color(1, 0.6, 0.4))
		return
	Game.issue(["unload", Game.nids(full), null])

func begin_unload() -> void:
	if not selected_carriers(true).is_empty():
		cancel_mode()
		mode = "unload"
	elif not selected_carriers().is_empty():
		Game.notify("Niemand an Bord.", Color(1, 0.6, 0.4))

func command_at(g: Vector3, obj, attack: bool, append := false) -> void:
	var us = selected_units()
	# ein neuer Befehl bricht den Anlauf zur Heldenfähigkeit ab (geschieht in Game.exec_cmd, auf allen Rechnern)
	if us.is_empty():
		var b = single_building()
		if b != null and not b.def["produces"].is_empty() and b.def.role != "supply":
			if b.def.role != "airfield":
				var naval: bool = b.def.role == "dock"
				var cell := Game.nearest_free(Game.world_to_cell(g), 7, naval)
				if not Game.is_free(cell, naval):
					Game.notify("Hier ist kein passender Sammelpunkt erreichbar.", Color.ORANGE)
					return
				g = Game.cell_center(cell)
			Game.issue(["rally", Game.nid(b), g])
			FX.marker(g, Color(0.4, 0.8, 1.0))
			Game.notify("Sammelpunkt gesetzt.", Color(0.7, 0.9, 1.0))
		return
	if append:
		_formation_move(us, g, attack, true)
		FX.marker(g, Color(1, 0.8, 0.3))
		_say(us, "attack" if attack else "move")
		return
	if obj != null and is_instance_valid(obj) and not obj.is_depot and Game.enemies(Game.human, obj.owner_id):
		Game.issue(["attack", Game.nids(us), Game.nid(obj)])
		FX.marker(obj.position, Color(1, 0.3, 0.25))
		_say(us, "attack")
		return
	if obj != null and is_instance_valid(obj) and obj.is_depot:
		var others: Array = []
		var hv: Array = []
		for u in us:
			if u.def["role"] == "harvester":
				hv.append(u)
			else:
				others.append(u)
		if not hv.is_empty():
			Game.issue(["harvest", Game.nids(hv), Game.nid(obj), ""])
		FX.marker(obj.position, Color(1, 0.85, 0.3))
		_say(us, "harvest")
		if not others.is_empty():
			_formation_move(others, obj.position + Vector3(0, 0, 6), false)
		return
	if obj != null and own(obj) and obj.is_building:
		var rest: Array = []
		var bz: Array = []
		var hh: Array = []
		for u in us:
			if u.def["role"] == "dozer" and (not obj.complete or obj.hp < obj.max_hp):
				bz.append(u)
			elif u.can_unload_at(obj):
				hh.append(u)
			else:
				rest.append(u)
		if not bz.is_empty():
			Game.issue(["build", Game.nids(bz), Game.nid(obj)])
		if not hh.is_empty():
			Game.issue(["home", Game.nids(hh), Game.nid(obj)])
		FX.marker(obj.position, Color(0.4, 1, 0.5))
		_say(us, "build" if rest.size() < us.size() else "move")
		if not rest.is_empty():
			_formation_move(rest, g, attack)
		return
	_formation_move(us, g, attack)
	FX.marker(g, Color(1, 0.4, 0.3) if attack else Color(0.4, 1, 0.5))
	_say(us, "attack" if attack else "move")

func _formation_move(us: Array, g: Vector3, attack: bool, append := false, guard := false) -> void:
	var kind := "guard" if guard else "move"
	var n = us.size()
	if n == 1:
		Game.issue([kind, Game.nids(us), [g], attack, append, 0.0])
		return
	var locked := formation_locked(us)
	var layout: Dictionary = us[0].get_meta("march_layout") if locked else {}
	var centroid = Vector3.ZERO
	var layout_center := Vector3.ZERO
	var pace := INF
	for u in us:
		centroid += u.position
		if locked:
			layout_center += Vector3(layout[Game.nid(u)])
			pace = minf(pace, u.def.speed)
	centroid /= n
	layout_center /= n
	var dir = Vector3(g.x - centroid.x, 0, g.z - centroid.z)
	if dir.length() < 0.1:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var right = Vector3(dir.z, 0, -dir.x)
	var cols = int(ceil(sqrt(n * 1.5)))
	# Abstand nach der größten Einheit der Gruppe: Soldaten eng, Panzer mit Luft dazwischen
	var biggest := 0.0
	for u in us:
		biggest = maxf(biggest, float(u.radius))
	var spacing := maxf(2.6, biggest * 2.0 + 1.6)
	if attack and not guard and not locked and _armored_move(us,g,dir,right,spacing,append):
		return
	# Trupps zu Fuß staffeln sich paarweise. Keine Zufallszahlen im
	# Befehlsstrom, feste Plätze und gemischte Kolonnen bleiben erhalten.
	var loose := not locked and n >= 4 and us.all(func(u): return not u.is_vehicle and u.weapon != null)
	if loose:
		spacing = maxf(spacing, 3.05)
	# Sortieren: Einheiten links/rechts passend zu ihrem Platz
	if not locked:
		us.sort_custom(func(a, b):
			var ax: float = a.position.dot(right)
			var bx: float = b.position.dot(right)
			return ax < bx if ax != bx else a.position.dot(dir) > b.position.dot(dir))
	var goals: Array = []
	for i in n:
		var row = i / cols
		var col = i % cols
		var width := mini(cols, n - row * cols)
		var off = right * (col - (width - 1) * 0.5) * spacing - dir * row * spacing
		if locked:
			off = layout[Game.nid(us[i])] - layout_center
		elif loose:
			var stagger := 0.42 if row % 2 else -0.42
			var pair := 0.34 if (col / 2 + row) % 2 else -0.34
			off += right * (stagger + sin(i * 2.39) * 0.38)
			off += dir * (pair + cos(i * 1.73 + row) * 0.46)
		var goal: Vector3 = g + off
		goal.x = clampf(goal.x, -Game.HALF + 8.0, Game.HALF - 8.0)
		goal.z = clampf(goal.z, -Game.HALF + 8.0, Game.HALF - 8.0)
		goals.append(goal)
	for sea in [false, true]:
		var indices: Array[int] = []
		for i in n:
			if not us[i].flying and us[i].naval == sea:
				indices.append(i)
		if not indices.is_empty():
			_fit_slots(g, goals, indices, sea)
	# Nach der Uferkorrektur die Plätze je Bewegungsart links nach rechts vergeben.
	# Sonst kreuzt die zweite Reihe die erste auf dem Weg zur nächsten Spalte.
	if not locked:
		for layer in [0, 1, 2]:
			var slots: Array[Vector3] = []
			var members: Array[int] = []
			for i in n:
				if (2 if us[i].flying else int(us[i].naval)) == layer:
					members.append(i)
					slots.append(goals[i])
			slots.sort_custom(func(a: Vector3, b: Vector3):
				var ax := a.dot(right)
				var bx := b.dot(right)
				return ax < bx if ax != bx else a.dot(dir) > b.dot(dir))
			for i in members.size():
				goals[members[i]] = slots[i]
	Game.issue([kind, Game.nids(us), goals, attack, append, pace if locked else 0.0])

## Nur beim Angriffsmarsch eines reinen Panzer-Infanterie-Verbandes.
## Gemeinsames Tempo und kurzer Vorlauf, kein Folgebefehl an ein Objekt,
## das auf dem Weg zerstört werden könnte.
func _armored_move(us: Array, goal: Vector3, dir: Vector3, right: Vector3, spacing: float, append: bool) -> bool:
	var tanks := []
	var foot := []
	var medics := []
	var pace := INF
	for u in us:
		if u.def.model in Game.Squad.TANKS:
			tanks.append(u)
		elif not u.is_vehicle and u.weapon != null:
			if u.def.get("medic",false):
				medics.append(u)
			else:
				foot.append(u)
		else:
			return false
		pace = minf(pace,u.def.speed)
	if tanks.is_empty() or foot.size()+medics.size()==0:
		return false
	var ordered := []
	var goals := []
	var indices: Array[int] = []
	var waits := []
	var depth := 0.0
	var front := -INF
	var files := mini(tanks.size(),maxi(3,ceili(sqrt(tanks.size()*1.5))))
	foot.append_array(medics)
	for group in [tanks,foot]:
		if group.is_empty():
			continue
		var armor: bool = group[0].is_vehicle
		var cols := files if armor else maxi(files*3,ceili(sqrt(group.size()*1.5)))
		var gap := spacing if armor else 2.55
		var offsets: Array[Vector2] = []
		for i in group.size():
			var row: int = i/cols
			var width := mini(cols,group.size()-row*cols)
			offsets.append(Vector2((i%cols-(width-1)*0.5)*gap,depth+row*gap))
		# Sanitäter bekommen die letzten Plätze der hinteren Reihe.
		var tail := offsets.size() if armor else offsets.size()-medics.size()
		var leading := offsets.slice(0,tail)
		leading.sort_custom(func(a,b): return a.x<b.x if a.x!=b.x else a.y<b.y)
		leading.append_array(offsets.slice(tail))
		group.sort_custom(func(a,b):
			if a.def.get("medic",false) != b.def.get("medic",false):
				return b.def.get("medic",false)
			return a.position.dot(right)<b.position.dot(right))
		for i in group.size():
			var u = group[i]
			var pos: Vector3 = goal+right*leading[i].x-dir*leading[i].y
			pos.x = clampf(pos.x,-Game.HALF+8.0,Game.HALF-8.0)
			pos.z = clampf(pos.z,-Game.HALF+8.0,Game.HALF-8.0)
			indices.append(ordered.size())
			ordered.append(u)
			goals.append(pos)
			var projection: float = u.position.dot(dir)
			if armor:
				front = maxf(front,projection)
			var lead: float = projection-front+leading[i].y
			waits.append(0 if armor or append else clampi(roundi(60.0*lead/pace),0,120))
		depth += ((group.size()-1)/cols)*gap + (spacing*0.5+0.9 if armor else gap)
	_fit_slots(goal,goals,indices,false)
	Game.issue(["move",Game.nids(ordered),goals,true,append,pace,waits])
	return true

## Freie Zielplätze auf derselben Seite von Ufer und Hindernissen wie der angeklickte Punkt.
func _fit_slots(g: Vector3, goals: Array, indices: Array[int], sea: bool) -> void:
	var anchor := Game.nearest_free(Game.world_to_cell(g), 30 if sea else 14, sea)
	if not Game.is_free(anchor, sea):
		return
	var taken := {}
	var pending: Array[int] = []
	var radius := 0
	for index in indices:
		var cell := Game.world_to_cell(goals[index])
		radius = maxi(radius, maxi(absi(cell.x - anchor.x), absi(cell.y - anchor.y)))
		if not taken.has(cell) and Game.is_free(cell, sea) and Game.line_clear(anchor, cell, sea):
			taken[cell] = true
		else:
			pending.append(index)
	if pending.is_empty():
		return
	# Auch in einem schmalen Gang genug einzelne Stellplätze suchen.
	var cells: Array[Vector2i] = [anchor]
	var seen := {anchor: true}
	var head := 0
	var layer_end := 1
	var depth := 0
	while head < cells.size():
		var here := cells[head]
		head += 1
		for step_dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var cell := here + step_dir
			if seen.has(cell) or not Game.is_free(cell, sea):
				continue
			cells.append(cell)
			seen[cell] = true
		if head == layer_end:
			depth += 1
			if depth >= 2 * radius + 2 and cells.size() >= indices.size():
				break
			layer_end = cells.size()
	for index in pending:
		var desired := Game.world_to_cell(goals[index])
		var best := anchor
		var best_dist := INF
		for cell in cells:
			var distance := cell.distance_squared_to(desired)
			if not taken.has(cell) and distance < best_dist:
				best = cell
				best_dist = distance
				if distance == 0:
					break
		if best != desired or taken.has(best):
			goals[index] = Game.cell_center(best)
		taken[best] = true

# ---------------------------------------------------------------- Tasten

func idle_harvesters() -> Array:
	return Game.units.filter(func(u): return own(u) and u.def["role"] == "harvester" and u.order == "idle")

func focus_idle_harvester() -> void:
	var idle := idle_harvesters()
	if idle.is_empty():
		Game.notify("Kein Sammler im Leerlauf.", Color(0.75, 0.88, 1.0))
		return
	var selected = selection[0] if selection.size() == 1 else null
	var next = idle[(idle.find(selected) + 1) % idle.size()]
	cancel_mode()
	set_selection([next])
	Game.cam.look_at_pos(next.position)

func _key(k: InputEventKey) -> void:
	var code = k.keycode
	if code == KEY_ESCAPE:
		if mode != "":
			cancel_mode()
		elif Game.hud != null:
			Game.hud.toggle_pause()
		return
	if code == KEY_F6 and Game.running and not Game.cam.orbit and not Game._cinematic_view:
		Game.cam.toggle_battle_view()
		return
	if code == KEY_F8:
		Audio.toggle()
		return
	if code == KEY_F5 or code == KEY_F9:
		_quick_save(code == KEY_F5)
		return
	if Game.spectator and code != KEY_SPACE and code != KEY_F1:
		return
	if code >= KEY_0 and code <= KEY_9:
		var gi = int(code - KEY_0)
		if k.ctrl_pressed:
			groups[gi] = selection.filter(func(o): return own(o) and o.is_unit)
			Game.notify("Gruppe %d gespeichert (%d Einheiten)." % [gi, groups[gi].size()], Color(0.7, 0.9, 1.0))
		elif groups.has(gi):
			var arr: Array = groups[gi].filter(func(o): return is_instance_valid(o) and o.alive)
			groups[gi] = arr
			# Wer gerade mitfährt, wird über seinen Transporter ausgewählt.
			var shown: Array = []
			for o in arr:
				var pick_o = o.carrier if Transport.aboard(o) else o
				if not shown.has(pick_o):
					shown.append(pick_o)
			arr = shown
			if k.shift_pressed:
				for o in selection:
					if not arr.has(o) and own(o):
						arr.append(o)
			set_selection(arr)
			var now = Time.get_ticks_msec() / 1000.0
			if now - float(_last_group_t.get(gi, -9.0)) < 0.4 and not arr.is_empty():
				Game.cam.look_at_pos(arr[0].position)
			_last_group_t[gi] = now
		return
	match code:
		KEY_V:
			begin_guard()
		KEY_F:
			if k.ctrl_pressed:
				toggle_formation()
			else:
				var point = ground_at(mouse_pos())
				if point != null:
					face_at(point)
		KEY_I:
			focus_idle_harvester()
		KEY_S:
			if not selected_units().is_empty():
				Game.issue(["stop", Game.nids(selected_units())])
		KEY_D:
			begin_ability()
		KEY_C:
			begin_capture()
		KEY_U:
			unload_here()
		KEY_L:
			begin_unload()
		KEY_R:
			if single_building() != null:
				begin_rally(k.shift_pressed)
				return
			var hero = selected_hero()
			if hero != null:
				begin_ability(Heroes.SECONDARY[hero.def.ability])
		KEY_A:
			if k.ctrl_pressed:
				var arr: Array = Game.units.filter(func(u): return own(u) and u.def["role"] == "combat")
				set_selection(arr)
			else:
				begin_attackmove()
		KEY_SPACE:
			Game.cam.look_at_pos(Game.last_alert_pos)
		KEY_H:
			for b in Game.buildings:
				if b.owner_id == Game.human and b.def["role"] == "hq":
					Game.cam.look_at_pos(b.position)
					set_selection([b])
					break
		KEY_F1:
			if Game.hud != null:
				Game.hud.toggle_help()
		KEY_F2:
			focus_character()
		KEY_G:
			if Game.hud != null:
				Game.hud.toggle_powers()

## Schnellspeichern (F5) und Schnellladen des neuesten Stands (F9), wie im Pausenmenü.
func _quick_save(save: bool) -> void:
	var SaveGames = load("res://scripts/save_games.gd")
	if save:
		if not SaveGames.available():
			Game.notify("Speichern geht nur im laufenden Einzelspieler-Gefecht oder in einer Mission.", Color(1, 0.7, 0.45))
			return
		var path: String = SaveGames.save(get_tree().current_scene)
		Game.notify("Spielstand gespeichert (F9 lädt ihn)." if path != "" else "Speichern fehlgeschlagen.", Color(0.7, 1.0, 0.6) if path != "" else Color(1, 0.5, 0.4))
		return
	if Game.lockstep.online or Game.lockstep.replaying:
		return
	var entries: Array = SaveGames.list_files().filter(func(e): return e.version == SaveGames.FORMAT)
	if entries.is_empty():
		Game.notify("Noch kein Spielstand vorhanden. F5 speichert.", Color(1, 0.7, 0.45))
		return
	var state: Dictionary = SaveGames.read_state(entries[0].path)
	if state.is_empty():
		Game.notify("Der neueste Spielstand ist beschädigt.", Color(1, 0.5, 0.4))
		return
	Game.pending_save = state
	get_tree().paused = false
	get_tree().reload_current_scene()
