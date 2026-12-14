shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform float world_size;
uniform sampler2D fog_tex : repeat_disable, filter_linear;
uniform float clock;
varying float age;
varying float kind;
varying float phase;
varying vec2 map_uv;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	kind = INSTANCE_CUSTOM.y;
	phase = INSTANCE_CUSTOM.w;
	float duration = kind > 2.5 ? clamp(length(MODEL_MATRIX[1].xyz)*0.007,0.09,0.16) : (kind > 1.5 ? 0.85 : 0.56);
	age = max(0.0,clock-INSTANCE_CUSTOM.x)/duration;
	if (age >= 1.0) {
		POSITION = vec4(0.0,0.0,2.0,1.0);
	} else {
		if (kind > 2.5) {
			vec3 axis = MODEL_MATRIX[1].xyz;
			vec3 side = cross(axis,INV_VIEW_MATRIX[3].xyz-p);
			if (dot(side,side) > 0.0001) side = normalize(side);
			p += axis*VERTEX.y + side*VERTEX.x*0.34;
		} else {
			float extent = INSTANCE_CUSTOM.z * (0.84 + age * 1.6);
			p += vec3(0.42,0.68,0.16)*age;
			if (kind > 1.5) p.y += 2.6*age*(1.0-age);
			p += (INV_VIEW_MATRIX[0].xyz*VERTEX.x + INV_VIEW_MATRIX[1].xyz*VERTEX.y)*extent;
		}
		map_uv = p.xz/world_size+0.5;
		POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.0);
	}
}

void fragment() {
	float vis = smoothstep(0.15,0.89,texture(fog_tex,map_uv).r);
	vec2 q = UV*2.0-1.0;
	if (kind > 2.5) {
		float behind = age*1.36 + 0.1 - (1.0-UV.y);
		float tail = smoothstep(-0.045,0.0,behind)*(1.0-smoothstep(0.0,0.46,behind));
		float core = 1.0-smoothstep(0.04,0.32,abs(q.x));
		ALBEDO = COLOR.rgb*2.75+vec3(0.85*core);
		ALPHA = tail*vis*(0.15*(1.0-abs(q.x))+0.85*core);
	} else {
		float radius = length(q);
		float cloud = 1.0-smoothstep(0.18,1.0,radius+0.07*sin(phase+q.x*9.0)*cos(q.y*11.0));
		float heat = (1.0-smoothstep(0.0,0.22,age))*(1.0-smoothstep(0.04,0.68,radius));
		if (kind > 1.5) heat = 0.0;
		ALBEDO = mix(vec3(0.34,0.27,0.19),COLOR.rgb*3.5,heat);
		ALPHA = vis * max(heat,cloud*(1.0-age)*(kind > 1.5 ? 0.64 : 0.36));
	}
}
