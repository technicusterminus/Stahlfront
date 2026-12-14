extends Control
## Minikarte: Gelände, Nebel, Objekte, Kamerasicht. Linksklick bewegt Kamera, Rechtsklick gibt Befehl.

var terrain_tex: ImageTexture
var fog_img: Image
var fog_tex: ImageTexture
var _t = 0.0
var _drag = false
var frame_style = "west"

func _ready() -> void:
	custom_minimum_size = Vector2(212, 212)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fog_img = Image.create(Game.GRID, Game.GRID, false, Image.FORMAT_RGBA8)
	fog_tex = ImageTexture.create_from_image(fog_img)

func set_terrain(img: Image) -> void:
	terrain_tex = ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.3
		_update_fog()
	queue_redraw()

var _seen_ver := -1

func _update_fog() -> void:
	if _seen_ver == Game.fog_version and fog_tex.get_width() == Game.GRID:
		return
	_seen_ver = Game.fog_version
	var data = PackedByteArray()
	data.resize(Game.GRID * Game.GRID * 4)
	for i in Game.GRID * Game.GRID:
		var a = 0
		if Game.fog_vis[i] == 0:
			a = 120 if Game.fog_exp[i] == 1 else 235
		data[i * 4] = 4
		data[i * 4 + 1] = 6
		data[i * 4 + 2] = 8
		data[i * 4 + 3] = a
	fog_img.set_data(Game.GRID, Game.GRID, false, Image.FORMAT_RGBA8, data)
	if fog_tex.get_width() != Game.GRID or fog_tex.get_height() != Game.GRID:
		# Kartengröße hat sich seit dem Anlegen geändert: Textur passend neu erzeugen
		fog_tex = ImageTexture.create_from_image(fog_img)
	else:
		fog_tex.update(fog_img)

func w2m(p: Vector3) -> Vector2:
	return Vector2((p.x + Game.HALF) / (Game.HALF * 2.0) * size.x, (p.z + Game.HALF) / (Game.HALF * 2.0) * size.y)

func m2w(m: Vector2) -> Vector3:
	var x = m.x / size.x * Game.HALF * 2.0 - Game.HALF
	var z = m.y / size.y * Game.HALF * 2.0 - Game.HALF
	return Vector3(x, Game.terrain.ground_y(x, z), z)

func _draw() -> void:
	var r = Rect2(Vector2.ZERO, size)
	if terrain_tex:
		draw_texture_rect(terrain_tex, r, false)
	for dp in Game.depots:
		if Game.is_explored(dp.position) and dp.supply > 0:
			draw_rect(Rect2(w2m(dp.position) - Vector2(3, 3), Vector2(6, 6)), Defs.RES_COLORS[dp.kind].lightened(0.2))
	for b in Game.buildings:
		if not b.alive or not b.visible:
			continue
		var c: Color = Game.players[b.owner_id]["color"]
		var s: float = b.half * 2.0 / (Game.HALF * 2.0) * size.x + 2.0
		var marker := Rect2(w2m(b.position) - Vector2(s, s) * 0.5, Vector2(s, s))
		if b.owner_id != Game.human and Game.allied(b.owner_id, Game.human):
			draw_rect(marker.grow(1.0), Color.SKY_BLUE)
		draw_rect(marker, c.lightened(0.15))
	draw_texture_rect(fog_tex, r, false)
	for u in Game.units:
		if not u.alive or not u.visible:
			continue
		var c: Color = Game.players[u.owner_id]["color"]
		var p = w2m(u.position)
		if u.owner_id != Game.human and Game.allied(u.owner_id, Game.human):
			draw_circle(p, 3.5, Color.SKY_BLUE)
		if u.selected:
			draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1, 1, 1))
		else:
			draw_rect(Rect2(p - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), c.lightened(0.3))
	# Kamerasicht
	if Game.ctrl != null:
		var producer = Game.ctrl.single_building()
		if producer != null and producer.has_rally:
			var goal := w2m(producer.rally)
			draw_dashed_line(w2m(producer.position),goal,Color.GOLD,1.5,4)
			draw_arc(goal,4,0,TAU,16,Color.GOLD,2,true)
		for unit in Game.ctrl.selected_units():
			if unit.order == "guard":
				draw_arc(w2m(unit.guard_pos), 4, 0, TAU, 14, Color.SKY_BLUE, 1.5)
				break
			if not unit.waypoints.is_empty():
				var prev := w2m(unit.position)
				var point := w2m(unit.dest)
				draw_line(prev, point, Color.GOLD, 1.5)
				draw_circle(point, 2, Color.GOLD)
				for leg in unit.waypoints:
					prev = point
					point = w2m(leg.goal)
					draw_line(prev, point, Color.GOLD, 1.5)
					draw_circle(point, 2, Color.GOLD)
				break
	var cam: Camera3D = Game.cam.cam
	var vs = get_viewport().get_visible_rect().size
	var pts: Array = []
	for sc in [Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y - 236), Vector2(0, vs.y - 236)]:
		var o = cam.project_ray_origin(sc)
		var n = cam.project_ray_normal(sc)
		if n.y >= -0.01:
			n.y = -0.01
		var t = (Game.cam.position.y - o.y) / n.y
		var gp = o + n * t
		pts.append(w2m(gp))
	for i in 4:
		draw_line(pts[i], pts[(i + 1) % 4], Color(1, 1, 1, 0.8), 1.5)
	# Gefechtsereignis: pulsierender goldener Kreis
	if Game.has_meta("event_marks"):
		var pulse: float = 0.5 + 0.5 * sin(Game.time * 5.0)
		for ep in Game.get_meta("event_marks"):
			draw_arc(w2m(ep), 6.0 + pulse * 4.0, 0, TAU, 24, Color(1.0, 0.85, 0.3, 0.6 + 0.4 * pulse), 2.0)
			draw_circle(w2m(ep), 2.5, Color(1.0, 0.9, 0.4))
	if Game.outposts != null and is_instance_valid(Game.outposts):
		for s in Game.outposts.sites:
			if Game.spectator or Game.lockstep.replaying or Game.is_explored(s["pos"]):
				var oc: Color = Color(0.9, 0.9, 0.85) if int(s["owner"]) < 0 else Game.players[int(s["owner"])]["color"]
				draw_rect(Rect2(w2m(s["pos"]) - Vector2(3, 3), Vector2(6, 6)), Color(0, 0, 0, 0.7))
				draw_rect(Rect2(w2m(s["pos"]) - Vector2(2, 2), Vector2(4, 4)), oc)
	var control = Game.coastal_control
	if control != null:
		for site in control.sites:
			draw_circle(w2m(site["land"]), 4.0, control.color_of(site["land_owner"], Color(1.0, 0.82, 0.35)), false, 2.0)
			draw_circle(w2m(site["sea"]), 2.5, control.color_of(site["sea_owner"], Color(0.42, 0.86, 1.0)))
	# Alarm
	if Game.time - Game._alert_t < 4.0 and int(Game.time * 4) % 2 == 0:
		draw_arc(w2m(Game.last_alert_pos), 9.0, 0, TAU, 20, Color(1, 0.3, 0.2), 2.0)
	_frame(r)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				if Game.ctrl.mode in ["attackmove", "guard", "power", "super", "rally"]:
					var g = m2w(mb.position)
					if Game.ctrl.mode == "rally":
						Game.ctrl.command_at(g, null, false)
					elif Game.ctrl.mode == "attackmove":
						Game.ctrl.command_at(g, null, true, mb.shift_pressed)
					elif Game.ctrl.mode == "guard":
						Game.ctrl.guard_at(g)
					elif Game.ctrl.mode == "power":
						Game.issue(["power", String(Game.ctrl.power_data.id), g])
					else:
						Game.issue(["super", Game.nid(Game.ctrl.super_bld), g])
					Game.ctrl.cancel_mode()
					_drag = false
				else:
					Game.cam.look_at_pos(m2w(mb.position))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if Game.ctrl.mode != "":
				Game.ctrl.cancel_mode()
			elif not Game.spectator:
				Game.ctrl.command_at(m2w(mb.position), null, false, mb.shift_pressed)
			accept_event()
	elif event is InputEventMouseMotion and _drag:
		Game.cam.look_at_pos(m2w((event as InputEventMouseMotion).position))
		accept_event()

## Radarlinie in der Farbe der Fraktion, zieht langsam über die Karte.
func _sweep(r: Rect2, col: Color, period: float) -> void:
	var t := fmod(Time.get_ticks_msec() / period, 1.0)
	var y := r.position.y + r.size.y * t
	draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(col, 0.35), 2.0)
	draw_line(Vector2(r.position.x, y - 3.0), Vector2(r.end.x, y - 3.0), Color(col, 0.12), 4.0)

## Kartenrahmen im Stil der Fraktion.
func _frame(r: Rect2) -> void:
	match frame_style:
		"red":
			draw_rect(r, Color(0.8, 0.62, 0.3), false, 3.5)
			draw_rect(r.grow(-3.0), Color(0.4, 0.07, 0.05), false, 1.5)
			for p in [r.position + Vector2(6, 6), Vector2(r.end.x - 6, r.position.y + 6), Vector2(r.position.x + 6, r.end.y - 6), r.end - Vector2(6, 6)]:
				draw_circle(p, 3.0, Color(0.85, 0.66, 0.32))
			_sweep(r, Color(1.0, 0.62, 0.25), 5000.0)
		"shadow":
			draw_rect(r, Color(0.16, 0.1, 0.05), false, 6.0)
			draw_rect(r.grow(-3.0), Color(0.45, 0.3, 0.15), false, 1.5)
			for p in [r.position + Vector2(5, 5), Vector2(r.end.x - 5, r.position.y + 5), Vector2(r.position.x + 5, r.end.y - 5), r.end - Vector2(5, 5)]:
				draw_circle(p, 2.4, Color(0.3, 0.29, 0.28))
			_sweep(r, Color(1.0, 0.85, 0.45), 6500.0)
		_:
			draw_rect(r, Color(0.3, 0.7, 0.95, 0.45), false, 1.5)
			var l = 18.0
			var c = Color(0.55, 0.95, 1.0)
			for corner in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
				var p: Vector2 = corner[0]
				draw_line(p, p + Vector2(l * corner[1], 0), c, 2.5)
				draw_line(p, p + Vector2(0, l * corner[2]), c, 2.5)
			_sweep(r, Color(0.4, 0.95, 1.0), 4000.0)
