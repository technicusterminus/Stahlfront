extends RefCounted
## Lokale Koordinaten im 512er Original. Mundmitte, halbe Breite, Steigung,
## linke und rechte Braue. ORAKEL und unbekannte Bilder bleiben unverändert.
const FEATURES := {
	"p_mira": [204,252,25,-0.12,156,145,230,136],
	"p_asha": [206,215,19,-0.10,172,137,226,125],
	"p_funke": [217,210,31,-0.12,179,135,232,125],
	"p_aldane": [225,219,24,-0.16,180,144,243,134],
	"p_brandt": [215,217,22,-0.10,173,127,230,116],
	"p_dorn": [224,164,22,0.0,193,113,242,109],
	"p_elin": [208,229,26,-0.08,168,147,225,133],
	"p_falke": [211,205,31,-0.17,174,144,229,135],
	"p_irina": [322,220,21,0.06,293,127,356,132],
	"p_jago": [239,211,29,-0.18,191,140,254,126],
	"p_karga": [227,211,23,-0.15,183,143,236,133],
	"p_lasarew": [232,217,26,-0.06,186,134,252,126],
	"p_lena": [345,219,20,0.03,321,131,374,134],
	"p_nastja": [276,248,33,-0.04,242,160,314,158],
	"p_pip": [216,234,22,-0.1,182,159,244,149],
	"p_reyes": [209,239,21,-0.2,171,167,226,152],
	"p_vogt": [285,246,31,0.03,259,153,323,150],
	"p_wehn": [237,162,17,0.0,211,102,257,99],
	"p_wolkow": [229,154,18,0.0,202,104,244,97],
}
# Brauenhöhe, Neigung der inneren Brauen, Lächeln
const WORRIED := Vector3(0.45,0.85,-0.7)
const URGENT := Vector3(-0.55,-0.8,-0.45)
const RELIEVED := Vector3(0.3,0.1,0.96)
const QUESTION := Vector3(0.95,0.25,0.0)
var material := ShaderMaterial.new()
var active := false
var mood := Vector3.ZERO
var jaw := 0.0
var elapsed := 0.0

func _init() -> void:
	material.shader = preload("res://scripts/radio_expression.gdshader")

static func emotion(line: String) -> Vector3:
	var s := line.to_lower()
	for word in ["verloren","verletzt","angst","tot ","gefallen","leider","sorge","gestorben"]:
		if s.contains(word):
			return WORRIED
	for word in ["danke","geschafft","sauber","gut gemacht","gerettet","endlich","schön,","gewonnen"]:
		if s.contains(word):
			return RELIEVED
	if s.contains("?"):
		return QUESTION
	for word in ["!","achtung","sofort","alarm","beschuss","gefahr","schnell"]:
		if s.contains(word):
			return URGENT
	return Vector3.ZERO

func begin(pic: TextureRect, id: String, line: String) -> void:
	active = FEATURES.has(id) and pic.texture != null
	pic.material = material if active else null
	if not active:
		return
	var a: Array = FEATURES[id]
	material.set_shader_parameter("mouth", Vector4(a[0],a[1],a[2],a[3]))
	material.set_shader_parameter("brows", Vector4(a[4],a[5],a[6],a[7]))
	material.set_shader_parameter("open_smile", id in ["p_funke","p_jago","p_pip"])
	mood = emotion(line)
	jaw = 0.0
	elapsed = 0.0
	advance(0.0,0.0)

func advance(delta: float, level: float) -> void:
	if not active:
		return
	elapsed += delta
	jaw = lerpf(jaw, level, 1.0-exp(-delta*(37.0 if level > jaw else 20.0)))
	var strength := smoothstep(0.0,0.24,elapsed)*(0.76+0.24*jaw)
	material.set_shader_parameter("expression", mood*strength)
	material.set_shader_parameter("speech", jaw)
