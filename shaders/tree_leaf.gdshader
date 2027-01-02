shader_type spatial;
render_mode cull_disabled;
// Laub und Nadeln aus dem Zweigatlas: Durchsicht, Licht wie auf einer runden Krone,
// Tiefenschatten im Inneren, durchscheinendes Gegenlicht, Nebel des Krieges.
#include "res://shaders/tree_wind.gdshaderinc"
global uniform float world_size;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas_n : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D occ_tex : filter_linear, repeat_disable;
uniform sampler2D disturbance : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D ground_scars : hint_default_transparent, filter_linear, repeat_disable;
uniform bool use_occ = false;
uniform float wind = 0.12;
uniform float sway_h = 5.5;
uniform float brightness = 1.28;

varying float vis;
varying vec3 tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 uv = origin.xz / world_size + 0.5;
	// UV2.x = Lage in der Krone (0 innen, 1 außen), UV2.y = eigener Zufallswert des Zweigs
	VERTEX += tree_sway(VERTEX, MODEL_MATRIX, TIME, wind, sway_h);
	float flutter = sin(TIME * 4.3 + UV2.y * 40.0 + origin.x) * 0.6 + sin(TIME * 2.6 + UV2.y * 91.0) * 0.4;
	VERTEX += NORMAL * flutter * (0.017+0.019*wetness) * UV2.x * smoothstep(0.5,0.8,normalize(MODEL_MATRIX[1].xyz).y);
	if (use_occ) {
		vec4 oc = textureLod(occ_tex, uv, 0.0);
		float occ = clamp(max(max(oc.r, oc.g), max(oc.b, oc.a)) * 1.6 - 0.3, 0.0, 1.0);
		vec2 scar = textureLod(disturbance, uv, 0.0).rg;
		vec2 damage = textureLod(ground_scars,uv,0.0).ba;
		VERTEX *= 1.0-smoothstep(0.12,0.56,max(damage.x,damage.y));
		VERTEX.y *= (1.0 - occ) * (1.0 - min(0.96, scar.r + 0.65 * scar.g));
	}
	vec2 f = textureLod(fog_tex, uv, 0.0).rg;
	vis = mix(mix(0.0, 0.38, f.g), 1.0, smoothstep(0.1, 0.9, f.r));
	float own = UV2.y - 0.5;
	tint = COLOR.rgb * (1.0 + own * 0.34) * vec3(1.0 + own * 0.20, 1.0, 1.0 - own * 0.16);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	// Kleine Stufen der Textur verlieren Deckung, ferne Kronen würden sonst kahl.
	vec2 px = UV * vec2(textureSize(atlas, 0));
	float level = 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px))) + 0.0001);
	ALPHA = t.a * (1.0 + max(0.0, level) * 0.18);
	// Zweige genau von der Kante gesehen wären nur noch Striche: ausdünnen.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALPHA *= smoothstep(0.06, 0.34, abs(dot(face, VIEW)));
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	// Die Normale gehört zur Krone, nicht zur Fläche: beide Seiten gleich beleuchten.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL_MAP = texture(atlas_n, UV).rgb;
	NORMAL_MAP_DEPTH = 0.55;
	float depth = mix(0.34, 1.0, smoothstep(0.0, 0.95, UV2.x));
	vec3 c = t.rgb * tint * brightness * depth * (1.0-0.18*wetness);
	ALBEDO = c * vis;
	ROUGHNESS = mix(0.78,0.41,wetness*UV2.x);
	SPECULAR = (0.22+0.18*wetness) * vis;
	BACKLIGHT = c * vec3(0.34, 0.42, 0.14) * UV2.x * vis;
	AO = mix(0.35, 1.0, UV2.x);
	AO_LIGHT_AFFECT = 0.35;
}
