shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
// Ein Band pro Funke. Die beiden Ränder bleiben senkrecht zur Blickrichtung.
uniform float progress = 0.0;
uniform vec3 hot : source_color;
varying float heat;

void vertex() {
	float seed = fract(float(INSTANCE_ID) * 0.618034);
	float v = fract(seed * 23.47);
	float azimuth = 6.283185 * seed;
	float life = 0.64 + 0.36 * fract(seed * 7.31);
	float age = max(progress - 0.105 * fract(seed * 41.72), 0.0) / life;
	float t = max(age - UV.y * (0.09 + 0.13*v), 0.0);
	vec3 dir = vec3(cos(azimuth),0.0,sin(azimuth));
	float speed = 4.3 + v * 4.5;
	float lift = 3.8 + 6.6*fract(seed * 11.3);
	vec3 p = dir * speed * t * (1.0 - 0.41*t) + vec3(0.0,t*(lift-7.4*t),0.0);
	vec3 tangent = dir * (speed*(1.0-0.82*t)) + vec3(0.0,lift-14.8*t,0.0);
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0,0.0,0.0,1.0)).xyz;
	vec3 side = normalize(cross(eye-p,tangent));
	heat = smoothstep(0.0,0.085,t) * (1.0-smoothstep(0.34,0.99,age)) * (1.0-UV.y);
	VERTEX = p + side * (UV.x-0.5) * (0.014 + 0.068*heat);
}
void fragment() {
	ALBEDO = mix(vec3(1.0,0.11,0.014), hot, heat);
	ALPHA = (1.0-abs(UV.x*2.0-1.0)) * heat;
	EMISSION = ALBEDO * (1.0+heat*3.0);
}
