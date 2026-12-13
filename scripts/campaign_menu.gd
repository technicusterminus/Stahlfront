extends RefCounted
## Drei Feldzüge mit eigener Kapitelwahl und ein separater Einstieg in die Tutorials.

const Missions = preload("res://scripts/missions.gd")

const CAMPAIGN_TITLES := {
	"west": "Das Licht über Lysa",
	"red": "Der lange Marsch nach Aurelia",
	"shadow": "Wer am Feuer sitzt",
}

const COVER_ART := {
	"west": preload("res://models/story/s_c1_intro.jpg"),
	"red": preload("res://models/story/s_r1_intro.jpg"),
	"shadow": preload("res://models/story/s_s1_intro.jpg"),
}
const UITheme = preload("res://scripts/ui_theme.gd")

static func cover(hud, faction: String, on_press: Callable) -> Button:
	var name_: String = Defs.factions[faction].name
	var color: Color = Defs.factions[faction].color.lightened(0.4)
	var card: Button = hud._button("", on_press)
	card.name = "Feldzug_" + faction
	card.accessibility_name = "%s · %s" % [name_, CAMPAIGN_TITLES[faction]]
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.custom_minimum_size = Vector2(215, 178)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	card.resized.connect(func(): card.custom_minimum_size.y = clampf(card.size.x * 0.69, 168, 275))
	var art := TextureRect.new()
	art.texture = COVER_ART[faction]
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(art)
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color(0.02, 0.03, 0.04, 0), Color(0.02, 0.03, 0.04, 0.99)])
	gradient.fill_from = Vector2(0.5, 0.23)
	gradient.fill_to = Vector2(0.5, 0.92)
	var shade := TextureRect.new()
	shade.texture = gradient
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shade)
	var text := VBoxContainer.new()
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = 14
	text.offset_right = -12
	text.offset_bottom = -12
	text.alignment = BoxContainer.ALIGNMENT_END
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(text)
	var faction_label: Label = hud._label(name_.to_upper(), 14, color)
	faction_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(faction_label)
	var title: Label = hud._label(CAMPAIGN_TITLES[faction], 25, Color.WHITE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(title)
	var edge := ColorRect.new()
	edge.color = color
	edge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(edge)
	var highlight := func():
		var active: bool = card.is_hovered() or card.has_focus()
		edge.offset_top = -5 if active else -2
		art.modulate = Color.WHITE if active else Color(0.85, 0.85, 0.85)
	card.mouse_entered.connect(highlight)
	card.mouse_exited.connect(highlight)
	card.focus_entered.connect(highlight)
	card.focus_exited.connect(highlight)
	highlight.call()
	return card

static func open(hud, section: String = "") -> void:
	var layer = hud._dim_layer()
	layer.color = Color(0.02, 0.04, 0.08, 0.97)
	layer.set_meta("music", "campaign")
	var fac: String = section if CAMPAIGN_TITLES.has(section) else hud._cfg.faction
	Game.mission_faction = fac
	var tutorial := section == "tutorial"
	# Kampagnenmenü im Stil der Kampagnenfraktion: Tönung, Glanz und Bewegung; beim Schließen zurück zur Menüfraktion
	var tint: Color = hud.MENU_TINT.get(fac, hud.MENU_TINT["west"])
	layer.color = Color(tint.r, tint.g, tint.b, 0.97)
	hud.apply_faction(fac)
	layer.tree_exiting.connect(func():
		if is_instance_valid(hud):
			hud.apply_faction(String(hud._cfg.faction)))
	if not tutorial:
		var canvas := TextureRect.new()
		canvas.texture = COVER_ART[fac]
		canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		canvas.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		canvas.modulate = Color(0.69, 0.69, 0.73)
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(canvas)
	var p: PanelContainer = hud._center_panel(layer, 760)
	p.theme = UITheme.build(fac)
	p.material = hud._sheen
	var v: VBoxContainer = p.get_child(0)
	var ids: Array = Missions.ids("tutorial") if tutorial else Missions.campaign_ids(fac)
	var completed := Missions.done_list()
	if tutorial:
		var pick := OptionButton.new()
		var factions := ["west", "red", "shadow"]
		for faction in factions:
			pick.add_item(Defs.factions[faction].name)
		pick.select(factions.find(fac))
		pick.item_selected.connect(func(i):
			Game.mission_faction = factions[i]
			p.theme = UITheme.build(factions[i])
			hud.apply_faction(factions[i]))
		pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(pick)
	else:
		v.add_child(hud._label("Kampagne  /  " + String(Defs.factions[fac].name), 16, Defs.factions[fac].color.lightened(0.5)))
	v.add_child(hud._label("Grundausbildung" if tutorial else CAMPAIGN_TITLES[fac], 30, Color.WHITE))
	var completed_count := ids.filter(func(id): return completed.has(id)).size()
	v.add_child(hud._label("%d von %d %s abgeschlossen" % [completed_count, ids.size(), "Übungen" if tutorial else "Kapiteln"], 14))
	if not tutorial:
		var next_id: String = ids.back()
		for id in ids:
			if not completed.has(id) and Missions.unlocked(id):
				next_id = id
				break
		var action := "Feldzug beginnen" if completed_count == 0 else ("Feldzug fortsetzen" if completed_count < ids.size() else "Finale erneut spielen")
		var next: Button = hud._button(action + "   ›   " + Missions.by_id(next_id).title, _launch.bind(hud, layer, next_id), Vector2(0, 52))
		next.theme_type_variation = "PrimaryButton"
		v.add_child(next)
	var scroll := ScrollContainer.new()
	scroll.name = "KapitelListe"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var chapters := VBoxContainer.new()
	chapters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapters.add_theme_constant_override("separation", 4)
	scroll.add_child(chapters)
	for id in ids:
		chapters.add_child(_row(hud, layer, id))
	var resize_list := func():
		scroll.custom_minimum_size.y = clampf(chapters.get_combined_minimum_size().y, 80, maxf(80, layer.size.y - (205 if tutorial else 270)))
	layer.resized.connect(resize_list)
	chapters.minimum_size_changed.connect(resize_list)
	resize_list.call_deferred()
	v.add_child(HSeparator.new())
	v.add_child(hud._button("Zurück", func(): layer.queue_free(), Vector2(140, 40)))

static func _launch(hud, layer: Control, id: String) -> void:
	# Auch alte Kampagnen und ein Verlassen des Siegbildschirms ohne Wahl sind gültig.
	var chapter := Missions.order_chapter(id)
	if chapter != "" and Missions.order_for(id).is_empty():
		var overlay := ColorRect.new()
		overlay.color = Color(0.01, 0.02, 0.04, 0.94)
		layer.add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var panel: PanelContainer = hud._center_panel(overlay, 620)
		panel.theme = UITheme.build(Missions.by_id(id).faction)
		var box: VBoxContainer = panel.get_child(0)
		var next: Button = hud._button("Einsatzbesprechung", func():
			layer.queue_free()
			hud.start_mission(id), Vector2(0, 44))
		add_orders(box, next, chapter, "", Missions.choose_order)
		box.add_child(next)
		box.add_child(hud._button("Zurück", func():
			layer.queue_free()
			open.call_deferred(hud, Missions.by_id(id).faction)))
		return
	layer.queue_free()
	hud.start_mission(id)

static func add_orders(box: VBoxContainer, next: Button, id: String, current: String, save: Callable) -> void:
	var plan: Dictionary = Missions.Orders.PLANS[id]
	var title := Label.new()
	title.text = "Ab " + Missions.by_id(id).title + " · bis zum Finale"
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)
	var question := Label.new()
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.text = plan.question
	box.add_child(question)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	box.add_child(cards)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "Die Wahl wird gespeichert. Ein erneuter Sieg erlaubt eine neue Wahl."
	box.add_child(status)
	next.disabled = current.is_empty()
	var group := ButtonGroup.new()
	for route in Missions.Orders.ROUTES:
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_child(card)
		var button := Button.new()
		button.name = route
		button.text = plan[route]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0, 52)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = current == route
		card.add_child(button)
		var effect := Label.new()
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.add_theme_font_size_override("font_size", 14)
		effect.text = Missions.Orders.EFFECT[route]
		card.add_child(effect)
		button.pressed.connect(func():
			next.disabled = not save.call(id, route)
			status.text = "Speichern fehlgeschlagen. Bitte erneut wählen." if next.disabled else "Gespeichert · " + plan[route])

static func _row(hud, layer: Control, id: String) -> Control:
	var m: Dictionary = Missions.by_id(id)
	var open_: bool = Missions.unlocked(id)
	var done: bool = Missions.is_done(id)
	var bonuses: Array = Missions.bonus_list(id)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var mark: String = "✔  " if done else ("    " if open_ else "🔒 ")
	var title := mark + String(m["title"])
	if not bonuses.is_empty():
		title += " · Bonus"
	var b = hud._button(title, _launch.bind(hud, layer, id), Vector2(430, 40))
	b.disabled = not open_
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not bonuses.is_empty():
		var results := PackedStringArray()
		for objective in m.get("objectives", []):
			if bonuses.has(objective.id):
				results.append(String(objective.get("result", objective.text)))
		b.tooltip_text = "\n".join(results)
	row.add_child(b)
	var first: String = String(m["brief"]).split("\n")[0]
	var chapter := Missions.order_chapter(id)
	if open_ and chapter != "":
		var order := Missions.order_for(id)
		first = "Entscheidung vor dem Start ausstehend" if order.is_empty() else "Deine Wahl · " + Missions.Orders.PLANS[chapter][order]
	if open_ and m.kind == "campaign":
		var veterans := Missions.Veterans.roster_for(m, Missions._progress())
		if not veterans.is_empty():
			first = "%d Veteranen · %s" % [veterans.size(), first]
	if first.length() > 92:
		first = first.substr(0, 90) + "…"
	var l = hud._label(first, 12, Color(0.62, 0.7, 0.78))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(290, 0)
	row.add_child(l)
	return row
