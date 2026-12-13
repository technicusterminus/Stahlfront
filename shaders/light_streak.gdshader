shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
global uniform float world_size;
uniform sampler2D fog_tex : repeat_disable, filter_linear;
uniform vec3 tint : source_color;
instance uniform float progress = 0.0;
varying vec2 map_uv;

void vertex() {
	// Die Y-Achse läuft vom Start zum Ziel, die schmale Seite blickt zur Kamera.
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 side = cross(normalize(along),INV_VIEW_MATRIX[3].xyz-MODEL_MATRIX[3].xyz);
	side = dot(side,side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	vec3 p = MODEL_MATRIX[3].xyz + VERTEX.y * along + VERTEX.x * side * 0.39;
	map_uv = p.xz/world_size+0.5;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.0);
}

void fragment() {
	float behind = (progress * 1.36 + 0.06) - (1.0-UV.y);
	float tail = smoothstep(-0.035,0.0,behind)*(1.0-smoothstep(0.0,0.42,behind));
	float x = abs(UV.x-0.5)*2.0;
	float core = 1.0-smoothstep(0.02,0.24,x);
	float glow = 1.0-smoothstep(0.0,1.0,x);
	float vis = smoothstep(0.12,0.9,texture(fog_tex,map_uv).r);
	ALBEDO = (tint * (0.43*glow + 2.6*core) + vec3(0.92)*core*tail) * tail * vis;
	ALPHA = 1.0;
}
