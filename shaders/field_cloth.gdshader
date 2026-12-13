shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color;
uniform bool awning = false;
uniform float width = 1.0;
varying float crease;

void vertex() {
	float t = TIME * 2.2 + MODEL_MATRIX[3].x * 0.7;
	float u = UV.x;
	float v = UV.y;
	if (awning) {
		float slack = sin(3.141593*u) * sin(3.141593*v);
		crease = sin(29.0*u + 3.0*v + sin(t)) * slack;
		VERTEX.y -= 0.23*slack + 0.04*crease;
	} else {
		float wave = 15.0*u + 2.0*v + sin(t - v*3.0);
		crease = sin(wave);
		VERTEX.z += v * (0.08*crease + 0.14*sin(t - 4.0*v));
		VERTEX.x += v*v*0.08*cos(t);
		NORMAL = normalize(vec3(-v*cos(wave),0.0,1.0));
	}
}

void fragment() {
	vec2 p = vec2((UV.x-0.5)*width, (UV.y-0.35)*2.35);
	vec3 cloth = dye * (0.82 + 0.12 * crease);
	vec3 trim = vec3(0.96,0.57,0.16);
	float edge = abs(UV.x-0.5);
	float braid = smoothstep(0.42,0.43,edge)*(1.0-smoothstep(0.45,0.46,edge));
	if (awning) {
		cloth = mix(vec3(0.24,0.145,0.067), cloth, 0.36 + 0.10*step(0.5,fract(UV.x*6.0)));
		float band = abs(UV.y - 0.885);
		braid = max(braid, step(band,0.049)*step(0.012,band));
	} else {
		float a = atan(p.x,-p.y);
		float star = cos(floor(a/1.256637+0.5)*1.256637-a);
		float notch = cos(mod(abs(a),1.256637)-0.6283185);
		float dist = length(p)*(notch-0.68*star);
		braid = max(braid,1.0-smoothstep(0.038,0.042,dist));
		braid = max(braid,1.0-smoothstep(0.012,0.017,abs(UV.y-0.84-0.09*(1.0-2.0*edge))));
		if (UV.y > 0.995 - 0.18*edge) { discard; }
	}
	ALBEDO = mix(cloth,trim,braid);
	ROUGHNESS = 0.88;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
