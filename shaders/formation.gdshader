shader_type spatial;
instance uniform vec4 skin_color : source_color = vec4(0.6,0.37,0.23,1.0);
uniform sampler2D poses : filter_linear, repeat_disable;
instance uniform float row = 0.0;
instance uniform bool weapon_stowed = false;

// Zwischen zwei benachbarten Posen interpoliert der Texturfilter.
mat4 pose(float joint) {
	vec2 pixel = 1.0 / vec2(textureSize(poses,0));
	vec2 uv = vec2(joint*3.0+0.5,row+0.5)*pixel;
	return mat4(textureLod(poses,uv,0.0), textureLod(poses,uv+vec2(pixel.x,0.0),0.0),
		textureLod(poses,uv+vec2(2.0*pixel.x,0.0),0.0),vec4(0.0,0.0,0.0,1.0));
}

void vertex() {
	mat4 m = pose(UV.x);
	if (UV2.x > 0.001) {
		m = m * (1.0-UV2.x) + pose(UV.y)*UV2.x;
	}
	VERTEX = (vec4(VERTEX,1.0)*m).xyz;
	// Nur Gewehrflächen tragen das Merkmal im zweiten UV-Kanal.
	if (weapon_stowed && UV2.y > 0.5) {
		VERTEX = vec3(0.0);
	}
	NORMAL = normalize(NORMAL * mat3(m));
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(skin_color.rgb, vec3(1.0), COLOR.a);
	ROUGHNESS = 0.76;
}
