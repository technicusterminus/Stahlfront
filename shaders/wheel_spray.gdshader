shader_type spatial;
render_mode cull_disabled, depth_draw_never;

varying float life;
varying float seed;
varying float power;

void vertex() {
	float t = INSTANCE_CUSTOM.x;
	power = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z*28.0;
	life = t/max(0.01,power*0.72);
	float fan = UV.x*2.0-1.0;
	float crest = 0.79+0.15*sin(seed+fan*9.0)+0.085*sin(seed+fan*22.0);
	float age = t*(0.15+0.85*UV.y);
	float launch = age*power;
	VERTEX.x = (2.1+0.26*fan+0.39*crest)*launch;
	VERTEX.z = fan*(0.13+launch*1.35)+launch*0.36;
	VERTEX.y = (4.05-0.72*fan*fan)*crest*launch-4.905*age*age;
	NORMAL = normalize(vec3(-1.0,0.45+age*3.0,0.3*fan));
}

void fragment() {
	float lace = sin(57.0*UV.x+seed+8.0*UV.y)*sin(UV.y*20.0+seed)
		+0.54*sin(135.0*UV.x+9.0*UV.y+seed);
	float foam = smoothstep(0.42,1.12,UV.y+0.25*lace);
	float mask = (1.0-smoothstep(0.66,1.0,abs(2.0*UV.x-1.0)))*smoothstep(0.0,0.22,UV.y);
	mask *= 1.0-smoothstep(0.72,1.13,UV.y+0.20*lace+0.13*life);
	ALBEDO = mix(vec3(0.105,0.084,0.057),vec3(0.63,0.70,0.72),foam);
	EMISSION = vec3(0.10,0.135,0.16)*foam;
	ROUGHNESS = 0.13+0.16*foam;
	SPECULAR = 0.82;
	ALPHA = mask*(1.0-smoothstep(0.29,1.0,life))*min(1.0,power)*(0.62+0.36*foam);
}
