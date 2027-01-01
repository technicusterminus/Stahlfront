shader_type spatial;
// Gebrochener Beton und verrußte Profile teilen sich ein Netz.
// Nur in den Fugen unter dem Schutt glimmt es nach.
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
uniform sampler2D art_surface : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform float art_scale = 1.0;
uniform float art_amount = 0.0;
uniform float heat = 0.0;
varying vec3 local;
varying vec3 facing;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	COLOR.rgb = pow(COLOR.rgb,vec3(2.2));
}

void fragment() {
	vec3 n = abs(facing);
	vec2 plane = n.y>max(n.x,n.z) ? local.xz : (n.x>n.z ? local.zy : local.xy);
	vec3 grain = (texture(art_surface,plane*art_scale).rgb-0.5)*art_amount;
	float black = texture(ash,plane*0.34).a;
	float flakes = texture(ash,plane*1.72).a;
	float core = 1.0-smoothstep(0.5,4.0,length(local.xz)+local.y*0.24);
	float ash_cover = clamp(0.13+core*0.59+black*0.29+flakes*0.1+grain.g*1.7,0.0,1.0);
	vec3 raw = COLOR.rgb*(1.15+grain.r*4.4+grain.b*2.7+0.12*facing.y);
	vec3 surface = mix(raw,vec3(0.017,0.014,0.012),ash_cover);
	ALBEDO = surface+max(0.0,grain.g+grain.b-0.048)*0.31;
	ROUGHNESS = clamp(0.82+grain.g*2.0,0.57,1.0);
	float hot = smoothstep(0.77,1.13,flakes*0.53+black*0.65+grain.g*2.0);
	float flicker = 0.88+0.12*sin(TIME*7.0+local.x*7.0+local.z*5.0);
	float embers = 1.0-smoothstep(1.05,1.68,local.y);
	EMISSION = vec3(2.2,0.27,0.014)*heat*core*hot*hot*flicker*embers;
}
