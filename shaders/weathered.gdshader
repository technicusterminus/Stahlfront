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
	float glass = step(0.99,UV.x);
	vec3 pane = COLOR.rgb;
	if (glass>0.5) {
		vec2 uv = UV-vec2(1.0,0.0);
		vec2 border = min(uv,1.0-uv);
		float edge = min(border.x*2.0,border.y);
		float seal = 1.0-smoothstep(0.024,0.042,edge);
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float fresnel = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.0);
		float sky = smoothstep(-0.04,0.18,ray.y+grain.r);
		float haze = smoothstep(0.31,0.37,ray.y+0.17*ray.x+runs)
			*(1.0-smoothstep(0.38,0.54,ray.y+0.17*ray.x+runs));
		pane = COLOR.rgb*0.29+mix(vec3(0.023,0.028,0.021),vec3(0.064,0.114,0.158),sky);
		pane += vec3(0.55,0.71,0.83)*(0.085*haze+0.29*fresnel)+grain.g*0.27;
		pane = mix(pane,vec3(0.013,0.016,0.018),seal);
		glass *= 1.0-seal;
		base = vec3(0.013,0.016,0.018);
	}
	ALBEDO = mix(base,pane,glass);
	ROUGHNESS = mix(clamp((metal ? 0.55 : 0.85)+grain.g+grime*0.24-chips*0.16,0.3,1.0),0.135+0.65*abs(runs),glass);
	METALLIC = metal ? (0.24+0.38*chips)*(1.0-grime)*(1.0-glass) : 0.0;
}
