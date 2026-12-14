extends Control
## Artwork for command buttons. Frames are shared by the icon and portrait grids.

const FRAME_SIZE := Vector2i(128, 88)
const SHADOW := Color("#11151a")
const MATERIALS := {
	"west": [Color("#7b92a0"), Color("#293841"), Color("#131d28"), Color("#b4cbd8"), Color("#e0f0f6")],
	"red": [Color("#b18b53"), Color("#452e30"), Color("#211c22"), Color("#d6ae72"), Color("#fae2bd")],
	"shadow": [Color("#93724c"), Color("#403a2a"), Color("#22251e"), Color("#c7ae7d"), Color("#f2e3b9")],
}
static var _frames := {}

var command := ""
var resource_kind := ""
var faction := "west"
var signal_color := Color("#8cbbd5")
var _metal: Color
var _highlight: Color

static func apply_frames(button: Button, faction_id: String, team: Color) -> void:
	var key := faction_id + team.to_html(false)
	if not _frames.has(key):
		var styles := {}
		for state in ["normal", "hover", "pressed", "disabled"]:
			var frame := StyleBoxTexture.new()
			frame.texture = _paint_frame(faction_id, team, state)
			for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
				frame.set_texture_margin(side, 13.0)
				frame.set_content_margin(side, 0.0)
			styles[state] = frame
		_frames[key] = styles
	for state in _frames[key]:
		button.add_theme_stylebox_override(state, _frames[key][state])

static func _paint_frame(faction_id: String, team: Color, state: String) -> Texture2D:
	var image := Image.create(FRAME_SIZE.x, FRAME_SIZE.y, false, Image.FORMAT_RGBA8)
	var bright := {"normal": 0.0, "hover": 0.15, "pressed": 0.06, "disabled": -0.14}
	var light: float = bright[state]
	var material: Array = MATERIALS[faction_id]
	var alloy: Color = material[0]
	var face: Color = material[1]
	var base: Color = material[2]
	for y in FRAME_SIZE.y:
		var height := float(y) / float(FRAME_SIZE.y - 1)
		for x in FRAME_SIZE.x:
			var dx := mini(x, FRAME_SIZE.x - x - 1)
			var dy := mini(y, FRAME_SIZE.y - y - 1)
			var corner := 8
			if faction_id == "red":
				corner = 3
			elif faction_id == "shadow":
				corner = 11 if (x < FRAME_SIZE.x / 2) != (y < FRAME_SIZE.y / 2) else 5
			if dx + dy < corner:
				continue
			var rim := mini(mini(dx, dy), (dx + dy - corner) / 2)
			var noise := float((x * 47 + y * 71 + x * y * 13) % 17) / 16.0
			var color := face.lerp(base, height)
			color = color.lightened(noise * (0.065 if faction_id == "shadow" else 0.025) + light * 0.35)
			if rim == 0:
				color = Color("#090d12")
			elif rim <= 2:
				color = alloy.darkened(height * 0.36).lightened(light + noise * 0.10)
			elif rim <= 4:
				color = Color("#494743").lerp(Color("#20252a"), height).lightened(light * 0.5)
			elif rim == 5:
				color = Color("#11171d")
			elif dy > 6 and dx > 7 and y % 4 == 0:
				color = color.darkened(0.045)
			match faction_id:
				"west":
					if y in [8, 9] and x >= 43 and x < 85:
						var pulse := 1.0 - absf(float(x) - 63.5) / 21.0
						color = color.lerp(team.lightened(0.36), pulse * (0.84 + light))
					if (dy == 11 and dx in [13, 14, 15, 16, 17, 18]) or (dx == 12 and dy in [12, 13]):
						color = alloy.darkened(0.12)
				"red":
					if y >= 8 and y <= 12 and x >= 21 and x < 107:
						color = color.lerp(team.lightened(0.10), 0.38 + light)
					if (dx == 7 or dx == 8) and dy >= 20:
						color = color.lerp(alloy, 0.48)
					if (dx - 11) * (dx - 11) + (dy - 11) * (dy - 11) < 6:
						color = alloy.lightened(0.23 if y < 44 else -0.20)
				"shadow":
					if y in [8, 9, 10] and x >= 30 and x < 98 and (x + y * 2) % 14 < 8:
						color = color.lerp(alloy.lightened(0.22), 0.62 + light)
					if dx > 9 and dy > 8 and (x * 3 + y * 5) % 43 < 2:
						color = color.lerp(alloy, 0.22)
					if dx in [10, 11, 12] and dy in [10, 11]:
						color = alloy.lightened(0.13 if dx == 10 else -0.24)
			if y >= 61 and rim > 6:
				color = color.darkened(0.32)
				if y == 61:
					color = color.lerp(alloy, 0.25)
			if state == "disabled":
				color = color.lerp(Color("#14191e"), 0.42)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)

func _draw() -> void:
	_metal = MATERIALS[faction][3]
	_highlight = MATERIALS[faction][4]
	var p := size * 0.5
	draw_set_transform(p - Vector2(24, 19))
	match command:
		"rally":
			draw_arc(Vector2(15,32), 5, 0, TAU, 16, _metal, 2.0, true)
			draw_line(Vector2(15,32),Vector2(15,2),_highlight,3,true)
			var pennant := PackedVector2Array([Vector2(16,3),Vector2(42,7),Vector2(35,14),Vector2(42,21),Vector2(16,18)])
			draw_colored_polygon(pennant, signal_color)
			_outline(pennant,_highlight)
		"stop":
			var plate := PackedVector2Array([Vector2(16, 2), Vector2(32, 2), Vector2(42, 12), Vector2(42, 25), Vector2(32, 36), Vector2(16, 36), Vector2(6, 25), Vector2(6, 12)])
			draw_colored_polygon(plate, Color("#582f2b"))
			_outline(plate, Color("#d39b74"))
			var hand := PackedVector2Array([Vector2(19, 29), Vector2(14, 21), Vector2(15, 17), Vector2(19, 20), Vector2(19, 10), Vector2(22, 9), Vector2(23, 17), Vector2(24, 8), Vector2(27, 8), Vector2(27, 17), Vector2(29, 10), Vector2(32, 11), Vector2(31, 21), Vector2(29, 29)])
			draw_colored_polygon(hand, _highlight)
		"attackmove":
			var center := Vector2(19, 20)
			for angle in [0.1, 1.67, 3.24, 4.81]:
				draw_arc(center, 13, angle, angle + 1.17, 12, signal_color.lightened(0.25), 2, true)
			draw_line(Vector2(4, 32), Vector2(20, 20), _metal.darkened(0.28), 3, true)
			var arrow := PackedVector2Array([Vector2(11, 32), Vector2(30, 13), Vector2(24, 9), Vector2(44, 5), Vector2(42, 25), Vector2(37, 19), Vector2(18, 37)])
			draw_colored_polygon(arrow, _metal)
			_outline(arrow, _highlight)
		"guard":
			var shield := PackedVector2Array([Vector2(8, 6), Vector2(24, 2), Vector2(40, 6), Vector2(37, 23), Vector2(24, 35), Vector2(11, 23)])
			draw_colored_polygon(shield, _metal.darkened(0.35))
			_outline(shield, _highlight)
			draw_line(Vector2(24, 8), Vector2(24, 27), signal_color.lightened(0.35), 3, true)
		"capture":
			draw_rect(Rect2(8, 22, 26, 13), _metal.darkened(0.3))
			draw_rect(Rect2(17, 27, 7, 8), Color("#241c16"))
			draw_line(Vector2(21, 22), Vector2(21, 1), _highlight, 2.5, true)
			var flag := PackedVector2Array([Vector2(22, 1), Vector2(42, 5), Vector2(37, 9), Vector2(42, 14), Vector2(22, 13)])
			draw_colored_polygon(flag, signal_color.lightened(0.25))
			_outline(flag, _highlight)
		"unload", "unload_at":
			_armor(Vector2(15, 15), _metal)
			for k in 3:
				var at := Vector2(30 + k * 6, 13 + k * 8)
				draw_circle(at, 3.0, _highlight)
				draw_line(at + Vector2(0, 3), at + Vector2(0, 8), _highlight, 2.5, true)
			if command == "unload_at":
				draw_arc(Vector2(14, 32), 6, 0, TAU, 18, signal_color.lightened(0.35), 2.0, true)
		"face":
			_armor(Vector2(24, 21), _metal)
			draw_arc(Vector2(24, 20), 16, 0.45, 5.05, 22, signal_color.lightened(0.35), 2.5, true)
			draw_colored_polygon(PackedVector2Array([Vector2(25, 1), Vector2(36, 5), Vector2(26, 11)]), _highlight)
		"formation":
			for x in [10, 24, 38]:
				for y in [11, 26]:
					_gem(Vector2(x, y), 5.5, _metal)
		"same":
			_armor(Vector2(15, 17), _metal.darkened(0.33))
			_armor(Vector2(31, 14), _highlight)
			for origin in [Vector2(5, 5), Vector2(43, 5), Vector2(5, 34), Vector2(43, 34)]:
				var sx := 1.0 if origin.x < 24 else -1.0
				var sy := 1.0 if origin.y < 19 else -1.0
				draw_polyline(PackedVector2Array([origin + Vector2(0, sy * 6), origin, origin + Vector2(sx * 6, 0)]), signal_color.lightened(0.22), 2, true)
		"harvest":
			_material()
		"upgrade":
			for y in [2, 13, 24]:
				var chev := PackedVector2Array([Vector2(24, y), Vector2(38, y + 11), Vector2(32, y + 11), Vector2(24, y + 5), Vector2(16, y + 11), Vector2(10, y + 11)])
				draw_colored_polygon(chev, signal_color.lightened(0.3) if y == 2 else _metal)
				_outline(chev, _highlight)
		"ability":
			match resource_kind:
				"mark":
					draw_arc(Vector2(24, 19), 13, 0, TAU, 28, _highlight, 2.5, true)
					for d in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
						draw_line(Vector2(24, 19) + d * 7, Vector2(24, 19) + d * 17, _metal, 3, true)
					_gem(Vector2(24, 19), 3, signal_color)
				"repair":
					draw_rect(Rect2(8, 10, 32, 23), _metal.darkened(0.2))
					draw_polyline(PackedVector2Array([Vector2(17, 10), Vector2(17, 6), Vector2(30, 6), Vector2(30, 10)]), _highlight, 2, true)
					draw_line(Vector2(24, 15), Vector2(24, 28), _highlight, 4)
					draw_line(Vector2(17, 21), Vector2(31, 21), _highlight, 4)
				"divert":
					for y in [27, 22, 17]:
						draw_circle(Vector2(15, y), 8, _metal)
						draw_arc(Vector2(15, y), 8, 0, TAU, 18, _highlight, 1.5, true)
					draw_polyline(PackedVector2Array([Vector2(25, 21), Vector2(36, 21), Vector2(36, 9)]), _highlight, 3, true)
					draw_colored_polygon(PackedVector2Array([Vector2(30, 12), Vector2(36, 4), Vector2(42, 12)]), _highlight)
				_:
					_star(Vector2(24, 19), 16.0, 6.5, _metal)
					_gem(Vector2(24, 19), 7.0, signal_color.lightened(0.4))
		"fire_super":
			draw_arc(Vector2(24, 19), 16, 0, TAU, 32, signal_color, 2, true)
			_star(Vector2(24, 19), 14.0, 4.0, Color("#f2aa78"))
		"cancel_build":
			_gem(Vector2(24, 19), 17.0, Color("#6b4841"))
			draw_line(Vector2(18, 13), Vector2(30, 25), _highlight, 3, true)
			draw_line(Vector2(30, 13), Vector2(18, 25), _highlight, 3, true)
		"sell":
			for y in [28, 22, 16, 10]:
				draw_circle(Vector2(24, y), 10, _metal, true, -1, true)
				draw_arc(Vector2(24, y), 10, 0, TAU, 24, Color("#61482e"), 1.5, true)

func _armor(center: Vector2, color: Color) -> void:
	var helmet := PackedVector2Array([Vector2(-9, 4), Vector2(-8, -3), Vector2(-4, -8), Vector2(4, -8), Vector2(8, -3), Vector2(9, 4), Vector2(5, 4), Vector2(2, 8), Vector2(-3, 8), Vector2(-6, 4)])
	if faction == "red":
		helmet = PackedVector2Array([Vector2(-10, 5), Vector2(-9, -3), Vector2(-5, -8), Vector2(5, -8), Vector2(9, -3), Vector2(10, 5), Vector2(5, 5), Vector2(4, 9), Vector2(-4, 9), Vector2(-5, 5)])
	elif faction == "shadow":
		helmet = PackedVector2Array([Vector2(-10, 6), Vector2(-7, -4), Vector2(-1, -9), Vector2(5, -7), Vector2(9, -1), Vector2(10, 7), Vector2(5, 5), Vector2(2, 10), Vector2(-4, 9)])
	helmet = Transform2D(0.0, center) * helmet
	draw_colored_polygon(helmet, color)
	_outline(helmet, _metal.darkened(0.34))
	draw_line(center + Vector2(-5, 1), center + Vector2(5, 1), SHADOW, 2, true)
	draw_line(center + Vector2(-8, 12), center + Vector2(8, 12), color, 3, true)

func _material() -> void:
	match resource_kind:
		"wood":
			for y in [11, 19, 27]:
				draw_line(Vector2(13, y), Vector2(34, y), _metal.darkened(0.16), 5, true)
				draw_circle(Vector2(34, y), 3, _metal, true, -1, true)
		"oil":
			var drop := PackedVector2Array([Vector2(24, 3), Vector2(33, 17), Vector2(35, 24), Vector2(31, 31), Vector2(24, 34), Vector2(17, 31), Vector2(13, 24), Vector2(15, 17)])
			draw_colored_polygon(drop, signal_color.lightened(0.14))
			_outline(drop, _metal)
			draw_arc(Vector2(24, 24), 6, 0.9, 2.65, 10, _highlight, 2, true)
		"iron", "gold":
			_gem(Vector2(17, 23), 10.0, signal_color.darkened(0.15))
			_gem(Vector2(30, 17), 13.0, signal_color.lightened(0.2))
		_:
			var rect := Rect2(12, 9, 24, 22)
			draw_rect(rect, Color("#534637"))
			draw_rect(rect, _metal, false, 2)
			draw_line(rect.position, rect.end, _metal, 2, true)
			draw_line(Vector2(36, 9), Vector2(12, 31), _metal, 2, true)

func _star(center: Vector2, outer: float, inner: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 16:
		var angle := TAU * i / 16.0
		points.append(center + Vector2(cos(angle), sin(angle)) * (outer if i % 2 == 0 else inner))
	draw_colored_polygon(points, color)
	_outline(points, _highlight)

func _gem(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)])
	draw_colored_polygon(points, color)
	draw_colored_polygon(PackedVector2Array([points[0], center, points[3]]), color.lightened(0.3))
	_outline(points, _metal)

func _outline(points: PackedVector2Array, color: Color) -> void:
	var loop := points.duplicate()
	loop.append(points[0])
	draw_polyline(loop, color, 1.4, true)
