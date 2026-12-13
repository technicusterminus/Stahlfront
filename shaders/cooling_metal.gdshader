shader_type spatial;
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
uniform float heat = 1.0;
varying vec3 p;
varying vec3 n;
void vertex(){
	p = VERTEX;
	n = NORMAL;
}
void fragment(){
	vec3 weights = pow(abs(n),vec3(4.0));
	weights /= max(0.001,dot(weights,vec3(1.0)));
	vec3 deposit = vec3(texture(ash,p.yz*0.58).a,texture(ash,p.xz*0.58).a,texture(ash,p.xy*0.58).a);
	float soot = dot(deposit,weights);
	float speck = texture(ash,(p.xz+p.y*0.41)*2.73).a;
	float burn = smoothstep(0.76,1.0,soot+0.06*speck)*heat;
	ALBEDO = mix(vec3(0.071,0.065,0.059),vec3(0.009,0.008,0.008),soot);
	ROUGHNESS = 0.65+0.3*soot;
	METALLIC = 0.32;
	EMISSION = vec3(1.44,0.16,0.012)*burn*burn*(0.025+speck*speck);
}
