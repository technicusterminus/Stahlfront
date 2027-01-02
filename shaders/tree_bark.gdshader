shader_type spatial;
// Rinde folgt dem Ast: Farbe und Relief über die Mesh-UV, dunkler Wurzelansatz, Moos auf der Wetterseite.
#include "res://shaders/tree_wind.gdshaderinc"
global uniform float world_size;

uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float birch = 0.0;
uniform float moss = 0.5;
uniform float relief = 1.0;
uniform float wind = 0.12;
uniform float sway_h = 5.5;

varying float vis;
varying float height;
varying vec3 facing;
varying vec3 burn_tint;

void vertex() {
	height = VERTEX.y;
	burn_tint = COLOR.rgb;
	VERTEX += tree_sway(VERTEX, MODEL_MATRIX, TIME, wind, sway_h);
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec2 f = textureLod(fog_tex, MODEL_MATRIX[3].xz / world_size + 0.5, 0.0).rg;
	vis = mix(mix(0.0, 0.38, f.g), 1.0, smoothstep(0.1, 0.9, f.r));
}

void fragment() {
	vec3 c = texture(bark, UV).rgb;
	float grain = dot(c, vec3(0.34));
	vec3 col = c * tint;
	if (birch > 0.0) {
		// Weiße, quer gerissene Rinde, zum Boden hin dunkel und borkig.
		float streak = texture(bark, vec2(UV.y * 0.9, UV.x * 0.23) + 0.31).g;
		float scar = smoothstep(0.034, 0.016, streak);
		vec3 white = mix(vec3(0.42, 0.39, 0.34), vec3(0.66, 0.63, 0.57), smoothstep(0.02, 0.12, grain));
		white = mix(white, vec3(0.045, 0.038, 0.034), scar);
		col = mix(col, white, birch * smoothstep(0.25, 1.1, height + grain * 2.0));
	}
	float damp = (1.0 - smoothstep(0.0, 1.5, height)) * 0.75 + 0.25;
	float green = moss * damp * smoothstep(0.1, 0.9, dot(facing, normalize(vec3(-0.5, 0.45, -0.72))) + grain * 1.5);
	col = mix(col, vec3(0.085, 0.115, 0.035) * (0.5 + grain * 4.0), green * 0.8);
	col *= mix(0.45, 1.0, smoothstep(-0.2, 0.7, height));
	ALBEDO = col * vis * burn_tint * (1.0-wetness*(0.15+0.24*damp));
	NORMAL_MAP = texture(bark_n, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = mix(0.94,0.58,wetness);
	SPECULAR = 0.25 * vis;
}
