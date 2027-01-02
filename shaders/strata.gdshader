shader_type spatial;
global uniform float world_size;
global uniform float wetness;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D bed : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform sampler2D scars : filter_linear, repeat_disable;
uniform vec2 cut;
uniform vec3 chalk;
uniform float snow_y;
uniform float moss_amount;
varying vec3 pos;
varying vec3 face;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	// Let outcrops settle with the crater floor.
	if (pos.y > -0.6) {
		float drop = dot(textureLod(scars,pos.xz/world_size+0.5,0.0).rg,cut);
		pos.y = max(-0.6,pos.y+drop);
	}
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.0);
}

void fragment() {
	vec3 n = normalize(face);
	vec3 w = pow(abs(n),vec3(4.0));
	w /= max(dot(w,vec3(1.0)),0.001);
	vec3 p = pos * vec3(0.29,0.32,0.29);
	p.y += p.x*0.058+p.z*0.096;
	float v = dot(w,vec3(texture(bed,p.zy).r,texture(bed,p.xz).r,texture(bed,p.xy).r));
	float chips = texture(bed,p.xz*4.9+p.y*0.65).r;
	float band = sin(p.y*27.0 + chips*2.1 + v*3.1);
	float joint = smoothstep(0.74,0.99,band);
	float granite = dot(w,vec3(texture(stone,p.zy).g,texture(stone,p.xz).g,texture(stone,p.xy).g));
	float split = 1.0-smoothstep(0.008,0.063,abs(chips-0.50+0.16*(v-0.5)));
	vec3 col = chalk * (0.17+v*0.79+chips*0.39+granite*0.78) * (1.0-0.21*joint-0.24*split);
	col *= mix(vec3(0.66,0.72,0.81),vec3(1.23,1.09,0.94),smoothstep(0.27,0.76,v));
	col = mix(col,col*vec3(0.95,0.98,1.01),smoothstep(0.4,1.6,pos.y));
	float top = smoothstep(0.15,0.98,n.y);
	float moss = moss_amount*top*smoothstep(0.44,0.67,chips*0.55+v*0.45);
	col = mix(col,vec3(0.086,0.118,0.039)*(0.55+chips),moss);
	col *= 0.69+top*0.26+smoothstep(-0.3,1.4,pos.y)*0.13;
	float tide = 1.0-smoothstep(-0.5,0.16,pos.y+chips*0.21);
	float damp = max(tide,wetness*0.72);
	col *= mix(vec3(1.0),vec3(0.39,0.47,0.49),damp);
	col = mix(col,vec3(0.84,0.88,0.91),top*smoothstep(snow_y,snow_y+1.6,pos.y+v));
	vec2 f = texture(fog_tex,pos.xz/world_size+0.5).rg;
	float vis = mix(0.38*f.g,1.0,smoothstep(0.15,0.85,f.r));
	vec2 a = texture(grain,p.zy).xy-0.5;
	vec2 b = texture(grain,p.xz).xy-0.5;
	vec2 c = texture(grain,p.xy).xy-0.5;
	vec3 bump = vec3(b.x*w.y+c.x*w.z,a.y*w.x+c.y*w.z,a.x*w.x+b.y*w.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n+0.93*bump),0.0)).xyz);
	ALBEDO = col*vis;
	ROUGHNESS = mix(0.89,0.32,damp);
	SPECULAR = 0.32*vis;
}
