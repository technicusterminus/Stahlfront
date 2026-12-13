shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float age;
uniform bool steam;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	float edge = 1.0 - smoothstep(0.68, 1.0, max(abs(p.x), abs(p.y)));
	if (steam) {
		float drift = (0.18 + 0.1 * sin(age * 1.1 + p.y * 4.0)) * (1.0 - p.y);
		p.x = (p.x - drift) / max(0.14, 0.72 - p.y * 0.65);
	}
	float ripple = sin(p.x * 8.0 - age * 0.8) * sin(p.y * 4.0 + age * 0.5);
	float mist = 1.0 - smoothstep(0.0, 0.98, length(p) + 0.11 * ripple);
	ALBEDO = vec3(0.56, 0.68, 0.72);
	float density = steam ? 0.5 + 0.13 * sin(p.y * 9.0 + age * 5.0) : 0.45;
	ALPHA = edge * mist * density * smoothstep(0.0, 2.0, age) * (1.0 - smoothstep(13.0, 21.0, age));
}
