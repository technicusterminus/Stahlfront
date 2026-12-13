shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec3 hue : source_color;
uniform float elapsed;
uniform float energy;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	float latitude = asin(clamp(local.y, 0.0, 1.0));
	float meridian = atan(local.z, local.x);
	float ribs = pow(abs(cos(meridian * 6.0)), 95.0);
	float wave = pow(0.5 + 0.5 * cos(14.0 * latitude - elapsed * 2.8), 9.0);
	float film = 0.035 + 0.58 * rim + 0.18 * ribs + 0.19 * wave;
	ALBEDO = mix(hue, vec3(1.0), 0.28 * wave);
	ALPHA = energy * film;
}
