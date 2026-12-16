shader_type spatial;

uniform sampler2D art_surface : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform float art_scale = 1.0;
uniform float art_amount = 0.0;
uniform bool metal = false;
uniform bool cloth = false;
uniform bool linear_colors = false;
uniform bool wheel = false;
varying vec3 local;
varying vec3 facing;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	if (!linear_colors) {
		COLOR.rgb = mix(pow((COLOR.rgb+0.055)/1.055,vec3(2.4)),COLOR.rgb/12.92,lessThan(COLOR.rgb,vec3(0.04045)));
	}
}

void fragment() {
	// Projektion im Modellraum hält Laufspuren auch beim Drehen am Bauteil.
	vec3 n = abs(facing);
	vec2 plane = n.y > max(n.x,n.z) ? local.xz : vec2(n.x > n.z ? local.z : local.x, local.y);
	vec2 p = plane*art_scale;
	vec3 grain = (texture(art_surface,p).rgb-0.5)*art_amount;
	float runs = (texture(art_surface,p*vec2(0.82,0.13)).r-0.5)*art_amount;
	float grime = 1.0-smoothstep(0.0,cloth ? 0.52 : 1.85,local.y + grain.g*5.0 + runs*4.0);
	if (wheel) {
		grime = 0.34*smoothstep(0.24,0.51,length(local.yz)+grain.r);
	}
	float chips = smoothstep(0.024,0.071,grain.r-grain.b+0.5*runs);
	vec3 base = COLOR.rgb*max(0.32,0.84+grain.r*4.6+runs*3.2+0.08*facing.y);
	base = mix(base,metal ? vec3(0.27,0.25,0.21) : COLOR.rgb*1.45,chips*0.66);
	base = mix(base,vec3(0.103,0.067,0.038)*(0.75+grain.g*3.0),grime*0.64);
	float glass = UV.x;
	ALBEDO = mix(base,COLOR.rgb,glass);
	ROUGHNESS = mix(clamp((metal ? 0.55 : 0.85)+grain.g+grime*0.24-chips*0.16,0.3,1.0),0.19,glass);
	METALLIC = metal ? (0.24+0.38*chips)*(1.0-grime)*(1.0-glass) : 0.0;
}
