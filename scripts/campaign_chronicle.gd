extends RefCounted
## Drei persönliche Chroniken. Die Stimmen ergänzen den Auftrag vor dem Start.
const Emblem = preload("res://scripts/emblem.gd")
const STYLES := {
	"west": ["LOGBUCH", Color("#79e4fb"), Color("#0c293d")],
	"red": ["SCHICHTBUCH", Color("#ffcb82"), Color("#421c21")],
	"shadow": ["AM FEUER", Color("#ffb862"), Color("#322718")]
}
const NOTES := {
	"c1": ["Elin Voss", "Heute Nacht hat mich im Hafen jemand beim Namen gerufen. Der Empfänger war seit fünfzehn Jahren still."],
	"c2": ["Falke", "Auf Elins Karte endet die Welt am Kamm. Ich habe das Blatt umgedreht. Da ist noch Platz."],
	"c3": ["Mira Tanaka", "Sechs Fahrer haben unterschrieben. Sechs Unterschriften will ich auf dem Rückweg wiedersehen."],
	"c4": ["Elin Voss", "Der Rat hat schon einen Schuldigen eingetragen. Ich lasse die Zeile in meinem Bericht frei."],
	"c5": ["Falke", "Pip hat mir einen Stock geschnitzt. Wenn ich zu Hause bin, soll er in die Vitrine zu meinen Orden."],
	"c6": ["Mira Tanaka", "Durch das Glas sehe ich die ganze Stadt dreimal. Ich suche nur ein einziges Gesicht."],
	"c7": ["Elin Voss", "Falls das Netz heute ausgeht, bleibt uns Papier. Mira hat die Namen mit der Hand abgeschrieben."],
	"r1": ["Ilja Wolkow", "An meiner Maschine hängt noch die Karte von der letzten Frühschicht. Ich habe nie ausgestempelt."],
	"r2": ["Nastja Petrowa", "Die Schiene singt immer denselben Ton. Ich habe die Uhr daneben gelegt. Sie geht nach."],
	"r3": ["Ilja Wolkow", "Vierhundert Familien. In der Spalte für Gepäck hat einer seinen ganzen Obstgarten eingetragen. Zwölf Setzlinge."],
	"r4": ["Dmitri Karpow", "Mischa, halt mal den Bleistift. Wenn die Schienen bis zum anderen Ufer reichen, fährt heute noch ein Wagen."],
	"r5": ["Nastja Petrowa", "Drei Nächte mit derselben Aufnahme. Beim Frühstück habe ich die Stimme am Nachbartisch erkannt."],
	"r6": ["Ilja Wolkow", "Vor der Brücke zählt jeder den Mann neben sich. So haben wir es nach einem Unfall in der Halle gemacht."],
	"r7": ["Dmitri Karpow", "Für die nächste Schicht liegen Brot und ein sauberer Lappen bereit. Wer zuerst oben ist, setzt Wasser auf."],
	"s1": ["Asha Karim", "Als Kind durfte ich die Glut von Feuer zu Feuer tragen. Heute darf ich an jedem sitzen und mitreden."],
	"s2": ["Mutter Karga", "Leg dein Ohr an den Stein. Jetzt heb den Kopf. Hörst du, wie das Pochen in dir weitergeht?"],
	"s3": ["Asha Karim", "Zwei Lager erzählen mir, wer hier war. Ich frage den Schnee."],
	"s4": ["Jago Moreau", "Dorn will Wegzoll. Seine Maschine will einen Tropfen Öl. Mit einer von beiden Forderungen kann ich leben."],
	"s5": ["Lena Voss", "Asha kennt jeden Pfad zu den Masten. Ich kenne die Handschrift meiner Schwester."],
	"s6": ["Jago Moreau", "Die alten Schilder sagen, wo die Züge hielten. Der Luftzug sagt mir, wo wir wieder rauskommen."],
	"s7": ["Mutter Karga", "Jago fragt, wie groß das Feuer werden soll. Ich sage ihm, wie viele Plätze wir brauchen."]
}

static func conclusion(runner) -> String:
	match runner.m.id:
		"c7":
			var stops: Array = runner._objs.filter(func(o): return o.has("pickup") and runner.done.has(o.id))
			return "Logbuch · Rettung gelungen an den Sammelstellen %s." % " und ".join(stops.map(func(o): return o.pickup))
		"r7":
			return "Schichtbuch · Beide Pumpen laufen. Der Westschacht hat wieder Luft."
		_:
			return "Am Feuer · Die beiden Scherben liegen wieder zusammen."

static func add_page(parent: Container, runner) -> void:
	var id: String = runner.m.id
	var entry: Array = NOTES[id]
	var style: Array = STYLES[runner.m.faction]
	var accent: Color = style[1]
	var panel := PanelContainer.new()
	panel.name = "Chronik"
	var paper := StyleBoxFlat.new()
	paper.bg_color = style[2]
	paper.border_color = accent
	paper.border_width_left = 3
	paper.content_margin_left = 9
	paper.content_margin_right = 10
	paper.content_margin_top = 8
	paper.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", paper)
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var face := TextureRect.new()
	face.name = "Erzaehler"
	face.texture = runner._portrait(runner.PORTRAITS[entry[0]])
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.custom_minimum_size = Vector2(68, 68)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	lines.add_child(runner._lbl("%s    %02d / 07     ·     %s" % [style[0], int(id[1]), entry[0]], 13, accent))
	lines.add_child(runner._lbl("„%s“" % entry[1], 16, Color("#fff7e7")))
	var badge := Emblem.new()
	row.add_child(badge)
	badge.set_faction(runner.m.faction, accent)
	var fit := func(): badge.visible = panel.size.x >= 490
	panel.resized.connect(fit)
	fit.call()
