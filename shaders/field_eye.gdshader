shader_type spatial;
// Nur auf der Augenfläche der Nahfigur. Die Fernformation behält ihr Sammelnetz.
uniform vec4 local_x;
uniform vec4 local_y;
uniform vec3 iris : source_color;
uniform vec3 orbit;
instance uniform vec4 lid_tone : source_color = vec4(0.5,0.36,0.27,1.0);
instance uniform float look_phase = 0.0;
instance uniform float pose_time = -1.0;
instance uniform vec4 expression : instance_index(3) = vec4(0.0);
varying vec2 eye;
varying vec3 glance;

void vertex() {
	vec4 p = vec4(VERTEX,1.0);
	float x = dot(local_x,p);
	float side = sign(x);
	float u = abs(x)-orbit.x;
	eye = vec2(side*u, dot(local_y,p)-1.697-orbit.y*u/0.016);
	float t = pose_time<0.0 ? TIME+look_phase : pose_time;
	float cycle = mod(t,8.6);
	float blink = min(abs(cycle-1.8),abs(cycle-6.82));
	float close = 1.0-smoothstep(0.018,0.108,blink);
	float gaze = smoothstep(0.62,0.71,cycle)-smoothstep(1.76,1.86,cycle)
		-0.78*(smoothstep(4.1,4.2,cycle)-smoothstep(5.49,5.6,cycle));
	float focus = expression.y;
	float wince = expression.z;
	glance = vec3(gaze*0.003*(1.0-focus),0.00065+0.0006*sin(t*2.19),
		max(close,clamp(0.18*focus+0.89*wince,0.0,1.0)));
}

void fragment() {
	vec2 d = eye-glance.xy;
	float r = length(d);
	float aa = clamp(fwidth(r)*0.65,0.00017,0.002);
	float arch = pow(max(0.01,1.0-eye.x*eye.x/0.000256),0.8)*orbit.z;
	float h = eye.y/max(arch,0.001);
	vec3 sclera = vec3(0.34,0.30,0.27)*(0.65+0.35*arch);
	vec3 ring = iris*(0.72+0.4*smoothstep(0.001,0.005,r)-0.3*d.y/0.006);
	ring *= 1.0-0.75*smoothstep(0.0043,0.0058,r);
	ring = mix(vec3(0.006,0.004,0.003),ring,smoothstep(0.0026-aa,0.0026+aa,r));
	vec3 color = mix(ring,sclera,smoothstep(0.0057-aa,0.0057+aa,r));
	color *= 1.0-0.66*smoothstep(0.001,0.006,h);
	color += vec3(0.58)*(1.0-smoothstep(0.00018,0.00083,length(d-vec2(-0.0016,0.0017))));
	float edge = h-mix(0.0058,-0.0058,glance.z);
	float lid = smoothstep(-aa,aa,edge);
	vec3 skin = lid_tone.rgb*(0.59+0.28*smoothstep(0.0,0.007,edge));
	ALBEDO = mix(color,skin,lid)*(1.0-0.77*(1.0-smoothstep(0.00025,0.0011+aa,abs(edge))));
	ROUGHNESS = mix(0.49,0.82,lid);
	SPECULAR = 0.21;
}
