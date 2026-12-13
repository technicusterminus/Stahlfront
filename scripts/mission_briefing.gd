extends ColorRect
## Einsatzkarte und Startaufstellung aus dem bereits aufgebauten Gefecht.

const PAPER := Color("#e8e2cf")
const INK := Color("#16201e")
const HOME := Color("#8ee4e5")
const TARGET := Color("#ffde72")

func setup(runner) -> void:
	var m: Dictionary = runner.m
	var faction: Dictionary = Defs.factions[Game.players[0].faction]
	var accent: Color = faction.color.lightened(0.48)
	var fid: String = String(Game.hud.cur_faction)
	var tint: Color = Game.hud.MENU_TINT.get(fid, Game.hud.MENU_TINT["west"])
	tint.a = 0.95
	color = tint
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Game.hud.root.theme
	var art_path := "res://models/story/s_%s_intro.jpg" % m.id
	if ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.texture = load(art_path)
		art.modulate = Color(0.67, 0.67, 0.67)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.material = Game.hud._sheen
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	layout.add_child(runner._lbl({"west": "Lagebesprechung", "red": "Befehlsausgabe", "shadow": "Geheimes Dossier"}.get(fid, "Einsatzbesprechung") + "  /  " + String(faction.name), 14, accent))
	layout.add_child(runner._lbl(m.title, 28, Color.WHITE))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var columns := BoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	scroll.add_child(columns)
	var first: Dictionary = {}
	for objective in runner._objs:
		if not objective.get("optional", false):
			first = objective
			break
	columns.add_child(_terrain_chart(runner, runner._objective_destination(first)))
	var orders := VBoxContainer.new()
	orders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orders.add_theme_constant_override("separation", 9)
	columns.add_child(orders)
	if m.kind == "campaign":
		preload("res://scripts/campaign_chronicle.gd").add_page(orders, runner)
	if m.has("order") or m.has("legacy_route"):
		var plan: Dictionary = runner.Missions.Orders.PLANS[runner.Missions.order_chapter(m.id)]
		var choice: String = runner.main.match_config.campaign_order
		orders.add_child(runner._lbl("Deine Wahl · " + plan[choice], 17, accent))
		var build := PackedStringArray()
		for goal in runner._objs:
			if goal.id not in ["base_supply", "base_factory", "base_fort"]:
				continue
			for part in goal.c.c if goal.c.t == "all" else [goal.c]:
				if part.t == "build":
					var count := "%d × " % part.n if part.get("n", 1) > 1 else ""
					build.append(count + Defs.buildings[m.faction + "_" + part.role].name)
		if not build.is_empty():
			orders.add_child(runner._lbl("Basis · " + "  /  ".join(build), 15))
	var veterans: Array = runner.main.match_config.get("veterans", [])
	if not veterans.is_empty():
		var details := PackedStringArray()
		for unit in veterans:
			details.append("%s (%s)" % [Defs.units[unit.id].name, Defs.RANK_NAMES[unit.rank]])
		orders.add_child(runner._lbl("Veteranen nach der Landung" if m.id == "c2" else "Aus dem letzten Einsatz", 15, accent))
		orders.add_child(runner._lbl(" · ".join(details), 14))
	if not first.is_empty():
		orders.add_child(runner._lbl("Erster Auftrag", 15, accent))
		orders.add_child(runner._lbl(String(first.text), 20, Color.WHITE))
	orders.add_child(runner._lbl(m.brief, 16))
	_add_units(orders, runner, accent)
	var remaining: int = runner._objs.size() - int(not first.is_empty())
	if remaining > 0:
		var toggle := Button.new()
		toggle.text = "Weitere Ziele (%d)" % remaining
		toggle.toggle_mode = true
		toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		orders.add_child(toggle)
		var other := VBoxContainer.new()
		other.visible = false
		orders.add_child(other)
		for objective in runner._objs:
			if objective != first:
				var prefix := "Optional · " if objective.get("optional", false) else "•  "
				if objective.has("pickup"):
					prefix = "Zwei aus drei · "
				other.add_child(runner._lbl(prefix + String(objective.text), 15))
		toggle.toggled.connect(other.set_visible)
	var start := Button.new()
	start.text = {"west": "Einsatz freigeben", "red": "Zum Angriff!", "shadow": "Ausschwärmen"}.get(fid, "Mission starten")
	start.theme_type_variation = "PrimaryButton"
	start.custom_minimum_size = Vector2(190, 45)
	start.size_flags_horizontal = Control.SIZE_SHRINK_END
	start.pressed.connect(runner._start_mission, CONNECT_ONE_SHOT)
	layout.add_child(start)
	var fit := func():
		var narrow := size.x < 720
		columns.vertical = narrow
		columns.move_child(orders, 0 if narrow else 1)
		panel.custom_minimum_size = Vector2(minf(980, size.x - 24), minf(680, size.y - 24))
		panel.reset_size()
	resized.connect(fit)
	fit.call()

func _terrain_chart(runner, target: Vector3) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.add_child(runner._lbl(runner.m.map.name, 19, PAPER))
	var chart := TextureRect.new()
	chart.name = "Einsatzkarte"
	chart.custom_minimum_size = Vector2(224, 224)
	chart.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chart.texture = Game.hud.minimap.terrain_tex
	col.add_child(chart)
	var points: Array[Vector3] = [Game.players[0].start]
	col.add_child(runner._lbl("◆   Eigener Start", 15, HOME))
	for site in runner.m.map.get("sites", []):
		if site.has("label") and Game.sites.has(site.name):
			col.add_child(runner._lbl("%d    %s" % [points.size(), site.label], 15, PAPER))
			points.append(Game.sites[site.name])
	if target.is_finite():
		col.add_child(runner._lbl("◎   Erster Auftrag", 15, TARGET))
	chart.draw.connect(func():
		chart.draw_rect(Rect2(Vector2.ZERO, chart.size), PAPER.darkened(0.32), false, 2)
		for i in points.size():
			var pos := (Vector2(points[i].x, points[i].z) / (2.0 * Game.HALF) + Vector2(0.5, 0.5)) * chart.size
			pos = pos.clamp(Vector2(11, 11), chart.size - Vector2(11, 11))
			chart.draw_circle(pos, 10, INK, true, -1, true)
			chart.draw_circle(pos, 9, HOME if i == 0 else PAPER, false, 1.5, true)
			chart.draw_string(chart.get_theme_default_font(), pos + Vector2(-9, 5), "◆" if i == 0 else str(i),
				HORIZONTAL_ALIGNMENT_CENTER, 18, 13, HOME if i == 0 else PAPER)
		if target.is_finite():
			var pos := (Vector2(target.x, target.z) / (2.0 * Game.HALF) + Vector2(0.5, 0.5)) * chart.size
			chart.draw_circle(pos, 13, INK, false, 5, true)
			chart.draw_circle(pos, 13, TARGET, false, 2.5, true))
	return col

func _add_units(parent: Container, runner, accent: Color) -> void:
	var forces := {}
	for u in Game.units:
		if u.owner_id != Game.human or not u.alive or u.has_meta("truce"):
			continue
		var title: String = u.def.name
		if not forces.has(title):
			forces[title] = {"id": u.def.id, "count": 0}
		forces[title].count += 1
	if forces.is_empty():
		return
	parent.add_child(runner._lbl("Einheiten zu Beginn", 15, accent))
	var roster := HFlowContainer.new()
	roster.add_theme_constant_override("h_separation", 16)
	parent.add_child(roster)
	for title in forces:
		var entry := HBoxContainer.new()
		roster.add_child(entry)
		var portrait: Texture2D = runner._portrait(runner.PORTRAITS.get(title, ""))
		var icon_path := "res://models/icons/%s.png" % forces[title].id
		if portrait != null or ResourceLoader.exists(icon_path):
			var image := TextureRect.new()
			image.texture = portrait if portrait != null else Game.hud._icon(forces[title].id)
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.custom_minimum_size = Vector2(42, 42)
			entry.add_child(image)
		entry.add_child(Game.hud._label("%d × %s" % [forces[title].count, title], 14, PAPER))
