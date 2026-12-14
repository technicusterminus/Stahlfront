shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color;
uniform int style;
instance uniform float pace = 0.0;

void vertex() {
	float u = UV.x;
	float t = TIME * 6.0 + dot(MODEL_MATRIX[3].xz,vec2(0.17,0.09));
	float phase = 8.0*u - t + 0.6*UV.y;
	float amplitude = 0.105 - 0.05*pace;
	VERTEX.z += u * (amplitude*sin(phase) + 0.025*sin(phase*2.1));
	VERTEX.y -= u*u * (0.20 - 0.17*pace + 0.024*cos(phase));
	if (style == 0) VERTEX.y += (0.5-UV.y)*(-0.22*u);
	if (style == 1) VERTEX.x -= 0.18*u*u*(1.0-abs(2.0*UV.y-1.0));
	if (style == 2) VERTEX.x -= u*u*(0.16*UV.y + 0.05*sin(15.0*UV.y));
	NORMAL = normalize(vec3(-u*8.0*amplitude*cos(phase),0.0,0.86));
}

void fragment() {
	vec2 p = UV-vec2(0.39,0.5);
	float emblem = abs(p.x+abs(p.y)*0.35-0.08);
	if (style == 1) emblem = abs(abs(p.x)*1.9+abs(p.y)-0.25);
	if (style == 2) emblem = abs(abs(p.x+0.18*p.y)-0.086);
	float ink = (1.0-smoothstep(0.035,0.055,emblem))*(1.0-smoothstep(0.25,0.30,abs(p.y)));
	float seam = 1.0-smoothstep(0.022,0.042,abs(abs(p.y)-0.43));
	ALBEDO = mix(dye*0.83,vec3(0.96,0.78,0.45),max(ink,seam*0.75));
	ROUGHNESS = 0.93;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
