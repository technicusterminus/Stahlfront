shader_type spatial;
global uniform float world_size;
global uniform float wetness;
render_mode cull_disabled;
#include "res://shaders/gust.gdshaderinc"
#include "res://shaders/track_ruts.gdshaderinc"
#include "res://shaders/furrow_texture.gdshaderinc"
// Vegetation: Wind, Farbverlauf zur Spitze, Durchscheinen, Nebel des Krieges,
// Platzhalter-Textur (unter Gebaeuden verschwindet das Gras).

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D occ_tex : filter_linear, repeat_disable;
uniform sampler2D ground_detail : hint_default_transparent, filter_linear, repeat_disable;
uniform bool use_occ = false;
uniform bool flowers = false;
uniform bool broadleaf = false;
uniform sampler2D disturbance : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D ground_scars : hint_default_transparent, filter_linear, repeat_disable;
uniform float wind = 0.12;
uniform float sway_h = 0.7;
uniform vec3 base_col : source_color = vec3(0.6);
uniform vec3 tip_col : source_color = vec3(1.0);
uniform float rough = 0.85;
uniform float translucency = 0.35;

varying float vis;
varying float hf;
varying vec3 icol;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	hf = clamp(VERTEX.y / sway_h, 0.0, 1.0);
	vec2 uv = origin.xz / world_size + 0.5;
	float occ = 0.0;
	if (use_occ) {
		vec4 oc = textureLod(occ_tex, uv, 0.0);
		occ = clamp(max(max(oc.r, oc.g), max(oc.b, oc.a)) * 1.6 - 0.3, 0.0, 1.0);
		vec3 bed = textureLod(ground_detail,uv,0.0).rgb;
		float shoulder = smoothstep(0.12,0.5,bed.r)*(1.0-0.72*smoothstep(0.72,0.96,bed.r));
		float clear = max(smoothstep(0.06,0.23,bed.g),max(shoulder,0.86*bed.b));
		VERTEX *= 1.0-clear;
		occ = max(occ,clear);
	}
	vec2 gust = gust_at(origin.xz,TIME,wetness);
	vec2 force = gust*wind*hf*hf;
	// Bei starker Biegung senkt sich die Spitze. Wurzeln bleiben ortsfest.
	float amplitude = length(force)/max(0.08,sway_h*length(MODEL_MATRIX[1].xyz));
	VERTEX.y *= 1.0-min(0.32,0.55*amplitude*amplitude);
	vec2 scar = use_occ ? textureLod(disturbance, uv, 0.0).rg : vec2(0.0);
	vec2 damage = use_occ ? textureLod(ground_scars,uv,0.0).ba : vec2(0.0);
	float burn = smoothstep(0.09,0.60,max(damage.x,damage.y));
	float crushed = use_occ ? smoothstep(0.04,0.53,rut_at(origin.xz).r) : 0.0;
	if (use_occ && furrow_grid.z>0.0) {
		vec2 layer = furrow_at(origin.xz+0.5*world_size).xy;
		crushed = max(crushed,smoothstep(0.012,0.075,layer.x));
		VERTEX.y -= layer.x/max(0.05,length(MODEL_MATRIX[1].xyz));
	}
	force += vec2(0.31, 0.13) * scar.g * hf;
	VERTEX += vec3(force.x, 0.0, force.y) * mat3(MODEL_MATRIX) / max(0.01, dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz));
	VERTEX.y *= (1.0 - occ) * (1.0 - min(0.96, scar.r + 0.65 * scar.g));
	VERTEX *= 1.0 - burn;
	VERTEX.y *= 1.0 - 0.96 * crushed;
	vec2 f = texture(fog_tex, uv).rg;
	vis = mix(mix(0.0, 0.38, f.g), 1.0, smoothstep(0.1, 0.9, f.r));
	icol = COLOR.rgb;
	if (flowers) {
		icol = mix(icol, vec3(0.14, 0.31, 0.045), UV.x);
		icol = mix(icol, vec3(0.98, 0.51, 0.06), UV.y);
	}
	icol *= (1.0 - 0.8 * max(crushed,max(scar.r,burn))) * (1.0 + gust.x * hf * 0.16);
	icol *= mix(vec3(1.0),vec3(1.18,0.58,0.31),smoothstep(0.025,0.26,damage.x));
}

void fragment() {
	vec3 c = icol * mix(base_col, tip_col, hf);
	if (broadleaf) {
		float x = abs(UV.x-0.5)*2.0;
		float ribs = (UV.y-0.11*x+0.025*x*x)*17.0;
		float fade = 1.0-smoothstep(0.23,0.65,fwidth(ribs));
		float veins = smoothstep(0.55,0.98,cos(6.283*ribs))*fade;
		float midrib = 1.0-smoothstep(0.014,0.055+fwidth(x),x);
		c *= 0.79+0.18*veins+0.2*x;
		c = mix(c,c*vec3(1.75,1.42,0.83),midrib*(1.0-0.75*UV.y));
	}
	ALBEDO = c * vis * (1.0-0.17*wetness);
	ROUGHNESS = mix(rough,0.42,wetness*hf);
	SPECULAR = 0.25 * vis;
	BACKLIGHT = c * translucency * vis;
	AO = mix(0.45, 1.0, hf);
	AO_LIGHT_AFFECT = 0.6;
}
