shader_type spatial;
instance uniform vec4 skin_color : source_color = vec4(0.6,0.37,0.23,1.0);

void fragment() {
	ALBEDO = COLOR.rgb * mix(skin_color.rgb, vec3(1.0), COLOR.a);
	ROUGHNESS = 0.76;
}
