extends CanvasLayer
const Upgrades = preload("res://scripts/upgrades.gd")
const CommandTile = preload("res://scripts/command_tile.gd")
const Heroes = preload("res://scripts/heroes.gd")
## Benutzeroberfläche: Kopfleiste, Kommandoleiste, Minikarte, Meldungen, Menüs.

const MinimapScript = preload("res://scripts/minimap.gd")
const SaveGames = preload("res://scripts/save_games.gd")
const Playtest = preload("res://scripts/playtest.gd")
const UITheme = preload("res://scripts/ui_theme.gd")
const EmblemScript = preload("res://scripts/emblem.gd")

signal start_requested(cfg: Dictionary)

var root: Control
var match_chat: PanelContainer
var save_button: Button
var load_button: Button
var overlay: Control
var top: PanelContainer
var bottom: PanelContainer
var lbl_faction: Label
var lbl_credits: Label
var res_box: HBoxContainer
var res_lbls = {}
var lbl_power: Label
var power_bar: ProgressBar
var btn_rank: Button
var lbl_super: Label
var lbl_time: Label
var lbl_daytime: Label
var minimap
var info_title: Label
var info_sub: Label
var info_hp: ProgressBar
var info_hp_lbl: Label
var info_status: Label
var opening_hint: Label
var coastal_status: Label
var idle_harvester_button: Button
var character_button: Button
var harvest_plan_button: MenuButton
var _opening_supply_site = null
var queue_box: HBoxContainer
var prod_bar: ProgressBar
var grid: GridContainer
var action_grid: GridContainer
var msg_box: VBoxContainer
var powers_panel: PanelContainer
var powers_list: VBoxContainer
var pause_panel: Control
var help_panel: PanelContainer
var menu_layer: Control
var _menu_panel: Control   # Haupttafel des Startmenüs, bekommt Glanz und Tönung der gewählten Fraktion
var end_layer: Control
var thm: Theme
var _themes := {}
var ui = {}
var cur_faction = "west"
var emblem
var btn_help: Button
var btn_menu: Button
var accent = Color(0.35, 0.65, 1.0)

var _sig = ""
var _btns: Array = []
var _refresh_t = 0.0
var _sell_armed = 0.0
var _surrender_armed = false
var _opening_complete := false
var tasks_panel: PanelContainer   # Auftragsliste im freien Gefecht, oben links, einklappbar
var _tasks_fold: Button
var _tasks_body: VBoxContainer
const Maps = preload("res://scripts/maps.gd")
const CampaignMenu = preload("res://scripts/campaign_menu.gd")
const MissionData = preload("res://scripts/missions.gd")
var _cfg = {"faction": "west", "enemies": 1, "difficulty": 1, "spectate": false, "hour": 9.0, "daycycle": 14.0}
var _map_layer: Control = null

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = thm
	add_child(root)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	root.add_child(overlay)
	_build_top()
	_build_bottom()
	_build_messages()
	_build_powers()
	_build_help()
	_build_pause()
	Game.message.connect(add_message)
	Game.match_ended.connect(_on_match_end)
	set_game_ui(false)

# ---------------------------------------------------------------- Theme

func _sb(bg: Color, border := Color(0, 0, 0, 0), radius := 6, bw := 1, margin := 8.0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.6
	s.content_margin_bottom = margin * 0.6
	return s

func _make_theme() -> void:
	apply_faction("west")

## Wechselt die gesamte Oberfläche (Texturen, Schrift, Wortschatz, Emblem, Kartenrahmen).
func apply_faction(fid: String) -> void:
	cur_faction = fid
	ui = UITheme.vocab(fid)
	# Beim Wechsel greifen Textlayouts noch auf die vorherige Schrift zu.
	if not _themes.has(fid):
		_themes[fid] = UITheme.build(fid)
	thm = _themes[fid]
	if root != null and root.theme != thm:
		root.theme = thm
	if emblem != null:
		emblem.set_faction(fid, Defs.factions[fid]["color"])
	if btn_help != null:
		btn_help.text = ui["help"]
		btn_menu.text = ui["menu"]
	if minimap != null:
		minimap.frame_style = fid
	_apply_motion(fid)
	_style_menu(fid)
	if top != null:
		top.queue_redraw()

## Westbund: Glanzstreifen über den Leisten, Knöpfe heben sich beim Überfahren. Andere Fraktionen bleiben ruhig.
const SHEEN := """shader_type canvas_item;
uniform float speed = 0.25;
uniform vec3 tint = vec3(0.21, 0.95, 1.0);
uniform float strength = 0.16;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float x = fract(TIME * speed) * 1.6 - 0.3;
	vec2 sp = FRAGCOORD.xy * SCREEN_PIXEL_SIZE;
	float band = smoothstep(0.06, 0.0, abs(sp.x - x - sp.y * 0.08));
	c.rgb += tint * band * strength * c.a;
	COLOR = c;
}"""
var _sheen: ShaderMaterial

func _apply_motion(fid: String) -> void:
	if _sheen == null:
		var sh := Shader.new()
		sh.code = SHEEN
		_sheen = ShaderMaterial.new()
		_sheen.shader = sh
	for pnl in [top, bottom]:
		if pnl != null:
			pnl.material = _sheen
	# Westbund kühles Glas, Rote Allianz warmer Messingschimmer, Schattenfront mattes Lampenlicht
	var looks := {"west": [Color(0.21, 0.95, 1.0), 0.16, 0.25], "red": [Color(1.0, 0.7, 0.3), 0.12, 0.2], "shadow": [Color(1.0, 0.82, 0.4), 0.08, 0.15]}
	var lk: Array = looks.get(fid, looks["west"])
	_sheen.set_shader_parameter("tint", lk[0])
	_sheen.set_shader_parameter("strength", lk[1])
	_sheen.set_shader_parameter("speed", lk[2])
	if not get_tree().node_added.is_connected(_hook_button):
		get_tree().node_added.connect(_hook_button)

func _hook_button(n: Node) -> void:
	if n is BaseButton and not n.has_meta("lift"):
		n.set_meta("lift", true)
		n.mouse_entered.connect(_lift.bind(n, true))
		n.mouse_exited.connect(_lift.bind(n, false))

## Überfahren je Fraktion: Westbund hebt sanft an, Rote Allianz springt wie ein Plakat auf, Schattenfront kippt schief.
func _lift(b: Control, on: bool) -> void:
	if not is_instance_valid(b):
		return
	on = on and not (b is BaseButton and b.disabled)
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	match cur_faction:
		"red":
			if on:
				tw.tween_property(b, "scale", Vector2(1.07, 1.07), 0.06)
				tw.tween_property(b, "scale", Vector2(1.03, 1.03), 0.08)
			else:
				tw.tween_property(b, "scale", Vector2.ONE, 0.08)
		"shadow":
			tw.set_parallel()
			tw.tween_property(b, "rotation", deg_to_rad(-1.5 if (b.get_instance_id() % 2) == 0 else 1.5) if on else 0.0, 0.08)
			tw.tween_property(b, "scale", Vector2(1.02, 1.02) if on else Vector2.ONE, 0.08)
		_:
			tw.tween_property(b, "scale", Vector2(1.04, 1.04) if on else Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)

func _label(text: String, size := 14, col := Color(0, 0, 0, 0)) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if col.a > 0.0:
		l.add_theme_color_override("font_color", col)
	return l

func _button(text: String, cb: Callable, min_size := Vector2(0, 0)) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	if cb.is_valid():
		b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	return b

# ---------------------------------------------------------------- Aufbau

func _build_top() -> void:
	# Ressourcenleiste als Trapez oben in der Mitte: schmaler als der Bildschirm, nach unten eingezogen
	top = PanelContainer.new()
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 0
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 46
	room.content_margin_right = 46
	room.content_margin_top = 8
	room.content_margin_bottom = 10
	top.add_theme_stylebox_override("panel", room)
	top.draw.connect(_draw_top_trapez)
	root.add_child(top)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	top.add_child(h)
	emblem = EmblemScript.new()
	h.add_child(emblem)
	lbl_faction = _label("STAHLFRONT", 17, Color(1, 1, 1))
	h.add_child(lbl_faction)
	lbl_credits = _label("Credits 0", 16, Color(1.0, 0.86, 0.4))
	lbl_credits.tooltip_text = "Credits: Sammler holen Nachschub aus Depots und liefern ihn am Nachschubzentrum ab."
	lbl_credits.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl_credits.gui_input.connect(_on_resource_input.bind("supply"))
	h.add_child(lbl_credits)
	res_box = HBoxContainer.new()
	res_box.add_theme_constant_override("separation", 12)
	h.add_child(res_box)
	for k in Defs.RES_KINDS:
		var rl = _label("", 14, Defs.RES_COLORS[k].lightened(0.35))
		rl.mouse_filter = Control.MOUSE_FILTER_PASS
		rl.tooltip_text = _res_tip(k)
		if k != "steel":
			rl.gui_input.connect(_on_resource_input.bind(k))
		res_box.add_child(rl)
		res_lbls[k] = rl
	harvest_plan_button = MenuButton.new()
	harvest_plan_button.text = "Nachschubplan"
	harvest_plan_button.focus_mode = Control.FOCUS_NONE
	harvest_plan_button.tooltip_text = "Verteilt freie und sammelnde Fahrzeuge. Geladene Fracht wird zuerst abgeliefert."
	var plans := harvest_plan_button.get_popup()
	plans.add_item("Ausgewogen")
	plans.add_item("Stahlproduktion")
	plans.add_item("Forschung")
	plans.id_pressed.connect(func(index: int):
		Game.issue(["harvest_plan", ["balanced", "steel", "research"][index]]))
	h.add_child(harvest_plan_button)
	var pv = HBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	h.add_child(pv)
	lbl_power = _label("Strom 0/0", 15)
	lbl_power.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl_power.tooltip_text = "Strom: Erzeugung / Verbrauch. Bei Mangel halbiert sich die Produktion, Abwehr und Superwaffe fallen aus."
	pv.add_child(lbl_power)
	power_bar = ProgressBar.new()
	power_bar.custom_minimum_size = Vector2(110, 10)
	power_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	power_bar.show_percentage = false
	pv.add_child(power_bar)
	btn_rank = _button("General Rang 1", toggle_powers)
	btn_rank.tooltip_text = "Generalsfähigkeiten (Taste G). Beförderungen durch Abschüsse bringen Punkte."
	h.add_child(btn_rank)
	lbl_super = _label("", 15, Color(0.7, 0.9, 1.0))
	h.add_child(lbl_super)
	lbl_time = _label("00:00", 15, Color(0.7, 0.78, 0.85))
	h.add_child(lbl_time)
	lbl_daytime = _label("09:00 Tag", 15, Color(1.0, 0.9, 0.6))
	lbl_daytime.tooltip_text = "Uhrzeit im Spiel. Nachts sehen Einheiten und Gebäude weniger weit."
	lbl_daytime.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(lbl_daytime)
	# Hilfe und Menü sitzen eigenständig oben rechts, damit die Trapezleiste schmal bleibt
	var corner := HBoxContainer.new()
	corner.add_theme_constant_override("separation", 6)
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -10
	corner.offset_top = 8
	root.add_child(corner)
	btn_help = _button("Hilfe (F1)", toggle_help)
	corner.add_child(btn_help)
	btn_menu = _button("Menü (Esc)", toggle_pause)
	corner.add_child(btn_menu)

## Trapezform der Kopfleiste in den Farben der Fraktion.
func _draw_top_trapez() -> void:
	var w := top.size.x
	var hgt := top.size.y
	var slant := 36.0
	var fill := Color(0.03, 0.09, 0.18, 0.9)
	var rim := Color("36f3ff")
	match cur_faction:
		"red":
			fill = Color(0.13, 0.12, 0.11, 0.95)
			rim = Color("d97706")
		"shadow":
			fill = Color(0.16, 0.2, 0.16, 0.93)
			rim = Color("b07a3a")
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - slant, hgt), Vector2(slant, hgt)])
	top.draw_colored_polygon(pts, fill)
	top.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(slant, hgt), Vector2(w - slant, hgt), Vector2(w, 0)]), rim, 2.0, true)
	top.draw_line(Vector2(slant + 6, hgt - 4), Vector2(w - slant - 6, hgt - 4), Color(rim, 0.25), 1.0)

func _build_bottom() -> void:
	bottom = PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -236
	bottom.offset_left = 8
	bottom.offset_right = -8
	bottom.offset_bottom = -6
	root.add_child(bottom)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bottom.add_child(h)
	minimap = MinimapScript.new()
	h.add_child(minimap)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	h.add_child(info)
	var title_row := HBoxContainer.new()
	info.add_child(title_row)
	character_button = _button("F2", func(): Game.ctrl.focus_character())
	character_button.add_theme_constant_override("icon_max_width", 38)
	character_button.hide()
	title_row.add_child(character_button)
	info_title = _label("", 20, Color(1, 1, 1))
	title_row.add_child(info_title)
	info_sub = _label("", 13, Color(0.65, 0.75, 0.85))
	info.add_child(info_sub)
	var hpbox = HBoxContainer.new()
	info.add_child(hpbox)
	info_hp = ProgressBar.new()
	info_hp.custom_minimum_size = Vector2(260, 16)
	info_hp.add_theme_stylebox_override("background", UITheme.bar_back())
	info_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_hp.show_percentage = false
	hpbox.add_child(info_hp)
	info_hp_lbl = _label("", 13)
	hpbox.add_child(info_hp_lbl)
	info_status = _label("", 14, Color(0.85, 0.9, 0.95))
	info_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_status.custom_minimum_size = Vector2(300, 0)
	info.add_child(info_status)
	prod_bar = ProgressBar.new()
	prod_bar.show_percentage = false
	prod_bar.custom_minimum_size = Vector2(260, 10)
	prod_bar.add_theme_stylebox_override("background", UITheme.bar_back())
	prod_bar.add_theme_stylebox_override("fill", UITheme.bar_fill(Color("7dd3fc"), Color("38bdf8"), Color("0369a1")))
	info.add_child(prod_bar)
	queue_box = HBoxContainer.new()
	queue_box.add_theme_constant_override("separation", 4)
	info.add_child(queue_box)
	opening_hint = _label("", 14, Color(1.0, 0.86, 0.55))
	opening_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	opening_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opening_hint.hide()
	info.add_child(opening_hint)
	coastal_status = _label("", 14, Color(0.85, 0.93, 1.0))
	coastal_status.hide()
	info.add_child(coastal_status)
	idle_harvester_button = _button("Leerlauf-Sammler (I)", func(): Game.ctrl.focus_idle_harvester())
	idle_harvester_button.tooltip_text = "Wählt den nächsten untätigen Sammler aus. Rechtsklick auf ein Vorkommen gibt ihm einen Auftrag."
	idle_harvester_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	idle_harvester_button.hide()
	info.add_child(idle_harvester_button)
	var commands := HBoxContainer.new()
	commands.add_theme_constant_override("separation", 10)
	h.add_child(commands)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_END
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	commands.add_child(grid)
	action_grid = GridContainer.new()
	action_grid.columns = 3
	action_grid.size_flags_horizontal = Control.SIZE_SHRINK_END
	action_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	action_grid.add_theme_constant_override("h_separation", 8)
	action_grid.add_theme_constant_override("v_separation", 8)
	commands.add_child(action_grid)

func _build_messages() -> void:
	msg_box = VBoxContainer.new()
	msg_box.position = Vector2(396, 78)   # rechts neben dem Zielfenster der Missionen
	msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_box.add_theme_constant_override("separation", 3)
	root.add_child(msg_box)

func _build_powers() -> void:
	powers_panel = PanelContainer.new()
	powers_panel.position = Vector2(320, 60)
	powers_panel.custom_minimum_size = Vector2(1000, 0)
	powers_panel.visible = false
	root.add_child(powers_panel)
	powers_list = VBoxContainer.new()
	powers_list.add_theme_constant_override("separation", 8)
	powers_panel.add_child(powers_list)

func _build_help() -> void:
	help_panel = PanelContainer.new()
	help_panel.set_anchors_preset(Control.PRESET_CENTER)
	help_panel.visible = false
	root.add_child(help_panel)
	var v = VBoxContainer.new()
	help_panel.add_child(v)
	v.add_child(_label("Steuerung", 22, Color(1, 1, 1)))
	var txt = """Linksklick – auswählen · Ziehen – Rahmenauswahl · Shift – zur Auswahl hinzufügen
Doppelklick / Strg+Klick – alle gleichen Typs auf dem Bildschirm
Rechtsklick – bewegen, angreifen, Nachschub sammeln (auf Depot), bauen/reparieren (Bauarbeiter auf Gebäude)
R oder Rechtsklick – Sammelpunkt setzen · Umschalt+R löscht ihn
A – Angriffsbewegung · S – Stopp · Strg+A – alle Kampfeinheiten
Shift+Rechtsklick – Wegpunkt anhängen · A, dann Shift+Klick – Angriffsmarsch anhängen
V – Wachposten wählen · F – Fahrzeuge zum Mauszeiger drehen · Strg+F – Aufstellung speichern / lösen
Infanterie + Rechtsklick auf ein Haus – besetzen · Strg+Rechtsklick auf ein Haus – beschießen, bis es einstürzt
Infanterie + C oder Strg+Rechtsklick auf ein gegnerisches Gebäude – einnehmen (nach Forschung in der Kaserne)
Infanterie + Rechtsklick auf Transporter – einsteigen · U – hier ausladen · L – Ort zum Absetzen wählen
F2 – zur eigenen Heldenfigur springen · D / R – Heldenbefehl wählen, dann Ziel anklicken
Strg+1…9 – Gruppe speichern · 1…9 – Gruppe wählen (2× = Kamera hin)
Pfeiltasten / Bildschirmrand / mittlere Maustaste – Kamera · Mausrad – Zoom · Q/E – drehen
Leertaste – zur letzten Meldung · H – Hauptquartier · I – Leerlauf-Sammler · G – Generalsfähigkeiten · Esc – abbrechen / Menü

Tipps: Bauarbeiter auswählen und unten ein Gebäude wählen. Ohne Nachschubzentrum kein Einkommen.
Abschüsse befördern dich zum General – jeder Rang bringt einen Punkt für Fähigkeiten."""
	var l = _label(txt, 14)
	v.add_child(l)
	v.add_child(_button("Schließen", toggle_help))
	help_panel.offset_left = -440
	help_panel.offset_right = 440
	help_panel.offset_top = -190
	help_panel.offset_bottom = 190

func _build_pause() -> void:
	pause_panel = _dim_layer()
	pause_panel.visible = false
	var p = _center_panel(pause_panel, 360)
	pause_panel.set_meta("panel", p)
	var v: VBoxContainer = p.get_child(0)
	var pause_title := _label("Pause", 26, Color(1, 1, 1))
	pause_panel.set_meta("title", pause_title)
	v.add_child(pause_title)
	_style_menu(cur_faction)
	v.add_child(_button("Weiterspielen", toggle_pause, Vector2(0, 40)))
	save_button = _button("Spielstand speichern", _save_game, Vector2(0, 40))
	v.add_child(save_button)
	load_button = _button("Spielstand laden …", func(): SaveGames.open_menu(self), Vector2(0, 40))
	v.add_child(load_button)
	v.add_child(_button("Steuerung anzeigen", _help_from_pause, Vector2(0, 40)))
	v.add_child(_button("Optionen …", func(): load("res://scripts/options_menu.gd").open(self), Vector2(0, 40)))
	var sur = _button("Aufgeben", Callable(), Vector2(0, 40))
	sur.pressed.connect(func():
		if _surrender_armed:
			_surrender_armed = false
			toggle_pause()
			Game.issue(["surrender"])
		else:
			_surrender_armed = true
			sur.text = "Wirklich aufgeben? Nochmal klicken"
	)
	pause_panel.set_meta("sur", sur)
	v.add_child(sur)
	v.add_child(_button("Neues Gefecht", _new_game, Vector2(0, 40)))
	v.add_child(_button("Spiel beenden", _quit, Vector2(0, 40)))

func _dim_layer() -> Control:
	var c = ColorRect.new()
	c.color = Color(0, 0, 0, 0.55)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(c)
	return c

func _center_panel(parent: Control, w: float) -> PanelContainer:
	var cc = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(cc)
	var p = PanelContainer.new()
	p.custom_minimum_size = Vector2(w, 0)
	cc.add_child(p)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return p

func set_game_ui(on: bool) -> void:
	top.visible = on
	if tasks_panel != null:
		tasks_panel.visible = on and Game.mission == null and not Game.spectator
	btn_menu.get_parent().visible = on
	bottom.visible = on
	msg_box.visible = on

func mouse_over_ui(at := Vector2(-1.0, -1.0)) -> bool:
	var mp: Vector2 = at if at.x >= 0.0 else root.get_viewport().get_mouse_position()
	for c in [top, tasks_panel, btn_menu.get_parent() if btn_menu != null else null, bottom, powers_panel, help_panel, pause_panel, menu_layer, end_layer, match_chat]:
		if c != null and c.visible and c.get_global_rect().has_point(mp):
			return true
	return false

# ---------------------------------------------------------------- Startmenü

const MENU_TINT := {"west": Color(0.01, 0.04, 0.09, 0.66), "red": Color(0.09, 0.03, 0.02, 0.66), "shadow": Color(0.05, 0.06, 0.03, 0.68)}
const UI_PREFS := "user://oberflaeche.cfg"

## Startmenü im Stil der gewählten Fraktion: getönte Abdunkelung und derselbe Glanz wie im Gefecht.
func _style_menu(fid: String) -> void:
	if menu_layer != null and is_instance_valid(menu_layer) and menu_layer is ColorRect:
		(menu_layer as ColorRect).color = MENU_TINT.get(fid, MENU_TINT["west"])
	if _menu_panel != null and is_instance_valid(_menu_panel):
		_menu_panel.material = _sheen
	# Pausenmenü: Tönung und Überschrift der Fraktion
	if pause_panel != null and pause_panel is ColorRect:
		var tint: Color = MENU_TINT.get(fid, MENU_TINT["west"])
		(pause_panel as ColorRect).color = Color(tint.r, tint.g, tint.b, 0.72)
		var titles := {"west": "Gefechtspause", "red": "Feuerpause", "shadow": "Funkstille"}
		(pause_panel.get_meta("title") as Label).text = titles.get(fid, "Pause")
		(pause_panel.get_meta("panel") as Control).material = _sheen

func _last_faction() -> String:
	var cf := ConfigFile.new()
	if cf.load(UI_PREFS) == OK:
		var f := String(cf.get_value("menu", "faction", "west"))
		if Defs.factions.has(f):
			return f
	return "west"

func _remember_faction(fid: String) -> void:
	var cf := ConfigFile.new()
	cf.load(UI_PREFS)
	cf.set_value("menu", "faction", fid)
	cf.save(UI_PREFS)

func show_menu() -> void:
	menu_layer = _dim_layer()
	menu_layer.color = Color(0.016, 0.03, 0.055, 0.62)   # Abdunkelung: das Menü hebt sich klar von der Karte ab
	var p = _center_panel(menu_layer, 760)
	_menu_panel = p
	var fit_menu := func():
		p.custom_minimum_size.x = clampf(menu_layer.size.x * 0.78, 740, 1210)
	menu_layer.resized.connect(fit_menu)
	fit_menu.call_deferred()
	var home: VBoxContainer = p.get_child(0)
	var title = _label("STAHLFRONT", 44, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 3)
	home.add_child(title)
	var modes := VBoxContainer.new()
	modes.add_theme_constant_override("separation", 12)
	home.add_child(modes)
	modes.add_child(_label("Kampagne", 31, Color.WHITE))
	var campaigns := HBoxContainer.new()
	campaigns.add_theme_constant_override("separation", 10)
	modes.add_child(campaigns)
	for faction in ["west", "red", "shadow"]:
		campaigns.add_child(CampaignMenu.cover(self, faction, CampaignMenu.open.bind(self, faction)))
	var v := VBoxContainer.new()
	v.visible = false
	v.add_theme_constant_override("separation", 8)
	home.add_child(v)
	var other_modes := HBoxContainer.new()
	other_modes.add_theme_constant_override("separation", 8)
	modes.add_child(other_modes)
	other_modes.add_child(_button("Freies Gefecht", func():
		modes.hide()
		v.show(), Vector2(190, 44)))
	other_modes.add_child(_button("Mehrspieler", func(): load("res://scripts/lobby.gd").open(self), Vector2(165, 44)))
	other_modes.add_child(_button("Tutorial", func(): CampaignMenu.open(self, "tutorial"), Vector2(130, 44)))
	for mode in other_modes.get_children():
		mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_label("Freies Gefecht", 25, Color.WHITE))
	v.add_child(_label("Deine Fraktion", 16, Color(0.8, 0.88, 1.0)))
	var fh = HBoxContainer.new()
	fh.add_theme_constant_override("separation", 8)
	v.add_child(fh)
	var fdesc = _label("", 14, Color(0.8, 0.85, 0.9))
	fdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fdesc.custom_minimum_size = Vector2(600, 104)
	var fbtns = {}
	fh.alignment = BoxContainer.ALIGNMENT_CENTER
	fh.add_theme_constant_override("separation", 14)
	for fid in ["west", "red", "shadow"]:
		var f: Dictionary = Defs.factions[fid]
		var b = Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(200, 112)
		b.focus_mode = Control.FOCUS_NONE
		var cv = VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var em = EmblemScript.new()
		em.custom_minimum_size = Vector2(52, 52)
		em.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(em)
		em.set_faction(fid, f["color"])
		var nl = _label(String(f["name"]).to_upper(), 15, f["color"].lightened(0.45))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nl)
		fh.add_child(b)
		fbtns[fid] = b
	var pick_faction = func(fid: String):
		_cfg["faction"] = fid
		apply_faction(fid)
		_remember_faction(fid)
		for k in fbtns:
			fbtns[k].button_pressed = k == fid
		var ft: String = Defs.factions[fid]["desc"]
		for pk in Defs.factions[fid].get("perks", []):
			ft += "\n•  " + String(pk)
		fdesc.text = ft
	for fid in fbtns:
		fbtns[fid].pressed.connect(pick_faction.bind(fid))
	pick_faction.call(_last_faction())
	v.add_child(fdesc)
	var grid2 = GridContainer.new()
	grid2.columns = 2
	grid2.add_theme_constant_override("h_separation", 16)
	grid2.add_theme_constant_override("v_separation", 8)
	grid2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(grid2)
	grid2.add_child(_label("Gegner", 15))
	var ob = OptionButton.new()
	for i in range(1, 8):
		ob.add_item("%d KI-Gegner (jeder gegen jeden)%s" % [i, ", große Karte" if i > 3 else ""] if i > 1 else "1 KI-Gegner")
	ob.focus_mode = Control.FOCUS_NONE
	ob.custom_minimum_size = Vector2(340, 36)
	ob.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid2.add_child(ob)
	grid2.add_child(_label("Gegnerische Fraktion", 15))
	var opponent := OptionButton.new()
	var opponent_factions := ["", "west", "red", "shadow"]
	opponent.add_item("Automatisch")
	for id in opponent_factions.slice(1):
		opponent.add_item(Defs.factions[id]["name"])
	opponent.focus_mode = Control.FOCUS_NONE
	opponent.custom_minimum_size = Vector2(340, 36)
	opponent.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid2.add_child(opponent)
	var coastal := CheckButton.new()
	coastal.text = "Küstenkontrolle"
	coastal.tooltip_text = "Ein Punkt pro Sekunde, wenn dieselbe Seite beide Zonen eines Küstenpostens hält. 90 Punkte zum Sieg. Benötigt verbundene Gewässer."
	coastal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sync_opponent := func():
		opponent.disabled = int(_cfg["enemies"]) != 1
		coastal.disabled = opponent.disabled
		if coastal.disabled:
			coastal.button_pressed = false
		if not opponent.disabled and opponent.selected > 0:
			_cfg["enemy_factions"] = [opponent_factions[opponent.selected]]
		else:
			_cfg.erase("enemy_factions")
	ob.item_selected.connect(func(i):
		_cfg["enemies"] = i + 1
		sync_opponent.call())
	opponent.item_selected.connect(func(_i): sync_opponent.call())
	grid2.add_child(_label("Schwierigkeit", 15))
	var od = OptionButton.new()
	for t in ["Leicht – KI baut langsamer", "Mittel – fairer Gegner", "Schwer – KI mit Wirtschaftsbonus"]:
		od.add_item(t)
	od.select(1)
	od.focus_mode = Control.FOCUS_NONE
	od.custom_minimum_size = Vector2(340, 36)
	od.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	od.item_selected.connect(func(i): _cfg["difficulty"] = i)
	grid2.add_child(od)
	grid2.add_child(_label("Einheitenlimit", 15))
	var oc = OptionButton.new()
	var caps := [100, 150, 200, 300, 0]
	for c in caps:
		oc.add_item("%d je Partei" % c if c > 0 else "Ohne Grenze (große Heere laufen langsamer)")
	oc.select(caps.find(int(_cfg.get("unit_cap", Game.UNIT_CAP_DEFAULT))))
	oc.tooltip_text = "Höchstens so viele Einheiten je Partei, Aufträge in Ausbildung mitgezählt. Bei vielen Parteien hält ein Limit das Spiel flüssig."
	oc.focus_mode = Control.FOCUS_NONE
	oc.custom_minimum_size = Vector2(340, 36)
	oc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	oc.item_selected.connect(func(i): _cfg["unit_cap"] = caps[i])
	grid2.add_child(oc)
	_cfg["map"] = Game.map_spec.duplicate()
	grid2.add_child(_label("Karte", 15))
	var mrow = HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 10)
	mrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var msum = _label(_map_summary(), 14, Color(0.8, 0.88, 1.0))
	msum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msum.clip_text = true
	mrow.add_child(msum)
	mrow.add_child(_button("Karte und Tageszeit …", func(): _open_map_dialog(msum), Vector2(210, 34)))
	grid2.add_child(mrow)
	grid2.add_child(_label("Siegmodus", 15))
	grid2.add_child(coastal)
	coastal.toggled.connect(func(on): _cfg["coastal_control"] = on)
	v.add_child(HSeparator.new())
	var bh = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	v.add_child(bh)
	var start = _button("GEFECHT STARTEN", func(): _start(false), Vector2(300, 56))
	start.theme_type_variation = "PrimaryButton"
	bh.add_child(start)
	bh.add_child(_button("KI gegen KI zuschauen", func(): _start(true), Vector2(190, 48)))
	bh.add_child(_button("Mehrspieler …", func(): load("res://scripts/lobby.gd").open(self), Vector2(150, 48)))
	bh.add_child(_button("Zurück", func():
		v.hide()
		modes.show(), Vector2(100, 48)))
	var foot = HBoxContainer.new()
	modes.add_child(foot)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(_button("Rückmeldung …", func(): Playtest.open(self), Vector2(140, 34)))
	foot.add_child(_button("Spielstand laden …", func(): SaveGames.open_menu(self), Vector2(150, 34)))
	foot.add_child(_button("Wiederholungen …", func(): load("res://scripts/replay_menu.gd").open(self), Vector2(160, 34)))
	foot.add_child(_button("Optionen …", func(): load("res://scripts/options_menu.gd").open(self), Vector2(130, 34)))
	foot.add_child(_button("Beenden", _quit, Vector2(100, 34)))

func _open_campaign_menu(section := "") -> void:
	CampaignMenu.open(self, section)

## Startet eine Mission aus der Kampagne bzw. dem Tutorial.
func start_mission(id: String) -> void:
	var m: Dictionary = MissionData.by_id(id)
	if m.is_empty():
		return
	_cfg["faction"] = Game.mission_faction if m["faction"] == "player" else String(m["faction"])
	_cfg["enemies"] = 1
	_cfg["difficulty"] = int(m.get("difficulty", 1))
	_cfg["map"] = Maps.clean(m["map"])
	_cfg["map"]["keep_free"] = Maps.mission_spots(m)
	_cfg["hour"] = float(m.get("hour", 9.0))
	_cfg["rain"] = float(m.get("rain", 0.0))
	_cfg["daycycle"] = 0.0
	_cfg["mission"] = id
	if m.has("enemy_faction"):
		_cfg["enemy_factions"] = [m["enemy_faction"]]
	else:
		_cfg.erase("enemy_factions")
	_start(false)

func _start(spectate: bool) -> void:
	_cfg["spectate"] = spectate
	var changed: bool = Maps.clean(_cfg["map"]) != Game.map_spec
	var cover: CanvasLayer = null
	if changed:
		# Hinweis zeigen, bevor die neue Karte erzeugt wird (das dauert einige Sekunden)
		cover = await show_loading(String(_cfg.get("faction", cur_faction)))
	if menu_layer != null:
		menu_layer.queue_free()
		menu_layer = null
	var cfg: Dictionary = _cfg.duplicate()
	cfg["record_solo"] = not cfg.has("mission") and not spectate
	start_requested.emit(cfg)
	if cover != null:
		cover.queue_free()   # Karte steht, Besprechung oder Gefecht übernimmt

const LOADING_TEXT := {
	"west": ["Gelände wird vermessen …", "Satellitenbild wird ausgewertet. Bitte Ruhe bewahren."],
	"red": ["Aufmarsch wird vorbereitet …", "Die Kolonnen formieren sich. Kein Schritt zurück!"],
	"shadow": ["Pfade werden ausgekundschaftet …", "Wer gesehen wird, hat schon verloren."]}

## Deckt alles ab und zeigt die Ladetafel, bis sie gezeichnet ist (vor Kartenbau oder Szenenwechsel)
func show_loading(fid: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var dim := ColorRect.new()
	var tint: Color = MENU_TINT.get(fid, MENU_TINT["west"])
	tint.a = 0.97
	dim.color = tint
	dim.theme = thm
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	dim.add_child(_loading_panel(fid))
	await get_tree().process_frame
	await get_tree().process_frame
	return layer

## Fraktionstafel, solange die neue Karte erzeugt wird
func _loading_panel(fid: String) -> Control:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.material = _sheen
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var text: Array = LOADING_TEXT.get(fid, LOADING_TEXT["west"])
	var accent: Color = Defs.factions[fid].color.lightened(0.48) if Defs.factions.has(fid) else Color.WHITE
	box.add_child(_label(text[0], 28, Color.WHITE))
	box.add_child(_label(text[1], 16, accent))
	return center

func _map_summary(sp = null) -> String:
	var s: Dictionary = Maps.clean(sp if sp != null else _cfg["map"])
	return "%s · %s" % [s.name, s.get("kind", Maps.LAYOUT_NAMES[s.layout])]

func _map_slider_text(key: String, value: float) -> String:
	if key == "size":
		if value <= 320:
			return "Kompakt"
		if value <= 416:
			return "Mittel"
		return "Groß" if value <= 528 else "Weitläufig"
	return "%d %%" % roundi(value)

## Dialog: Vorlage wählen oder mit Reglern eine eigene Karte bauen, Vorschau, Tageszeit.
func _open_map_dialog(summary: Label) -> void:
	var layer = _dim_layer()
	layer.color = Color(0, 0, 0, 0.6)
	_map_layer = layer
	var p = _center_panel(layer, 940)
	var v: VBoxContainer = p.get_child(0)
	v.add_child(_label("Karte und Tageszeit", 26, Color(1, 1, 1)))
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(_label("Vorlage", 15))
	var pre = OptionButton.new()
	pre.focus_mode = Control.FOCUS_NONE
	pre.add_item("Eigene Karte (Regler)")
	var all = Maps.presets()
	var hand_count: int = load("res://scripts/handmaps.gd").maps().size()
	for i in all.size():
		var a: Dictionary = all[i]
		pre.add_item("%s  ·  %s" % [a.name, a.get("kind", Maps.LAYOUT_NAMES[a.layout])])
		if a.name == _cfg.map.name:
			pre.select(i + 1)
	pre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(pre)
	var explore := _button("Neue Karten  ›", func():
		var first := all.size() - hand_count - Maps.REGIONS.size() + 1
		var next: int = pre.selected + 1 if pre.selected >= first and pre.selected < all.size() - hand_count else first
		pre.select(next)
		pre.item_selected.emit(next), Vector2(160, 40))
	explore.tooltip_text = "Durch die zwölf neuen Karten blättern"
	top.add_child(explore)
	var hand_first := all.size() - hand_count + 1
	var by_hand := _button("Handkarten  ›", func():
		var next: int = pre.selected + 1 if pre.selected >= hand_first and pre.selected < all.size() else hand_first
		pre.select(next)
		pre.item_selected.emit(next), Vector2(160, 40))
	by_hand.tooltip_text = "Von Hand entworfene Karten: feste Basen, Pässe und Furten"
	top.add_child(by_hand)
	var body = HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	v.add_child(body)
	var prev = TextureRect.new()
	prev.custom_minimum_size = Vector2(330, 330)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var preview_column := VBoxContainer.new()
	body.add_child(preview_column)
	preview_column.add_child(prev)
	var route = _label("", 14, Color(0.79,0.87,0.94))
	route.custom_minimum_size.x = 330
	route.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_column.add_child(route)
	var right = VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var guard = [false]
	var sliders = {}
	var timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.25
	layer.add_child(timer)
	var terr = load("res://scripts/terrain.gd").new()
	var refresh = func():
		route.text = String(_cfg.map["info"]) if _cfg.map.has("hand") else Maps.ROUTES[_cfg.map.layout]
		var img: Image = terr.preview_image(Maps.clean(_cfg["map"]), 150)
		prev.texture = ImageTexture.create_from_image(img)
	timer.timeout.connect(refresh)
	var touch = func():
		if guard[0]:
			return
		_cfg["map"]["name"] = "Eigene Karte"
		_cfg["map"].erase("shore_duel")
		_cfg["map"].erase("hand")   # Regler ändern: aus der Handkarte wird eine Zufallskarte
		pre.select(0)
		timer.start()
	var add_slider = func(key: String, text: String, lo: float, hi: float, step: float):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lab = _label(text, 14)
		lab.custom_minimum_size = Vector2(110, 0)
		row.add_child(lab)
		var sl = HSlider.new()
		sl.min_value = lo
		sl.max_value = hi
		sl.step = step
		sl.value = float(_cfg["map"][key]) * (100.0 if hi <= 1.0 else 1.0)
		if hi <= 1.0:
			sl.min_value = lo * 100.0
			sl.max_value = hi * 100.0
			sl.step = step * 100.0
			sl.value = float(_cfg["map"][key]) * 100.0
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size = Vector2(220, 22)
		sl.focus_mode = Control.FOCUS_NONE
		row.add_child(sl)
		var vl = _label(_map_slider_text(key, sl.value), 14, Color(0.8, 0.88, 1.0))
		vl.custom_minimum_size = Vector2(70, 0)
		row.add_child(vl)
		right.add_child(row)
		sl.value_changed.connect(func(val):
			vl.text = _map_slider_text(key, val)
			if guard[0]:
				return
			_cfg["map"][key] = (val / 100.0) if hi <= 1.0 else val
			touch.call())
		sliders[key] = [sl, vl, hi <= 1.0]
	add_slider.call("size", "Größe", Maps.SIZE_MIN, Maps.SIZE_MAX, 16.0)
	add_slider.call("water", "Wasseranteil", 0.0, 1.0, 0.05)
	add_slider.call("islands", "Inseln", 0.0, 1.0, 0.05)
	add_slider.call("resources", "Rohstoffe", 0.0, 1.0, 0.05)
	add_slider.call("hills", "Hügel", 0.0, 1.0, 0.05)
	add_slider.call("forest", "Wald", 0.0, 1.0, 0.05)
	var lrow = HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 10)
	var llab = _label("Kartentyp", 14)
	llab.custom_minimum_size = Vector2(110, 0)
	lrow.add_child(llab)
	var lob = OptionButton.new()
	lob.focus_mode = Control.FOCUS_NONE
	for nme in Maps.LAYOUT_NAMES:
		lob.add_item(nme)
	lob.select(int(_cfg["map"]["layout"]))
	lob.item_selected.connect(func(i):
		if guard[0]:
			return
		_cfg["map"]["layout"] = i
		touch.call())
	lrow.add_child(lob)
	var sd = SpinBox.new()
	sd.min_value = 0
	sd.max_value = 99999
	sd.value = int(_cfg["map"]["seed"])
	sd.prefix = "Nr. "
	sd.custom_minimum_size = Vector2(130, 0)
	sd.value_changed.connect(func(val):
		if guard[0]:
			return
		_cfg["map"]["seed"] = int(val)
		touch.call())
	lrow.add_child(sd)
	lrow.add_child(_button("Würfeln", func():
		sd.value = randi() % 100000, Vector2(90, 0)))
	right.add_child(lrow)
	right.add_child(HSeparator.new())
	# Tageszeit
	var trow = HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	var tlab = _label("Startzeit", 14)
	tlab.custom_minimum_size = Vector2(110, 0)
	trow.add_child(tlab)
	var ts = HSlider.new()
	ts.min_value = 0.0
	ts.max_value = 23.5
	ts.step = 0.5
	ts.value = float(_cfg["hour"])
	ts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ts.focus_mode = Control.FOCUS_NONE
	trow.add_child(ts)
	var tl = _label("", 14, Color(1.0, 0.9, 0.6))
	tl.custom_minimum_size = Vector2(110, 0)
	trow.add_child(tl)
	var tfmt = func(h: float): return "%02d:%02d Uhr" % [int(h), int((h - int(h)) * 60.0)]
	tl.text = tfmt.call(ts.value)
	ts.value_changed.connect(func(val):
		_cfg["hour"] = val
		tl.text = tfmt.call(val))
	right.add_child(trow)
	var drow = HBoxContainer.new()
	drow.add_theme_constant_override("separation", 10)
	var dlab = _label("Tagesdauer", 14)
	dlab.custom_minimum_size = Vector2(110, 0)
	drow.add_child(dlab)
	var dob = OptionButton.new()
	dob.focus_mode = Control.FOCUS_NONE
	var durs = [0.0, 6.0, 14.0, 30.0]
	for t in ["Feste Tageszeit", "Kurz – 6 Minuten pro Tag", "Normal – 14 Minuten pro Tag", "Lang – 30 Minuten pro Tag"]:
		dob.add_item(t)
	dob.select(durs.find(float(_cfg["daycycle"])) if durs.has(float(_cfg["daycycle"])) else 2)
	dob.item_selected.connect(func(i): _cfg["daycycle"] = durs[i])
	drow.add_child(dob)
	right.add_child(drow)
	right.add_child(_label("Nachts sehen Einheiten und Gebäude weniger weit.", 13, Color(0.6, 0.68, 0.78)))
	var show_spec := func():
		guard[0] = true
		for key in sliders:
			var e: Array = sliders[key]
			var val: float = float(_cfg["map"][key]) * (100.0 if e[2] else 1.0)
			e[0].value = val
			e[1].text = _map_slider_text(key, val)
		lob.select(int(_cfg["map"]["layout"]))
		sd.value = int(_cfg["map"]["seed"])
		guard[0] = false
		refresh.call()
	pre.item_selected.connect(func(i):
		if i > 0:
			_cfg["map"] = Maps.preset(i)
			show_spec.call())
	var bh = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	v.add_child(bh)
	bh.add_child(_button("Zufällige Karte", func():
		var rs = {"name": "Zufallskarte", "size": [192, 240, 288][randi() % 3], "water": randf(), "islands": randf(), "resources": randf_range(0.2, 0.9),
			"hills": randf(), "forest": randf(), "layout": randi() % Maps.LAYOUT_NAMES.size(), "seed": randi() % 100000}
		_cfg["map"] = Maps.clean(rs)
		pre.select(0)
		show_spec.call(), Vector2(180, 44)))
	var ok = _button("Fertig", func():
		summary.text = _map_summary()
		terr.free()
		layer.queue_free()
		_map_layer = null, Vector2(180, 44))
	ok.add_theme_font_size_override("font_size", 18)
	bh.add_child(ok)
	refresh.call()

func on_match_started() -> void:
	set_game_ui(true)
	if Game.lockstep.online:
		match_chat = preload("res://scripts/match_chat.gd").new()
		root.add_child(match_chat)
		root.move_child(match_chat, root.get_children().find(powers_panel))
	_opening_complete = false
	harvest_plan_button.visible = not Game.spectator
	coastal_status.visible = Game.coastal_control != null
	_opening_supply_site = null
	if not Game.spectator and Game.mission == null:
		var depot = Game.nearest_supply_depot(Game.players[Game.human]["start"])
		if depot != null:
			var id: String = Game.players[Game.human]["faction"] + "_supply"
			_opening_supply_site = Game.suggest_supply_site(id, Game.human, depot)
	opening_hint.hide()
	_build_tasks()
	var p: Dictionary = Game.players[Game.human]
	accent = p["color"]
	apply_faction(p["faction"] if not Game.spectator else "west")
	lbl_faction.text = p["name"].to_upper() if not Game.spectator else "ZUSCHAUER"
	lbl_faction.add_theme_color_override("font_color", accent.lightened(0.3))
	minimap.set_terrain(Game.terrain.minimap_image(212))
	Game.ctrl.selection_changed.connect(func(): _sig = "")

# ---------------------------------------------------------------- Meldungen

func add_message(text: String, col: Color) -> void:
	var l = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.09, 0.8)
	sb.border_color = col
	sb.border_width_left = 3
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("panel", sb)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl = _label(text, 15, col)
	tl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	tl.add_theme_constant_override("shadow_offset_x", 1)
	tl.add_theme_constant_override("shadow_offset_y", 1)
	l.add_child(tl)
	msg_box.add_child(l)
	while msg_box.get_child_count() > 7:
		msg_box.get_child(0).free()
	var tw = l.create_tween()
	tw.tween_interval(7.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)

# ---------------------------------------------------------------- Umschalter

func toggle_pause() -> void:
	if end_layer != null or menu_layer != null:
		return
	var saves = root.get_node_or_null("Spielstaende")
	if saves != null:
		saves.queue_free()
		return
	pause_panel.visible = not pause_panel.visible
	save_button.visible = SaveGames.available()
	load_button.visible = not Game.lockstep.online and not Game.lockstep.replaying
	save_button.text = "Spielstand speichern"
	get_tree().paused = pause_panel.visible and not Game.lockstep.online   # im Mehrspieler läuft die Partie weiter
	_surrender_armed = false
	var sur: Button = pause_panel.get_meta("sur")
	sur.text = "Aufgeben"

func _save_game() -> void:
	var path := SaveGames.save(get_tree().current_scene)
	save_button.text = "Gespeichert" if not path.is_empty() else "Speichern fehlgeschlagen – erneut versuchen"

func toggle_help() -> void:
	help_panel.visible = not help_panel.visible

func toggle_powers() -> void:
	if Game.spectator:
		return
	powers_panel.visible = not powers_panel.visible
	_refresh_powers()

# ---------------------------------------------------------------- Laufende Anzeige

func _process(delta: float) -> void:
	overlay.queue_redraw()
	if not Game.running or Game.players.is_empty():
		return
	var p: Dictionary = Game.players[Game.human]
	lbl_credits.text = "%s %s" % [ui["credits"], _fmt(int(p["credits"]))]
	for k in Defs.RES_KINDS:
		res_lbls[k].text = "%s %d" % [Defs.RES_NAMES[k], int(p["res"][k])]
	var uses_power: bool = Defs.factions[p["faction"]]["uses_power"]
	lbl_power.visible = uses_power
	power_bar.visible = uses_power
	if uses_power:
		lbl_power.text = "%s %d / %d" % [ui["power"], p["power_prod"], p["power_use"]]
		# Westbund: Stromanzeige pulsiert leicht
		var ms := Time.get_ticks_msec()
		lbl_power.modulate.a = 1.0
		lbl_power.pivot_offset = lbl_power.size * 0.5
		lbl_power.rotation = 0.0
		match cur_faction:
			"west":   # pulsiert leicht
				lbl_power.modulate.a = 0.82 + 0.18 * cos(ms / 320.0)
			"red":    # zittert bei Strommangel
				if p["power_prod"] < p["power_use"]:
					lbl_power.rotation = deg_to_rad(2.0 * sin(ms / 30.0))
			"shadow": # flackert wie eine Glühbirne am Generator
				if (ms / 90) % 23 == 0 or (ms / 90) % 37 == 0:
					lbl_power.modulate.a = 0.4
		var ok = Game.has_power(Game.human)
		_tint(lbl_power, Color(0.6, 1.0, 0.7) if ok else Color(1.0, 0.4, 0.35))
		power_bar.max_value = max(1, p["power_prod"])
		power_bar.value = min(p["power_use"], p["power_prod"])
	btn_rank.text = (ui["rank"] % p["rank"]) + " · %d %s" % [p["points"], ui["point"][0 if p["points"] == 1 else 1]]
	var st = ""
	for b in Game.buildings:
		if b.owner_id == Game.human and b.complete and b.def["role"] == "super":
			st = "%s: %s" % [b.def["name"], "BEREIT" if b.super_ready else _clock(b.super_t)]
			break
	lbl_super.text = st
	lbl_time.text = _clock(Game.time)
	if Game.coastal_control != null:
		var control = Game.coastal_control
		coastal_status.text = "Küstenkontrolle · P1 %d : %d P2 · %d Punkte zum Sieg" % [
			control.scores[0], control.scores[1], control.GOAL]
	if Game.daynight != null:
		lbl_daytime.text = Game.daynight.clock_text(Game.hour)
		var nightly = Game.daynight.night_amount(Game.hour)
		RenderingServer.global_shader_parameter_set("night", float(nightly))
		_tint(lbl_daytime, Color(1.0, 0.9, 0.6).lerp(Color(0.6, 0.75, 1.0), nightly))
	_refresh_t -= delta
	var sig = _selection_sig()
	if sig != _sig:
		_sig = sig
		_rebuild_grid()
		_refresh_t = 0.0
	if _refresh_t <= 0.0:
		_refresh_t = 0.2
		_refresh_grid()
		_update_queue()
		if not Game.spectator:
			_refresh_logistics()
			var character = Game.ctrl.next_character()
			character_button.visible = character != null
			if character != null:
				character_button.icon = _icon(character.character_id)
				character_button.tooltip_text = "%s auswählen und anzeigen (F2)" % Defs.units[character.character_id].name
		_refresh_tasks()
		if not Game.spectator and not _opening_complete:
			opening_hint.text = _opening_hint(p["faction"])
			opening_hint.visible = not opening_hint.text.is_empty()
		if powers_panel.visible:
			_refresh_powers()
	_update_info()
	_sell_armed = max(0.0, _sell_armed - delta)

## Nur bei einer Änderung, denn jeder Aufruf setzt und zeichnet den Text neu.
func _tint(label: Label, color: Color) -> void:
	if label.get_theme_color(&"font_color") != color:
		label.add_theme_color_override(&"font_color", color)

func _fmt(n: int) -> String:
	var s = str(abs(n))
	var out = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _clock(t: float) -> String:
	var s = int(max(t, 0.0))
	return "%02d:%02d" % [s / 60, s % 60]

func _selection_sig() -> String:
	var sel: Array = Game.ctrl.selection
	var s = ""
	for o in sel:
		if is_instance_valid(o):
			s += str(o.get_instance_id()) + (("c" if o.complete else "u") if o.is_building else "") + ","
	return s

# ---------------------------------------------------------------- Info

func _update_info() -> void:
	var sel: Array = Game.ctrl.selection
	if sel.is_empty() or not is_instance_valid(sel[0]):
		info_title.text = "Nichts ausgewählt"
		info_sub.text = "Linksklick wählt aus, Ziehen zieht einen Rahmen. F1 zeigt alle Tasten."
		info_hp.visible = false
		info_hp_lbl.text = ""
		info_status.text = _idle_hint()
		prod_bar.visible = false
		return
	var o = sel[0]
	info_hp.visible = not o.is_depot
	if o.is_depot:
		info_title.text = Defs.RES_NAMES[o.kind] + ("depot" if o.kind == "supply" else "vorkommen")
		info_sub.text = "Neutral"
		info_hp_lbl.text = ""
		info_status.text = "Noch %s %s. Sammler mit Rechtsklick hierher schicken." % [_fmt(int(o.supply)), "Credits" if o.kind == "supply" else Defs.RES_NAMES[o.kind]]
		prod_bar.visible = false
		return
	var owner_txt: String = "Eigene Einheit" if o.owner_id == Game.human else "Spieler %d · %s" % [o.owner_id + 1, Game.players[o.owner_id]["name"]]
	if Game.players[o.owner_id].team > 0:
		if o.owner_id != Game.human and Game.allied(Game.human, o.owner_id):
			owner_txt = "Verbündet · %s" % Game.players[o.owner_id].name
		owner_txt += " · Team %d" % Game.players[o.owner_id].team
	if sel.size() > 1:
		var counts = {}
		var hp = 0.0
		var mhp = 0.0
		for u in sel:
			if not is_instance_valid(u):
				continue
			var title: String = Defs.units[u.character_id].name if u.is_unit and not u.character_id.is_empty() else u.def.name
			counts[title] = counts.get(title, 0) + 1
			hp += u.hp
			mhp += u.max_hp
		info_title.text = "%d Einheiten" % sel.size()
		var parts: Array = []
		for k in counts:
			parts.append("%d× %s" % [counts[k], k])
		info_sub.text = owner_txt
		info_status.text = ", ".join(parts)
		_set_hp(hp, mhp)
		prod_bar.visible = false
		return
	info_title.text = Defs.units[o.character_id].name if o.is_unit and not o.character_id.is_empty() else o.def.name
	_set_hp(o.hp, o.max_hp)
	prod_bar.visible = false
	if o.is_unit:
		var rk: String = Defs.RANK_NAMES[o.rank]
		info_sub.text = "%s · %s" % [owner_txt, rk]
		var st: String = o.status_text()
		var tactics: String = o.tactics_status()
		if not tactics.is_empty():
			st += "\n" + tactics
		var tt: String = o.trait_text()
		if tt != "":
			st += "\n" + tt
		var w = o.def["weapon"]
		if w != null:
			st += "\nWaffe: %s · Reichweite %d · %s" % [_wname(w["type"]), int(w["range"]), _good_vs(w)]
		if o.owner_id == Game.human:
			st += "\n" + String(o.def["desc"])
		info_status.text = st
	else:
		info_sub.text = owner_txt
		var st = ""
		if not o.complete:
			st = "Im Bau: %d %%. Bauarbeiter mit Rechtsklick auf die Baustelle schicken." % int(o.progress * 100)
			prod_bar.visible = true
			prod_bar.value = o.progress * 100.0
		else:
			st = String(o.def["desc"])
			if o.owner_id == Game.human:
				if Game.time < o.stun_until:
					st += "\nLahmgelegt: Produktion, Forschung und Abwehr stehen noch %d s still." % ceili(o.stun_until - Game.time)
				if not Game.has_power(Game.human) and o.def["power"] < 0:
					st += "\nStrommangel: Produktion halbiert, Abwehr und Superwaffe außer Betrieb. Kraftwerk bauen!"
				if o.def["role"] == "super":
					st += "\n" + ("Feuerbereit – unten auf Abfeuern klicken." if o.super_ready else "Lädt: noch %s" % _clock(o.super_t))
				if not o.def["produces"].is_empty() and o.def.role != "supply":
					st += "\nSammelpunkt aktiv · Umschalt+R löscht ihn." if o.has_rally else "\nR oder Rechtsklick setzt den Sammelpunkt."
					if not o.queue.is_empty():
						prod_bar.visible = true
						prod_bar.value = o.prod_progress() * 100.0
		info_status.text = st

func _idle_hint() -> String:
	if Game.spectator:
		return "Zuschauermodus: Die KI spielt gegen sich selbst. Leertaste springt zum Geschehen."
	return "Tipp: H springt zum Hauptquartier, G öffnet die Generalsfähigkeiten."

## Auftragsliste im freien Gefecht: Grundbauten der Reihe nach, dann die übrigen Gegner.
const TASK_TITLE := {"west": "EINSATZZIELE", "red": "BEFEHLE DES ZENTRALKOMITEES", "shadow": "AUFTRÄGE DER ZELLE"}

func _build_tasks() -> void:
	if tasks_panel == null:
		tasks_panel = PanelContainer.new()
		tasks_panel.position = Vector2(12, 74)
		tasks_panel.custom_minimum_size = Vector2(300, 0)
		root.add_child(tasks_panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		tasks_panel.add_child(v)
		_tasks_fold = Button.new()
		_tasks_fold.flat = true
		_tasks_fold.focus_mode = Control.FOCUS_NONE
		_tasks_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tasks_fold.tooltip_text = "Aufträge ein- oder ausklappen"
		_tasks_fold.add_theme_font_size_override("font_size", 13)
		_tasks_fold.pressed.connect(func():
			_tasks_body.visible = not _tasks_body.visible
			_refresh_tasks())
		v.add_child(_tasks_fold)
		_tasks_body = VBoxContainer.new()
		_tasks_body.add_theme_constant_override("separation", 3)
		v.add_child(_tasks_body)
	tasks_panel.visible = Game.mission == null and not Game.spectator
	_refresh_tasks()

func _task_list() -> Array:
	var p: Dictionary = Game.players[Game.human]
	var fid: String = p["faction"]
	var roles := Game.roles(Game.human)
	var out := []
	var want := ["supply", "power", "barracks", "factory"]
	if not Defs.factions[fid]["uses_power"]:
		want.erase("power")
	for role in want:
		var id: String = fid + "_" + role
		if Defs.buildings.has(id):
			out.append(["%s bauen" % Defs.buildings[id]["name"], roles.has(role)])
	var foes := Game.players.filter(func(o): return o["id"] != Game.human and not o.get("neutral", false) and Game.enemies(Game.human, o["id"]))
	var left := foes.filter(func(o): return o["alive"]).size()
	out.append(["Alle Gegner besiegen (%d von %d übrig)" % [left, foes.size()], left == 0 and not foes.is_empty()])
	return out

func _refresh_tasks() -> void:
	if tasks_panel == null or not tasks_panel.visible or Game.players.is_empty():
		return
	var list := _task_list()
	var open_n := list.filter(func(t): return not t[1]).size()
	_tasks_fold.text = "%s  %s  (%d)" % ["▾" if _tasks_body.visible else "▸", TASK_TITLE.get(cur_faction, "AUFTRÄGE"), open_n]
	if not _tasks_body.visible:
		return
	while _tasks_body.get_child_count() < list.size():
		var l := _label("", 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tasks_body.add_child(l)
	for i in _tasks_body.get_child_count():
		var l: Label = _tasks_body.get_child(i)
		l.visible = i < list.size()
		if l.visible:
			l.text = ("✓  " if list[i][1] else "☐  ") + list[i][0]
			l.modulate.a = 0.5 if list[i][1] else 1.0

func _opening_hint(faction: String) -> String:
	var roles := Game.roles(Game.human)
	var role := "factory"
	if Game.faction_openings and faction == "red" and not roles.has("barracks"):
		role = "barracks"
	elif not roles.has("supply"):
		role = "supply"
	elif Defs.factions[faction]["uses_power"] and not roles.has("power") and not roles.has("barracks"):
		role = "power"
	elif not roles.has("barracks") and not Game.faction_openings:
		role = "barracks"
	if Game.faction_openings and faction == "red" and roles.has("barracks") and roles.has("supply"):
		var line := Game.units.filter(func(u): return u.owner_id == Game.human and u.alive and u.def.get("horde", false)).size()
		if line < 6:
			return "Drei Trupps ausbilden und eng zusammenhalten. Für den Hordenbonus braucht jede Einheit vier Kameraden in der Nähe."
	if roles.has("factory") and role == "factory":
		if Game.faction_openings and faction != "red":
			var first_unit := "west_dunebuggy" if faction == "west" else "shadow_bike"
			if not Game.units.any(func(u): return u.owner_id == Game.human and u.alive and u.def["id"] == first_unit):
				if faction == "west":
					return "In der Waffenfabrik eine Sandviper bauen. Zusammen mit der Spähdrohne kannst du das nächste Depot sichern."
				return "In der Schrottwerkstatt zwei Kradräuber bauen. Das Ausbildungslager schaltet die übrigen Fahrzeuge frei."
		_opening_complete = true
		return ""
	var id := faction + "_" + role
	var name_of_building: String = Defs.buildings[id]["name"]
	if Game.ctrl.mode == "place" and Game.ctrl.place_id == id:
		if role == "supply":
			return "Am markierten Bauplatz oder an einem anderen grünen Platz nahe dem Depot bauen."
		return "Linksklick platziert das Gebäude, wenn das Bauphantom grün ist. Esc bricht ab."
	if role == "factory":
		var stock: Dictionary = Game.players[Game.human]["res"]
		var steel: int = int(Defs.buildings[id]["res"].get("steel", 0))
		if stock["steel"] < steel:
			var advice := "Im Nachschubzentrum entsteht Stahl aus Eisen und Öl."
			if stock["iron"] < 2.0:
				advice = "Schicke einen Sammler per Rechtsklick zum Erzfelsen."
			elif stock["oil"] < 1.0:
				advice = "Schicke einen Sammler per Rechtsklick zur Ölquelle."
			return "Für %s fehlen %d Stahl. %s" % [name_of_building, ceili(steel - stock["steel"]), advice]
	var builder_name: String = Defs.units[Defs.dozer_of(faction)]["name"]
	var site = null
	for b in Game.buildings:
		if b.owner_id == Game.human and b.alive and b.def["id"] == id:
			site = b
			break
	var has_builder := false
	for u in Game.units:
		if u.owner_id != Game.human or not u.alive or u.def["role"] != "dozer":
			continue
		has_builder = true
		if site != null and u.build_target == site:
			return "%s im Bau (%d %%)" % [name_of_building, int(site.progress * 100)]
	if not has_builder:
		if roles.has("hq"):
			return "Mit H zum Hauptquartier springen, es auswählen und dort %s ausbilden." % builder_name
		return ""
	if site != null:
		return "%s auswählen und mit Rechtsklick auf die Baustelle den Bau fortsetzen." % builder_name
	if Game.ctrl.selected_dozer() != null:
		return "Unten „%s“ wählen%s." % [name_of_building, " und nahe einem Nachschubdepot bauen" if role == "supply" else ""]
	return "%s auswählen und unten „%s“ wählen%s." % [builder_name, name_of_building, " (Bauplatz am blau markierten Nachschubdepot)" if role == "supply" else ""]

var _hp_tier := -1

func _set_hp(hp: float, mhp: float) -> void:
	var f: float = clamp(hp / max(mhp, 1.0), 0.0, 1.0)
	info_hp.value = f * 100.0
	# Zellenbalken mit Verlauf; die Farbstufe wechselt nur, wenn sich die Stufe ändert
	var tier := 0 if f > 0.6 else (1 if f > 0.3 else 2)
	if tier != _hp_tier:
		_hp_tier = tier
		var g: Array = [[Color("4ade80"), Color("22c55e"), Color("15803d")], [Color("fde047"), Color("eab308"), Color("a16207")], [Color("f87171"), Color("dc2626"), Color("7f1d1d")]][tier]
		info_hp.add_theme_stylebox_override("fill", UITheme.bar_fill(g[0], g[1], g[2]))
	info_hp_lbl.text = "%d / %d" % [int(max(hp, 0)), int(mhp)]

func _hp_col(f: float) -> Color:
	if f > 0.6:
		return Color(0.3, 0.85, 0.4)
	if f > 0.3:
		return Color(0.95, 0.8, 0.2)
	return Color(0.95, 0.3, 0.2)

func _wname(t: String) -> String:
	return {"bullet": "MG", "flak": "Flak", "gatling": "Gatling", "shell": "Kanone", "rocket": "Raketen", "flame": "Flammenwerfer",
		"toxin": "Gift", "laser": "Laser", "artillery": "Artillerie", "bomb": "Bomben", "demolition": "Sprengladung", "torpedo": "Torpedos"}.get(t, t)

func _good_vs(w: Dictionary) -> String:
	var m: Dictionary = Defs.DMG_MOD[w["type"]]
	var names = {"inf": "Infanterie", "light": "leichte Fahrzeuge", "heavy": "Panzer", "air": "Luft", "bldg": "Gebäude"}
	var best: Array = []
	for k in m:
		if m[k] >= 1.0 and (k != "air" or w["air"]):
			best.append(names[k])
	if best.is_empty():
		return "Allrounder"
	return "stark gegen " + ", ".join(best)

# ---------------------------------------------------------------- Befehlsraster

## Bau- und Produktionsplätze behalten die gerenderten Einheiten- und Gebäudebilder.
const SLOT := 76.0
var _icon_cache := {}

func _icon(id: String, building := false) -> Texture2D:
	# gleiche Kennung bei Einheit und Gebäude (shadow_tech): das Gebäudebild heißt <id>_bldg.png
	if building and Defs.units.has(id):
		id += "_bldg"
	if _icon_cache.has(id):
		return _icon_cache[id]
	var path := "res://models/icons/%s.png" % id
	if id.ends_with("_medic"):
		var base: Image = _icon(id.trim_suffix("_medic")+"_inf").get_image()
		if base.is_compressed():
			base.decompress()
		base.convert(Image.FORMAT_RGBA8)
		base.resize(128,128)
		base.fill_rect(Rect2i(79,5,45,45),Color("#142d2a"))
		base.fill_rect(Rect2i(82,8,39,39),Color("#13765b"))
		base.fill_rect(Rect2i(88,23,27,9),Color.WHITE)
		base.fill_rect(Rect2i(97,14,9,27),Color.WHITE)
		_icon_cache[id] = ImageTexture.create_from_image(base)
		return _icon_cache[id]
	if Heroes.PORTRAITS.has(id):
		path = "res://models/story/%s.jpg" % Heroes.PORTRAITS[id]
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		var fallback := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		fallback.fill_rect(Rect2i(27, 27, 42, 42), Color(0.76, 0.85, 0.92))
		tex = ImageTexture.create_from_image(fallback)
	_icon_cache[id] = tex
	return tex

func _add_cmd(text: String, kind: String, id: String) -> Button:
	var b := Button.new()
	var model_slot := kind in ["build", "train"]
	var faction: String = Game.players[Game.human]["faction"]
	b.custom_minimum_size = Vector2(SLOT, SLOT) if model_slot else Vector2(124, 78)
	CommandTile.apply_frames(b, faction, accent)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = text.replace("\n", " ")
	b.pressed.connect(_on_cmd.bind(kind, id))
	b.gui_input.connect(_on_cmd_input.bind(kind, id))
	var ic: TextureRect
	var action: Control
	if model_slot:
		ic = TextureRect.new()
		ic.texture = _icon(id, kind == "build")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 5
		ic.offset_top = 4
		ic.offset_right = -5
		ic.offset_bottom = -6
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	else:
		action = _style_action(b, text, kind, id, faction)
	# Kostenstreifen
	var cost := Label.new()
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cost.add_theme_font_size_override("font_size", 12)
	cost.add_theme_color_override("font_color", Color("ffd166"))
	cost.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	cost.add_theme_constant_override("outline_size", 4)
	b.add_child(cost)
	if model_slot:
		cost.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		cost.offset_top = -22
		cost.offset_bottom = -6
		cost.offset_right = -8
		cost.offset_left = 4
	else:
		cost.set_anchors_preset(Control.PRESET_TOP_LEFT)
		cost.offset_top = 10
		cost.offset_left = 10
	# Zähler oben rechts (Aufträge in der Warteschlange, Rückfrage beim Verkaufen)
	var badge := Label.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", Color(1, 1, 1))
	badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	badge.add_theme_constant_override("outline_size", 4)
	badge.set_anchors_preset(Control.PRESET_TOP_WIDE)
	badge.offset_top = 8
	badge.offset_right = -9
	b.add_child(badge)
	var target := grid if model_slot else action_grid
	target.add_child(b)
	target.show()
	_btns.append({"btn": b, "kind": kind, "id": id, "cost": cost, "badge": badge, "icon": ic, "action": action})
	return b

func _style_action(button: Button, text: String, kind: String, id: String, faction: String) -> Control:
	button.text = text
	button.clip_text = true
	for property in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		button.add_theme_color_override(property, Color.TRANSPARENT)
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := CommandTile.new()
	art.command = kind
	art.resource_kind = id
	art.faction = faction
	art.signal_color = Defs.RES_COLORS[id] if kind == "harvest" else accent
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(art)
	art.set_anchors_preset(Control.PRESET_CENTER_TOP)
	art.offset_left = -27
	art.offset_right = 27
	art.offset_top = 10
	art.offset_bottom = 53
	var caption := _label(Defs.RES_NAMES[id] if kind == "harvest" else text, 14, CommandTile.MATERIALS[faction][4])
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(caption)
	caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 7
	caption.offset_right = -7
	caption.offset_top = -27
	caption.offset_bottom = -5
	var key: String = {"stop": "S", "attackmove": "A", "guard": "V", "face": "F", "ability": "D", "unload": "U", "unload_at": "L", "capture": "C"}.get(kind, "")
	if kind == "ability" and not id.is_empty():
		key = Heroes.ABILITY[id].key
	if not key.is_empty():
		var cap := _label(key, 12, Color("#ede3ce"))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_theme_stylebox_override("normal", _sb(Color("#1b242a"), Color("#74664f"), 3, 1, 0))
		content.add_child(cap)
		cap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		cap.offset_left = -31.0
		cap.offset_right = -11.0
		cap.offset_top = 12.0
		cap.offset_bottom = 30.0
	return content

func _rebuild_grid() -> void:
	for target in [grid, action_grid]:
		for child in target.get_children():
			target.remove_child(child)
			child.queue_free()
		target.hide()
	_btns.clear()
	grid.columns = 5
	action_grid.columns = 3
	if Game.spectator:
		return
	var c = Game.ctrl
	var fac: String = Game.players[Game.human]["faction"]
	var dz = c.selected_dozer()
	var b = c.single_building()
	if dz != null:
		grid.columns = 6
		for id in Defs.build_list(fac):
			var d: Dictionary = Defs.buildings[id]
			if d.has("support_radius") and not Game.faction_openings:
				continue
			_add_cmd(d["name"], "build", id)
		_add_cmd("Stopp", "stop", "")
	elif b != null:
		if not b.complete:
			_add_cmd("Bau abbrechen", "cancel_build", "")
		else:
			for uid in Game.production_options(b.def):
				var ud: Dictionary = Defs.units[uid]
				_add_cmd(ud["name"], "train", uid)
			for up_id in Upgrades.options(b.def):
				_add_cmd(Upgrades.LIST[up_id]["name"], "upgrade", up_id)
			if b.def["role"] == "super":
				_add_cmd("Superwaffe", "fire_super", "")
			if not b.def.produces.is_empty() and b.def.role != "supply":
				_add_cmd("Sammelpunkt", "rally", "").tooltip_text = "R und Ziel auf Karte oder Minikarte wählen. Rechtsklick auf die Fahne oder Umschalt+R löscht das Ziel."
			_add_cmd("Verkaufen", "sell", "")
	elif not c.selected_units().is_empty():
		_add_cmd("Stopp", "stop", "")
		var troops: Array = c.selected_units()
		var assault := "A und Ziel wählen. Unterwegs Gegner angreifen."
		if not Game.Tactics.off:
			if troops.any(func(u): return u._precision_unit()):
				assault += "\nPräzisionsangriff · Westbund-Trupps übernehmen erreichbare Angriffsziele naher Kameraden. Ein direkter Angriff gibt das Ziel vor."
			if troops.any(func(u): return u._breakthrough_unit()):
				assault += "\nDurchbruchswelle · Mit vier Grenadieren oder Panzerfaust-Trupps in 7 m Nähe beim Nachladen weiter vorrücken."
			if troops.any(func(u): return u._raiding_unit()):
				assault += "\nMobiler Hinterhalt · Kräder und Technicals feuern auf der Fahrt bevorzugt auf Sammler. Mit Umschalt eine Rückfahrt anhängen."
		_add_cmd("Angriffsmarsch", "attackmove", "").tooltip_text = assault
		_add_cmd("Gleicher Typ", "same", "").tooltip_text = "Alle sichtbaren eigenen Einheiten dieses Typs auswählen."
		if troops.any(func(u): return u.weapon != null):
			var tip := "V und Ziel wählen. Wachen reagieren bei Beschuss sofort und kehren zum Posten zurück."
			if not Game.Tactics.off:
				if troops.any(func(u): return u.weapon != null and u._post_shield()):
					tip += "\nSchildwache · Im Stand am Posten lädt der Schild 1 s früher."
				if troops.any(func(u): return u.weapon != null and u.def.pair):
					tip += "\nFrontwache · Im Stand am Posten lässt Niederhaltung 40 % schneller nach."
				if troops.any(func(u): return u.weapon != null and u._post_ambush()):
					tip += "\nHinterhalt · Am Posten genügt 1 s Stillstand für Tarnung. Nach Schüssen gilt zusätzlich die übliche Wartezeit."
			_add_cmd("Bewachen", "guard", "").tooltip_text = tip
		if Game.mission == null and not c.selected_troopers().is_empty():
			_add_cmd("Einnehmen", "capture", "")
		if troops.any(func(u): return u.can_face()):
			_add_cmd("Ausrichten", "face", "").tooltip_text = "Richtung im Gelände anklicken. F dreht direkt zum Mauszeiger."
		if troops.any(func(u): return int(u.def["transport"]) > 0):
			action_grid.columns = 4
			_add_cmd("Ausladen", "unload", "")
			_add_cmd("Absetzen bei", "unload_at", "")
		if troops.size() > 1:
			var label := "Formation lösen" if c.formation_locked(troops) else "Formation halten"
			_add_cmd(label, "formation", "").tooltip_text = "Strg+F speichert die Aufstellung der Auswahl für weitere Marschbefehle oder löst sie."
		var hero = c.selected_hero()
		if hero != null:
			_add_cmd(String(Heroes.ability_of(hero)["name"]), "ability", "")
			var secondary: String = Heroes.SECONDARY[hero.def.ability]
			_add_cmd(Heroes.ABILITY[secondary].name, "ability", secondary)
		var has_h = false
		for u in c.selected_units():
			if u.def["role"] == "harvester":
				has_h = true
		if has_h:
			action_grid.columns = 5
			for k in ["supply", "wood", "iron", "oil", "gold"]:
				_add_cmd("%s sammeln" % Defs.RES_NAMES[k], "harvest", k)
	_refresh_grid()

func _on_resource_input(event: InputEvent, kind: String) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
		return
	if not Game.running or Game.game_over or Game.spectator:
		return
	get_viewport().set_input_as_handled()
	var collectors: Array = Game.ctrl.selected_units().filter(func(u): return u.def["role"] == "harvester")
	if collectors.is_empty():
		var idle: Array = Game.ctrl.idle_harvesters()
		if idle.is_empty():
			Game.notify("Wähle einen Sammler aus, um seinen Auftrag zu ändern.", Color(0.75, 0.88, 1.0))
			return
		collectors = [idle[0]]
	Game.issue(["harvest", Game.nids(collectors), 0, kind])

func _refresh_logistics() -> void:
	var assigned := {}
	var idle_count := 0
	for u in Game.units:
		if not u.alive or u.owner_id != Game.human or u.def["role"] != "harvester":
			continue
		if u.order == "idle":
			idle_count += 1
		elif u.order == "harvest":
			assigned[u.h_kind] = assigned.get(u.h_kind, 0) + 1
	idle_harvester_button.visible = idle_count > 0
	idle_harvester_button.text = "Leerlauf-Sammler (I) · %d" % idle_count
	var tip := "\nSammler mit diesem Auftrag: %d · Rechtsklick weist einen Sammler zu."
	lbl_credits.tooltip_text = _res_tip("supply") + (tip % assigned.get("supply", 0))
	for kind in ["wood", "iron", "oil", "gold"]:
		res_lbls[kind].tooltip_text = _res_tip(kind) + (tip % assigned.get(kind, 0))

func _res_tip(k: String) -> String:
	match k:
		"supply": return "Nachschub: Sammler bringen die Ladung vom Depot ins Nachschubzentrum. Das bringt Credits."
		"wood": return "Holz: wird für fast alle Gebäude gebraucht. Sammler fahren zu Wäldchen (Rechtsklick)."
		"iron": return "Eisen: wird im Nachschubgebäude zu Stahl geschmolzen (2 Eisen + 1 Öl = 1 Stahl)."
		"oil": return "Öl: Brennstoff für Stahlwerk und alle Flugzeuge. Ölquellen liegen am Rand jeder Basis."
		"gold": return "Gold: für Forschung, Superwaffen und die teuersten Einheiten. Adern liegen in der Kartenmitte."
	return "Stahl: für Fabriken, Abwehr und schwere Fahrzeuge. Entsteht automatisch in Nachschubgebäuden."

func _refresh_grid() -> void:
	if Game.spectator or Game.players.is_empty():
		return
	var p: Dictionary = Game.players[Game.human]
	var b = Game.ctrl.single_building()
	for e in _btns:
		var btn: Button = e["btn"]
		if not is_instance_valid(btn):
			continue
		match e["kind"]:
			"build":
				var d: Dictionary = Defs.buildings[e["id"]]
				var why = Game.missing_prereq(d, Game.human)
				if why == "":
					why = Game.afford_why(Game.human, d)
				btn.disabled = why != ""
				(e["cost"] as Label).text = _fmt(d["cost"])
				var pw = ""
				if d["power"] != 0 and Defs.factions[d["faction"]]["uses_power"]:
					pw = "\nStrom: %+d" % d["power"]
				btn.tooltip_text = "%s – %s Credits%s, %d s\n%s%s%s" % [d["name"], _fmt(d["cost"]), ("  +  " + Defs.res_text(d["res"])) if not d["res"].is_empty() else "", int(d["time"]), d["desc"], pw, ("\n\n" + why) if why != "" else ""]
			"train":
				if b == null:
					continue
				var ud: Dictionary = Defs.units[e["id"]]
				var why2: String = b.can_queue(e["id"])
				var n = b.queue.count(e["id"])
				(e["cost"] as Label).text = _fmt(ud["cost"])
				(e["badge"] as Label).text = ("%d" % n) if n > 0 else ""
				btn.disabled = why2 != "" and why2 != "Warteschlange ist voll"
				var w = ud["weapon"]
				var wtxt = ""
				if w != null:
					wtxt = "\nWaffe: %s, Reichweite %d – %s" % [_wname(w["type"]), int(w["range"]), _good_vs(w)]
				btn.tooltip_text = "%s – %s Credits%s, %d s\n%s\nLeben %d · Tempo %.1f%s\n\nLinksklick: in Auftrag geben · Rechtsklick: einen stornieren (volle Erstattung)%s" % [
					ud["name"], _fmt(ud["cost"]), ("  +  " + Defs.res_text(ud["res"])) if not ud["res"].is_empty() else "", int(ud["time"]), ud["desc"], ud["hp"], ud["speed"], wtxt, ("\n\n" + why2) if why2 != "" else ""]
			"upgrade":
				if b == null:
					continue
				var up: Dictionary = Upgrades.LIST[e["id"]]
				var has_up: bool = Upgrades.owned(Game.human, e["id"])
				var running: bool = b.research == e["id"]
				var uwhy: String = b.can_research(e["id"])
				btn.disabled = uwhy != "" and not running
				(e["cost"] as Label).text = "" if has_up or running else _fmt(up["cost"])
				(e["badge"] as Label).text = "✓" if has_up else (("%d %%" % int(b.research_progress() * 100.0)) if running else "")
				var tail := "Rechtsklick bricht ab (volle Erstattung)." if running else uwhy
				btn.tooltip_text = "Upgrade: %s – %s Credits, %d s\n%s%s" % [up["name"], _fmt(up["cost"]), int(up["time"]), up["desc"], ("\n\n" + tail) if tail != "" else ""]
			"fire_super":
				btn.disabled = b == null or not b.super_ready or not Game.has_power(Game.human)
				btn.tooltip_text = "Superwaffe abfeuern, danach Ziel anklicken." if not btn.disabled else "Superwaffe lädt noch oder es fehlt Strom."
			"sell":
				(e["badge"] as Label).text = "OK?" if _sell_armed > 0.0 else ""
				(e["cost"] as Label).text = "+50 %"
				btn.tooltip_text = "Gebäude abreißen und die Hälfte der Kosten zurückerhalten. Zweimal klicken zum Bestätigen."
			"unload", "unload_at":
				var seats := 0
				var men := 0
				for t in Game.ctrl.selected_carriers():
					seats += int(t.def["transport"])
					men += t.passengers.size()
				btn.disabled = men == 0
				(e["cost"] as Label).text = "%d/%d" % [men, seats] if e["kind"] == "unload" else ""
				btn.tooltip_text = "Niemand an Bord. Infanterie auswählen und den Transporter mit Rechtsklick anklicken." if men == 0 else (
					"Alle hier aussteigen lassen (U)." if e["kind"] == "unload" else "Ort anklicken: Der Transporter fährt hin und setzt alle ab (L).")
			"capture":
				var up_id: String = Game.ctrl.Capture.upgrade_of(Game.players[Game.human]["faction"])
				btn.disabled = not Game.ctrl.Capture.knows(Game.human)
				btn.tooltip_text = "Erst in der Kaserne erforschen: %s." % Upgrades.LIST[up_id]["name"] if btn.disabled else (
					"Gegnerisches Gebäude anklicken (C). Ein Mann braucht 20 s, drei brauchen 10 s. Es baut danach für dich.")
			"cancel_build":
				btn.tooltip_text = "Baustelle aufgeben. Du bekommst die vollen Kosten zurück."
			"ability":
				var h = Game.ctrl.selected_hero()
				if h == null:
					continue
				var ab: Dictionary = Heroes.ability_of(h, e.id)
				var left: float = Heroes.cooldown_left(h)
				btn.disabled = left > 0.0
				(e["badge"] as Label).text = ("%d" % int(ceil(left))) if left > 0.0 else ""
				(e["cost"] as Label).text = "bereit" if left <= 0.0 else ""
				btn.tooltip_text = "%s (%s) · %s\nDanach sind beide Heldenbefehle %d s lang gesperrt." % [ab.name, ab.key, ab.desc, int(ab.cooldown)]
		# nicht verfügbar: Symbol abgedunkelt und entsättigt, Kosten rot
		var dis: bool = btn.disabled
		if e["icon"] != null:
			(e["icon"] as TextureRect).modulate = Color(0.42, 0.42, 0.46, 0.8) if dis else Color(1, 1, 1)
		if e["action"] != null:
			(e["action"] as Control).modulate = Color(0.55, 0.55, 0.57) if dis else Color.WHITE
		(e["cost"] as Label).add_theme_color_override("font_color", Color("f87171") if dis else Color("ffd166"))

func _on_cmd(kind: String, id: String) -> void:
	var c = Game.ctrl
	match kind:
		"rally":
			c.begin_rally()
		"build":
			c.begin_place(id)
		"train":
			var b = c.single_building()
			if b != null:
				var why: String = b.can_queue(id)
				if why != "":
					Game.notify(why, Color(1, 0.6, 0.4))
				else:
					Game.issue(["train", Game.nid(b), id])
		"upgrade":
			var rb = c.single_building()
			if rb != null and rb.research != id:
				var rwhy: String = rb.can_research(id)
				if rwhy != "":
					Game.notify(rwhy, Color(1, 0.6, 0.4))
				else:
					Game.issue(["research", Game.nid(rb), id])
		"stop":
			if not c.selected_units().is_empty():
				Game.issue(["stop", Game.nids(c.selected_units())])
		"attackmove":
			c.begin_attackmove()
		"guard":
			c.begin_guard()
		"capture":
			c.begin_capture()
		"unload":
			c.unload_here()
		"unload_at":
			c.begin_unload()
		"face":
			c.begin_face()
		"formation":
			c.toggle_formation()
		"ability":
			c.begin_ability(id)
		"same":
			var us: Array = c.selected_units()
			if not us.is_empty():
				c.select_same_type_on_screen(us[0].def["id"])
		"harvest":
			if not c.selected_units().is_empty():
				Game.issue(["harvest", Game.nids(c.selected_units()), 0, id])
		"fire_super":
			var b2 = c.single_building()
			if b2 != null:
				c.begin_super(b2)
		"sell":
			if _sell_armed > 0.0:
				var b3 = c.single_building()
				if b3 != null:
					Game.issue(["sell", Game.nid(b3)])
				_sell_armed = 0.0
			else:
				_sell_armed = 3.0
			_refresh_grid()
		"cancel_build":
			var b4 = c.single_building()
			if b4 != null:
				Game.issue(["sell", Game.nid(b4)])

func _on_cmd_input(ev: InputEvent, kind: String, id: String) -> void:
	if kind == "rally" and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		Game.ctrl.begin_rally(true)
		return
	if kind == "upgrade" and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		var rb = Game.ctrl.single_building()
		if rb != null and rb.research == id:
			Game.issue(["cancel_research", Game.nid(rb)])
		return
	if kind != "train":
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		var b = Game.ctrl.single_building()
		if b != null:
			var i: int = b.queue.rfind(id)
			if i >= 0:
				Game.issue(["cancel", Game.nid(b), i])

var _qsig = ""

func _update_queue() -> void:
	var b = Game.ctrl.single_building()
	var qs = ""
	if b != null and b.complete:
		qs = str(b.get_instance_id()) + ":" + ",".join(b.queue)
	if qs == _qsig:
		return
	_qsig = qs
	for c in queue_box.get_children():
		c.queue_free()
	if b == null or not b.complete or b.queue.is_empty():
		return
	for i in b.queue.size():
		var ud: Dictionary = Defs.units[b.queue[i]]
		var nm: String = ud["name"]
		var qb = Button.new()
		qb.text = nm.substr(0, 9)
		qb.tooltip_text = "%s – Klick storniert (volle Erstattung)" % nm
		qb.custom_minimum_size = Vector2(70, 26)
		qb.add_theme_font_size_override("font_size", 11)
		qb.focus_mode = Control.FOCUS_NONE
		qb.pressed.connect(func(): Game.issue(["cancel", Game.nid(b), i]))
		queue_box.add_child(qb)

# ---------------------------------------------------------------- Generalsfähigkeiten

const POWER_CARD_W := 300.0
var _power_cards: Array = []   # [Fähigkeit, Knopf, Text]
var _powers_sig := ""
var _powers_xp: Label

## Karten nur neu bauen, wenn sich Rang, Punkte oder Freischaltungen ändern. Zwischendurch laufen nur Texte und
## Sperren mit, sonst ginge ein Klick verloren, der gerade auf einem ersetzten Knopf liegt.
func _refresh_powers() -> void:
	if Game.players.is_empty():
		return
	var p: Dictionary = Game.players[Game.human]
	var sig := "%s %d %d %s" % [p["faction"], p["rank"], p["points"], p["unlocked"].keys()]
	if sig != _powers_sig or _power_cards.is_empty():
		_powers_sig = sig
		_build_power_cards(p)
	var nxt := "Höchster Rang erreicht."
	if p["rank"] < Game.RANK_XP.size():
		nxt = "Nächster Rang bei %s Erfahrung (aktuell %s)." % [_fmt(int(Game.RANK_XP[p["rank"]])), _fmt(int(p["xp"]))]
	_powers_xp.text = nxt + " Je Rang ein Punkt: Für alles reicht es nie, also wähle deinen Stil."
	for card in _power_cards:
		_update_power_card(p, card)

func _build_power_cards(p: Dictionary) -> void:
	for c in powers_list.get_children():
		powers_list.remove_child(c)
		c.queue_free()
	_power_cards.clear()
	var f: Dictionary = Defs.factions[p["faction"]]
	powers_list.add_child(_label("%s · Rang %d · %s frei: %d" % [ui["powers"], p["rank"], ui["point"][1], p["points"]], 19, Color(1, 0.9, 0.5)))
	_powers_xp = _label("", 13, Color(0.7, 0.78, 0.85))
	powers_list.add_child(_powers_xp)
	var tiers := {}
	for pw in f["powers"]:
		var r := int(pw.get("rank", 1))
		if not tiers.has(r):
			tiers[r] = []
		tiers[r].append(pw)
	for r in tiers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		powers_list.add_child(row)
		var head := _label("Rang\n%d" % r, 14, Color(1, 0.9, 0.5) if p["rank"] >= r else Color(0.5, 0.56, 0.62))
		head.custom_minimum_size = Vector2(44, 0)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(head)
		for pw in tiers[r]:
			row.add_child(_power_card(pw))
	powers_list.add_child(_label("Superwaffe: %s – erfordert Forschung und Bau des Superwaffen-Gebäudes." % f["super"]["name"], 13, Color(0.6, 0.75, 0.9)))
	powers_list.add_child(_button("Schließen (G)", toggle_powers))
	powers_panel.reset_size()
	# rechts neben den Einsatzzielen, auf schmalen Bildschirmen so weit links wie nötig
	powers_panel.position.x = clampf(root.get_viewport_rect().size.x - 1020.0, 10.0, 320.0)

func _power_card(pw: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(POWER_CARD_W, 0)
	v.add_theme_constant_override("separation", 3)
	var b := Button.new()
	b.custom_minimum_size = Vector2(POWER_CARD_W, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_on_power_card.bind(pw))
	v.add_child(b)
	var l := _label("", 12, Color(0.82, 0.88, 0.95))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(POWER_CARD_W, 0)
	v.add_child(l)
	_power_cards.append([pw, b, l])
	return v

func _update_power_card(p: Dictionary, card: Array) -> void:
	var pw: Dictionary = card[0]
	var b: Button = card[1]
	var l: Label = card[2]
	var state: String
	if p["unlocked"].has(pw["id"]):
		var why: String = Game.powers.why_not(Game.human, pw)
		b.text = ("✓ " if pw.get("passive", false) else "Einsetzen: ") + String(pw["name"])
		b.disabled = why != ""
		state = why if why != "" else "Bereit."
		l.modulate = Color.WHITE
	else:
		var lock: String = Game.powers.lock_reason(Game.human, pw)
		b.text = "Freischalten: " + String(pw["name"])
		b.disabled = lock != ""
		state = lock if lock != "" else "Kostet 1 Punkt."
		l.modulate = Color(1, 1, 1, 0.6 if lock != "" else 1.0)
	var text := "%s\n%s" % [pw["desc"], state]
	if l.text != text:
		l.text = text

func _on_power_card(pw: Dictionary) -> void:
	if Game.players[Game.human]["unlocked"].has(pw["id"]):
		_use_power(pw)
	else:
		Game.issue(["unlock", String(pw["id"])])
		_refresh_powers()

## Wirkungskreis am Boden, solange das Ziel einer Fähigkeit oder Superwaffe gesucht wird.
func _draw_power_area(cam: Camera3D, center: Vector3, r: float) -> void:
	var line := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		var w := center + Vector3(cos(a) * r, 0, sin(a) * r)
		w.y = Game.terrain.ground_y(w.x, w.z) + 0.3
		if cam.is_position_behind(w):
			return
		line.append(cam.unproject_position(w))
	overlay.draw_polyline(line, Color(0, 0, 0, 0.5), 4.0, true)
	overlay.draw_polyline(line, Color(1, 0.85, 0.3, 0.95), 2.0, true)

func _use_power(pw: Dictionary) -> void:
	if Game.powers.why_not(Game.human, pw) != "":
		return
	if Game.powers.needs_target(pw):
		powers_panel.visible = false
		Game.ctrl.begin_power(pw)
	else:
		Game.issue(["power", String(pw["id"]), Vector3.ZERO])
		_refresh_powers()

# ---------------------------------------------------------------- Overlay

func _draw_overlay() -> void:
	if not Game.running or Game.cam == null:
		return
	var cam: Camera3D = Game.cam.cam
	var c = Game.ctrl
	if c.dragging and c.box_active:
		var r: Rect2 = c.box_rect()
		overlay.draw_rect(r, Color(0.4, 1.0, 0.5, 0.1))
		overlay.draw_rect(r, Color(0.4, 1.0, 0.5, 0.8), false, 1.5)
	if c.hover_ground != null and c.mode == "power" and c.power_data != null and c.power_data.has("radius"):
		_draw_power_area(cam, c.hover_ground, c.power_data["radius"])
	elif c.hover_ground != null and c.mode == "super" and is_instance_valid(c.super_bld):
		_draw_power_area(cam, c.hover_ground, Defs.factions[c.super_bld.def["faction"]]["super"]["radius"])
	var vs = overlay.get_viewport_rect().size
	for o in Game.units + Game.buildings:
		if not o.alive or not o.visible:
			continue
		var marked: bool = o.is_unit and not o.target_marks.is_empty() and o.target_marks.values().any(func(end): return end > Game.time)
		var pinned: bool = o.is_unit and o.pinned and (o.owner_id == Game.human or o.selected or o == c.hover)
		var show: bool = marked or pinned or o.selected or o == c.hover or (o.hp < o.max_hp and o.owner_id == Game.human) or (o.is_building and (not o.complete or o.cap_t > 0.0))
		if not show:
			continue
		var h: float = (o.height + 1.0) if o.is_building else (o.body.position.y + float(o.model["height"]) * float(o.def["scale"]) + 0.6)
		var wp: Vector3 = o.position + Vector3(0, h, 0)
		if cam.is_position_behind(wp):
			continue
		var sp = cam.unproject_position(wp)
		if sp.x < -50 or sp.y < -50 or sp.x > vs.x + 50 or sp.y > vs.y + 50:
			continue
		var w: float = 34.0 if o.is_unit and not o.is_vehicle else (48.0 if o.is_unit else 70.0)
		var f: float = clamp(o.hp / o.max_hp, 0.0, 1.0)
		if marked:
			overlay.draw_arc(sp + Vector2(0, -14), 6, 0, TAU, 18, Heroes.C_MIRA, 2, true)
			overlay.draw_line(sp + Vector2(-9, -14), sp + Vector2(9, -14), Heroes.C_MIRA, 1, true)
		overlay.draw_rect(Rect2(sp.x - w / 2 - 1, sp.y - 1, w + 2, 6), Color(0, 0, 0, 0.75))
		overlay.draw_rect(Rect2(sp.x - w / 2, sp.y, w * f, 4), _hp_col(f))
		if pinned:
			var icon_at: Vector2 = sp + Vector2(0, -25 if marked else -14)
			var chevron := PackedVector2Array([icon_at + Vector2(-5, -2), icon_at + Vector2(0, 3), icon_at + Vector2(5, -2)])
			overlay.draw_polyline(chevron, Color(0.16, 0.09, 0.03), 4.0, true)
			overlay.draw_polyline(chevron, Color(1.0, 0.76, 0.32), 2.0, true)
		if o.is_unit and o.max_shield > 0.0:
			overlay.draw_rect(Rect2(sp.x - w / 2 - 1, sp.y - 5, w + 2, 4), Color(0, 0, 0, 0.75))
			overlay.draw_rect(Rect2(sp.x - w / 2, sp.y - 4, w * o.shield / o.max_shield, 2), Color(0.4, 0.85, 1.0))
		if o.is_building and o.cap_t > 0.0 and o.cap_by >= 0:
			# Einnahme: Balken in der Farbe dessen, der das Gebäude übernimmt
			var done: float = o.cap_t / c.Capture.TIME
			var by: Color = (Game.players[o.cap_by]["color"] as Color).lightened(0.25)
			overlay.draw_rect(Rect2(sp.x - w / 2 - 1, sp.y - 13, w + 2, 8), Color(0, 0, 0, 0.8))
			overlay.draw_rect(Rect2(sp.x - w / 2, sp.y - 12, w * done, 6), by)
			overlay.draw_colored_polygon(PackedVector2Array([sp + Vector2(-5, -30), sp + Vector2(9, -25), sp + Vector2(-5, -20)]), by)
			overlay.draw_line(sp + Vector2(-5, -30), sp + Vector2(-5, -14), Color(0.95, 0.92, 0.85), 2.0)
		if o.is_building and not o.complete:
			overlay.draw_rect(Rect2(sp.x - w / 2, sp.y + 6, w * o.progress, 3), Color(0.4, 0.75, 1.0))
		if o.is_building and o.complete and not o.queue.is_empty() and o.owner_id == Game.human:
			overlay.draw_rect(Rect2(sp.x - w / 2, sp.y + 6, w * o.prod_progress(), 3), Color(0.4, 0.75, 1.0))
		if o.is_unit and int(o.def["transport"]) > 0 and (o.owner_id == Game.human or Game.spectator):
			# Sitzplätze: gefüllt = besetzt
			var seats: int = int(o.def["transport"])
			var sw: float = w / seats
			for i in seats:
				var seat := Rect2(sp.x - w / 2 + i * sw, sp.y + 6, sw - 1.0, 4)
				overlay.draw_rect(seat, Color(0, 0, 0, 0.75))
				if i < o.passengers.size():
					overlay.draw_rect(seat, Color(1.0, 0.85, 0.4))
		if o.is_unit and o.rank > 0:
			for i in o.rank:
				var x: float = sp.x + w / 2 + 4 + i * 6
				overlay.draw_colored_polygon(PackedVector2Array([Vector2(x, sp.y + 5), Vector2(x + 2.5, sp.y - 1), Vector2(x + 5, sp.y + 5)]), Color(1, 0.85, 0.2))
	var producer = c.single_building()
	if producer != null and producer.has_rally and not cam.is_position_behind(producer.rally):
		var rp := cam.unproject_position(producer.rally)
		if not cam.is_position_behind(producer.position):
			overlay.draw_dashed_line(cam.unproject_position(producer.position), rp, accent.lightened(0.3), 2.0, 7.0)
		overlay.draw_circle(rp, 6, Color.BLACK)
		overlay.draw_circle(rp, 4, accent)
		overlay.draw_line(rp, rp+Vector2(0,-32), Color.WHITE, 3.0)
		var pennant := PackedVector2Array([rp+Vector2(1,-32),rp+Vector2(24,-28),rp+Vector2(18,-22),rp+Vector2(24,-16),rp+Vector2(1,-19)])
		overlay.draw_colored_polygon(pennant, accent)
		pennant.append(pennant[0])
		overlay.draw_polyline(pennant, Color.WHITE, 1.3, true)
	# Wegziele ausgewählter Einheiten
	for o in c.selection:
		if is_instance_valid(o) and o.is_building and o.alive and o.complete and o.owner_id == Game.human and o.def.has("support_radius"):
			var online: bool = o.def["power"] >= 0 or Game.has_power(o.owner_id)
			_ground_ring(cam, o.position, o.def["support_radius"], accent.lightened(0.3) if online else Color(0.5, 0.53, 0.59, 0.65), true)
		if Game.faction_openings and is_instance_valid(o) and o.is_unit and o.alive and o.owner_id == Game.human and o.def["id"] == "west_drone":
			_ground_ring(cam, o.position, Game.SHIELD_RELAY_RADIUS, Color(0.36, 0.81, 1.0, 0.72), true)
		if is_instance_valid(o) and o.is_unit and o.alive and o.owner_id == Game.human and not o.path.is_empty():
			if o.order == "harvest":
				_draw_harvest_route(cam, o)
				continue
			var a = cam.unproject_position(o.position)
			var b = cam.unproject_position(o.path[o.path.size() - 1])
			overlay.draw_dashed_line(a, b, Color(0.4, 1.0, 0.5, 0.35) if o.order == "move" else Color(1, 0.45, 0.35, 0.4), 1.2, 5.0)
	_draw_coastal_control(cam)
	_draw_opening_marks(cam)
	if c.mode == "face" and c.hover_ground != null:
		_draw_face_preview(cam, c.hover_ground, c)
	if c.hint != "":
		var mp = c.mouse_pos()
		var font = overlay.get_theme_default_font()
		overlay.draw_string_outline(font, mp + Vector2(18, 30), c.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.9))
		overlay.draw_string(font, mp + Vector2(18, 30), c.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.85, 0.5))

func _draw_face_preview(cam: Camera3D, target: Vector3, controller) -> void:
	var vehicles: Array = controller.selected_units().filter(func(u): return u.can_face())
	var offset: Vector3 = controller.formation_face_offset(target, vehicles)
	for vehicle in vehicles:
		var heading := offset if offset.is_finite() else Vector3(target.x - vehicle.position.x, 0.0, target.z - vehicle.position.z)
		if heading.length_squared() < 0.25:
			continue
		var start: Vector3 = vehicle.position + Vector3.UP * 0.75
		var direction := heading.normalized()
		var tip := start + direction * maxf(6.0, vehicle.radius * 2.8)
		if cam.is_position_behind(start) or cam.is_position_behind(tip):
			continue
		var from := cam.unproject_position(start)
		var to := cam.unproject_position(tip)
		var backward := (from - to).normalized()
		var wing := backward.orthogonal() * 5.0
		var shoulder := to + backward * 10.0
		var head := PackedVector2Array([shoulder - wing, to, shoulder + wing])
		overlay.draw_line(from, to, Color(0.12, 0.08, 0.03), 5.0, true)
		overlay.draw_polyline(head, Color(0.12, 0.08, 0.03), 5.0, true)
		overlay.draw_line(from, to, Color(1.0, 0.78, 0.32), 2.5, true)
		overlay.draw_polyline(head, Color(1.0, 0.78, 0.32), 2.5, true)

func _draw_harvest_route(cam: Camera3D, unit) -> void:
	var color := Color(1.0, 0.76, 0.34, 0.8) if unit.cargo > 0.0 else Color(0.45, 0.85, 1.0, 0.7)
	var previous: Vector3 = unit.position
	for point: Vector3 in unit.path:
		if not cam.is_position_behind(previous) and not cam.is_position_behind(point):
			overlay.draw_dashed_line(cam.unproject_position(previous), cam.unproject_position(point), color, 1.5, 6.0)
		previous = point
	if not cam.is_position_behind(previous):
		overlay.draw_circle(cam.unproject_position(previous), 3.0, color)

func _draw_coastal_control(cam: Camera3D) -> void:
	var control = Game.coastal_control
	if control == null:
		return
	var viewport: Rect2 = overlay.get_viewport_rect()
	var font = overlay.get_theme_default_font()
	for site in control.sites:
		for zone in ["land", "sea"]:
			var center: Vector3 = site[zone]
			if cam.is_position_behind(center):
				continue
			var at := cam.unproject_position(center)
			if not viewport.grow(180.0).has_point(at):
				continue
			var on_sea: bool = zone == "sea"
			var col: Color = control.color_of(site[zone + "_owner"], Color(0.42, 0.86, 1.0) if on_sea else Color(1.0, 0.82, 0.35))
			_ground_ring(cam, center, control.SEA_RADIUS if on_sea else control.LAND_RADIUS, col, on_sea)
			var label := "%s · %s" % [site["name"], "See" if on_sea else "Land"]
			if site[zone + "_owner"] == control.CONTESTED:
				label += " · umkämpft"
			_mark_text(font, at + Vector2(14, 35 if on_sea else -20), label, col)

# ---------------------------------------------------------------- Einstiegsmarkierungen

## Erster Bauschritt: Baudrohne und Nachschubdepot werden über der Szene markiert (auch wenn Drohne und Hauptquartier sich überlagern);
## beim Platzieren zeigen zwei Ringe um das Depot den gesperrten Bereich (rot) und die empfohlene Reichweite (grün).
func _draw_opening_marks(cam: Camera3D) -> void:
	if _opening_complete or Game.spectator or Game.mission != null:
		return
	var fac: String = Game.players[Game.human]["faction"]
	var sid: String = fac + "_supply"
	for b in Game.buildings:
		if b.owner_id == Game.human and b.alive and b.def["id"] == sid:
			return
	var t = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
	var font = overlay.get_theme_default_font()
	var dz = null
	for u in Game.units:
		if u.owner_id == Game.human and u.alive and u.def["role"] == "dozer":
			dz = u
			break
	if dz != null and not cam.is_position_behind(dz.aim_point()):
		var sp = cam.unproject_position(dz.aim_point())
		var picked: bool = Game.ctrl.selected_dozer() != null
		var col = Color(0.5, 1.0, 0.6) if picked else Color(1.0, 0.85, 0.3)
		overlay.draw_arc(sp, 26.0 + pulse * 5.0, 0.0, TAU, 40, col, 2.5)
		var lp = sp + Vector2(80, -56)
		overlay.draw_line(sp + Vector2(18, -15), lp + Vector2(-6, 6), col, 1.5)
		var bn: String = String(dz.def["name"])
		_mark_text(font, lp, (bn + " ✓ ausgewählt") if picked else ("1  " + bn + " anklicken"), col)
	if Game.faction_openings and fac == "red" and not Game.roles(Game.human).has("barracks") and Game.ctrl.place_id != sid:
		return
	var home: Vector3 = Game.players[Game.human]["start"]
	var dep = Game.nearest_supply_depot(home)
	if dep == null:
		return
	var dpos: Vector3 = Vector3(dep.position.x, Game.terrain.height_at(dep.position.x, dep.position.z) + 0.3, dep.position.z)
	if not cam.is_position_behind(dpos):
		var sp2 = cam.unproject_position(dpos)
		var col2 = Color(0.55, 0.85, 1.0)
		var vs2 = overlay.get_viewport_rect().size
		if vs2.x <= 120.0 or vs2.y <= 290.0:
			return
		var safe = Rect2(60, 110, vs2.x - 120, vs2.y - 290)   # frei von oberer Leiste und unterer Befehlsleiste
		if safe.has_point(sp2):
			overlay.draw_arc(sp2, 22.0 + pulse * 4.0, 0.0, TAU, 40, col2, 2.5)
			var lp2 = sp2 + Vector2(70, -48)
			overlay.draw_line(sp2 + Vector2(15, -12), lp2 + Vector2(-6, 6), col2, 1.5)
			_mark_text(font, lp2, "2  Nachschubdepot: Zentrum hier in der Nähe bauen", col2)
		else:
			# Depot außerhalb des sichtbaren Bereichs: Pfeil am Rand in seine Richtung
			var ctr = safe.get_center()
			var dir = (sp2 - ctr).normalized()
			var edge = Vector2(clamp(sp2.x, safe.position.x, safe.end.x), clamp(sp2.y, safe.position.y, safe.end.y))
			var side = Vector2(-dir.y, dir.x)
			var tip = edge + dir * 6.0
			overlay.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 26.0 + side * 14.0, tip - dir * 26.0 - side * 14.0]), Color(col2.r, col2.g, col2.b, 0.65 + pulse * 0.3))
			var tx = edge - dir * 30.0
			var label = "2  Nachschubdepot (dorthin scrollen)"
			var wlab = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			_mark_text(font, Vector2(clamp(tx.x - wlab * 0.5, 10.0, vs2.x - wlab - 10.0), tx.y + 5.0), label, col2)
	if Game.ctrl.mode == "place" and Game.ctrl.place_id == sid:
		var size: int = int(Defs.buildings[sid]["size"])
		_ground_ring(cam, dpos, 5.0 + size, Color(1.0, 0.4, 0.35, 0.9), false)
		_ground_ring(cam, dpos, 24.0, Color(0.5, 1.0, 0.6, 0.8), true)
		if _opening_supply_site != null and Game.can_place(sid, _opening_supply_site, Game.human).is_empty():
			var site := Game.footprint_center(_opening_supply_site, size)
			site.y = Game.terrain.height_at(site.x, site.z) + 0.15
			if not cam.is_position_behind(site):
				var label_at := cam.unproject_position(site) + Vector2(15, 12)
				_ground_ring(cam, site, size * 1.45, Color(0.5, 1.0, 0.6, 0.95), false)
				_mark_text(font, label_at, "Empfohlener Bauplatz", Color(0.5, 1.0, 0.6))

func _mark_text(font, pos: Vector2, text: String, col: Color) -> void:
	# dunkle Plakette mit farbigem Rand hinter dem Text: auf jedem Gelände lesbar
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	var r := Rect2(pos + Vector2(-8, -sz.y + 2), sz + Vector2(16, 8))
	overlay.draw_rect(r, Color(0.035, 0.05, 0.085, 0.85), true)
	overlay.draw_rect(r, Color(col.r, col.g, col.b, 0.9), false, 1.0)
	overlay.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
	overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)

func _ground_ring(cam: Camera3D, center: Vector3, radius: float, col: Color, dashed: bool) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a = TAU * i / 48.0
		var wp = center + Vector3(cos(a), 0, sin(a)) * radius
		wp.y = Game.terrain.ground_y(wp.x, wp.z) + 0.2
		if cam.is_position_behind(wp):
			return
		pts.append(cam.unproject_position(wp))
	if dashed:
		for i in range(0, pts.size() - 1, 2):
			overlay.draw_line(pts[i], pts[i + 1], col, 2.0)
	else:
		overlay.draw_polyline(pts, col, 2.5)

func _on_match_end(won: bool) -> void:
	if match_chat != null:
		match_chat.hide()
	if Game.mission != null:
		Game.mission.on_match_end(won)
		return
	_opening_complete = true
	opening_hint.hide()
	Game.sample_battle_review(true)
	end_layer = _dim_layer()
	var p = _center_panel(end_layer, 650)
	var v: VBoxContainer = p.get_child(0)
	var title = "SIEG" if won else "NIEDERLAGE"
	if Game.players[Game.human].team > 0:
		title = "%s · TEAM %d" % [title, Game.players[Game.human].team]
	if Game.spectator:
		title = "GEFECHT BEENDET"
	v.add_child(_label(title, 40, Color(0.5, 1.0, 0.6) if won else Color(1.0, 0.4, 0.35)))
	# Fraktionsstil: Tönung, Glanz und eine Zeile im Ton der eigenen Fraktion
	var tint: Color = MENU_TINT.get(cur_faction, MENU_TINT["west"])
	(end_layer as ColorRect).color = Color(tint.r, tint.g, tint.b, 0.78)
	p.material = _sheen
	if not Game.spectator:
		var lines := {"west": ["Auftrag erfüllt. Das Kommando dankt.", "Rückzug angeordnet. Wir sammeln uns neu."],
			"red": ["Ruhm dem Volk! Der Sieg gehört uns allen.", "Ein Rückschlag – das Zentralkomitee erwartet Besserung."],
			"shadow": ["Die Zelle lebt. Nimm mit, was übrig ist.", "Untertauchen. Wir kommen wieder."]}
		var pair: Array = lines.get(cur_faction, lines["west"])
		v.add_child(_label(pair[0] if won else pair[1], 17, Color(0.9, 0.9, 0.85)))
	if Game.coastal_control != null and Game.coastal_control.winner >= 0:
		var winner: int = Game.coastal_control.winner
		v.add_child(_label("Küstenkontrolle · %s (Spieler %d)" % [Game.players[winner]["name"], winner + 1], 16))
	v.add_child(_label("Spieldauer %s" % _clock(Game.time), 15, Color(0.7, 0.8, 0.9)))
	var g = GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 18)
	v.add_child(g)
	for t in ["Spieler", "Abschüsse", "Verluste", "Gebäude", "Einnahmen"]:
		g.add_child(_label(t, 13, Color(0.6, 0.7, 0.8)))
	for pl in Game.players:
		var team := " · Team %d" % pl.team if pl.team > 0 else ""
		g.add_child(_label("%s%s%s" % [pl["name"], team, " (Du)" if pl["id"] == Game.human and not Game.spectator else ""], 14, pl["color"].lightened(0.3)))
		g.add_child(_label(str(pl["kills"]), 14))
		g.add_child(_label(str(pl["losses"]), 14))
		g.add_child(_label(str(pl["built"]), 14))
		g.add_child(_label(_fmt(int(pl["income"])), 14))
	var review := _build_battle_review(v)
	review.hide()
	var bh = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	v.add_child(bh)
	bh.add_child(_button("Neues Gefecht", _new_game, Vector2(200, 44)))
	bh.add_child(_button("Gefechtsverlauf", func():
		review.visible = not review.visible
		g.visible = not review.visible, Vector2(150, 44)))
	bh.add_child(_button("Zuschauen", _close_end, Vector2(115, 44)))
	if not Game.spectator:
		bh.add_child(_button("Rückmeldung …", func(): Playtest.open(self), Vector2(140, 44)))
	bh.add_child(_button("Beenden", _quit, Vector2(95, 44)))

func _build_battle_review(parent: VBoxContainer) -> VBoxContainer:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var sample_time := _label("", 17, Color(0.83, 0.92, 1.0))
	box.add_child(sample_time)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = Game.battle_review.snapshots.size() - 1
	slider.step = 1.0
	box.add_child(slider)
	var rows := GridContainer.new()
	rows.columns = 6
	rows.add_theme_constant_override("h_separation", 15)
	box.add_child(rows)
	var entries: Array[Label] = []
	for heading in ["Spieler", "Kampftruppen", "Sammler", "Produktion", "Einnahmen", "Verluste"]:
		rows.add_child(_label(heading, 13, Color(0.6, 0.74, 0.86)))
	for player in Game.players:
		rows.add_child(_label("%s · P%d" % [player["name"], player["id"] + 1], 14, player["color"].lightened(0.3)))
		for column in 5:
			var value := _label("", 14)
			rows.add_child(value)
			entries.append(value)
	var recent := _label("", 13, Color(0.75, 0.84, 0.92))
	recent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(recent)
	var update := func(index: float):
		var frame: Dictionary = Game.battle_review.snapshots[int(index)]
		var at: int = frame["time"]
		sample_time.text = "Stand bei %s" % _clock(at)
		for i in frame["players"].size():
			var side: Dictionary = frame["players"][i]
			var fields := [str(side["army"]), str(side["collectors"]), str(side["production"]), _fmt(side["income"]), str(side["losses"])]
			for column in fields.size():
				entries[i * 5 + column].text = fields[column]
		var lines := PackedStringArray()
		var events: Array = Game.battle_review.events
		for j in range(events.size() - 1, -1, -1):
			var e: Dictionary = events[j]
			if e["time"] <= at:
				var line := "P%d verlor %s" % [e.player + 1, e.object]
				if e.has("attacker"):
					var attacker := "P%d" % [e.attacker + 1]
					if e.has("source"):
						attacker = "%s (%s)" % [e.source, attacker]
					line = "%s zerstörte %s (P%d)" % [attacker, e.object, e.player + 1]
				lines.append("%s · %s" % [_clock(e.time), line])
				if lines.size() == 3:
					break
		lines.reverse()
		recent.text = "\n".join(lines) if not lines.is_empty() else "Bis hier keine Verluste von Sammlern oder wichtigen Gebäuden."
	slider.value_changed.connect(update)
	slider.set_value_no_signal(slider.max_value)
	update.call(slider.value)
	if not Game.battle_review.events.is_empty():
		var jump := OptionButton.new()
		jump.name = "Verlustauswahl"
		jump.fit_to_longest_item = false
		jump.add_item("Zu einem Verlust springen …")
		jump.set_item_disabled(0, true)
		for event in Game.battle_review.events:
			jump.add_item("%s · P%d verlor %s" % [_clock(event.time), event.player + 1, event.object])
		jump.item_selected.connect(func(index: int):
			if index <= 0:
				return
			var event: Dictionary = Game.battle_review.events[index - 1]
			var sample: int = Game.battle_review.snapshots.find_custom(func(frame): return frame.time >= event.time)
			slider.value = sample if sample >= 0 else slider.max_value)
		jump.tooltip_text = "Zeigt den ersten gespeicherten Stand zum Verlust oder danach."
		box.add_child(jump)
	var save_row := HBoxContainer.new()
	box.add_child(save_row)
	var saved := _label("", 13)
	saved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saved.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	save_row.add_child(_button("Bericht speichern", func():
		var path: String = Game.battle_review.save(Game.map_spec["name"])
		saved.text = path if not path.is_empty() else "Der Bericht konnte nicht gespeichert werden."
		saved.tooltip_text = saved.text))
	save_row.add_child(saved)
	return box

func _help_from_pause() -> void:
	toggle_pause()
	toggle_help()

func _new_game() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _close_end() -> void:
	if end_layer != null:
		end_layer.queue_free()
		end_layer = null

func _quit() -> void:
	get_tree().quit()
