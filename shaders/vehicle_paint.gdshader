shader_type spatial;
uniform sampler2D paint : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal,filter_linear_mipmap;
uniform sampler2D finish : hint_default_white,filter_linear_mipmap;
uniform sampler2D art_surface : repeat_enable,filter_linear_mipmap;
uniform float art_amount = 0.0;
uniform float art_scale = 1.0;
uniform vec4 tint : source_color;
uniform float gloss;
varying vec3 p;
varying vec3 face;

void vertex(){
	p = VERTEX;
	face = NORMAL;
}

void fragment(){
	vec3 n = abs(face);
	vec2 plane = n.y>max(n.x,n.z) ? p.xz : vec2(n.x>n.z ? p.z : p.x,p.y);
	float near_view = 1.0-smoothstep(0.025,0.13,length(fwidth(plane)));
	vec3 grain = (texture(art_surface,plane*art_scale).rgb-0.5)*art_amount*near_view;
	float runs = (texture(art_surface,plane*vec2(2.8,0.29)).r-0.5)*art_amount*near_view;
	vec3 coat = texture(paint,UV).rgb*tint.rgb;
	float scour = smoothstep(0.025,0.082,grain.r-grain.b+runs*0.62);
	float dust = clamp(0.13+grain.g+0.11*face.y+0.7*runs,0.0,0.42);
	coat *= max(0.53,0.94+grain.r*3.0+runs*2.3);
	coat = mix(coat,vec3(0.22,0.21,0.18),scour*0.52);
	ALBEDO = mix(coat,vec3(0.15,0.105,0.075),dust);
	METALLIC = mix(0.16,0.53,scour)*(1.0-dust);
	ROUGHNESS = clamp(gloss*texture(finish,UV).r+grain.g+dust*0.45,0.43,0.97);
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = 0.86;
}
