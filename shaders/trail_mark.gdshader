shader_type spatial;
// Ketten- und Reifenspuren: dunkle Abdrücke auf dem Boden, die über life Sekunden verblassen.
// INSTANCE_CUSTOM.x = Entstehungszeit (Spielzeit), .y = Art (0 Reifen, 1 Kette), .z = Stärke (Boden: Matsch dunkler).
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

global uniform float world_size;
uniform float now = 0.0;
uniform float life = 22.0;
uniform sampler2D fog_tex : filter_linear, repeat_disable;

varying vec3 wpos;
varying vec3 info;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	info = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	float age = now - info.x;
	float fade = clamp(1.0 - age / life, 0.0, 1.0);
	fade *= fade;
	vec2 fuv = wpos.xz / world_size + 0.5;
	vec2 f = texture(fog_tex, fuv).rg;
	float vis = mix(0.0, 0.55, f.g) + 0.45 * f.r;
	// quer zur Fahrtrichtung weiche Ränder, längs: bei Ketten Querrillen (Greifstege)
	float across = 1.0 - smoothstep(0.32, 0.5, abs(UV.x - 0.5));
	float width = abs(UV.x-0.5);
	float pattern = UV.y*4.0 - (info.y > 0.5 ? 0.16 : 1.05)*width;
	float aa = clamp(fwidth(pattern),0.02,0.48);
	float tread = smoothstep(0.21-aa,0.21+aa,abs(fract(pattern)-0.5));
	float channel = smoothstep(0.025,0.07,width);
	float grooves = mix(0.38+0.62*tread,0.72,smoothstep(0.18,0.46,aa));
	grooves *= info.y > 0.5 ? 1.0 : mix(0.40,1.0,channel);
	float a = across * grooves * fade * 0.42 * info.z;
	ALBEDO = vec3(0.12, 0.1, 0.075) * vis;
	ALPHA = a * step(0.05, vis);
}
