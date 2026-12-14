shader_type canvas_item;
render_mode unshaded;
uniform vec4 mouth;
uniform vec4 brows;
uniform vec3 expression;
uniform float speech;
uniform bool open_smile;

float falloff(vec2 p) {
	return exp(-dot(p,p));
}

float brow_shift(vec2 p, float side, float scale) {
	vec2 local = p / (vec2(23.0,12.0)*scale);
	return falloff(local)*(expression.x+side*local.x*expression.y*2.1+0.22*speech);
}

void fragment() {
	vec2 p = UV*512.0;
	float size = mouth.z/25.0;
	vec2 q = (p-mouth.xy)/size;
	q.y -= mouth.w*q.x;
	vec2 source = p;
	source.y += 6.5*size*(brow_shift(p-brows.xy,1.0,size)+brow_shift(p-brows.zw,-1.0,size));
	// Mundwinkel und Wangen folgen der Mimik, der Kiefer der Sprachlautstärke.
	float corners = falloff(vec2((abs(q.x)-23.0)/15.0,q.y/16.0));
	q.y += corners*expression.z*6.5;
	source.y += size*corners*expression.z*6.5;
	float lower = smoothstep(-7.0,8.0,q.y);
	float jaw = speech*falloff((q-vec2(0.0,13.0))/vec2(35.0,34.0));
	source.y -= size*jaw*mix(-2.0,12.0,lower)*(open_smile ? 0.32 : 1.0);
	source.x += size*jaw*q.x*0.09;
	if (open_smile) {
		// Bereits gezeichnete Zähne und Mundhöhle beibehalten.
		source.y += size*falloff(q/vec2(24.0,14.0))*q.y*(1.0-speech)*1.65;
	}
	vec4 ink = texture(TEXTURE,source/512.0);
	if (!open_smile) {
		float width = q.x/(21.0-4.0*speech);
		float arch = max(0.0,1.0-width*width);
		float gap = 13.0*speech*arch;
		float lip = q.y+2.0*speech*arch;
		float inside = smoothstep(0.0,2.0,min(lip,gap-lip));
		vec3 cavity = mix(vec3(0.09,0.034,0.039),vec3(0.35,0.13,0.12),smoothstep(5.0,13.0,lip));
		float teeth = (1.0-smoothstep(1.5,4.5,lip))*smoothstep(4.0,10.0,gap);
		ink.rgb = mix(ink.rgb,mix(cavity,vec3(0.55,0.45,0.39),teeth),inside);
	}
	COLOR = ink;
}
