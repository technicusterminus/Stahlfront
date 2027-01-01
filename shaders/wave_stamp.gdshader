shader_type canvas_item;
render_mode unshaded, blend_add;
varying vec4 stamp;

void vertex() {
	stamp = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float age = stamp.g;
	float power = stamp.b;
	float r = length(p);
	float foam;
	float wave;
	if (stamp.r>0.75) {
		// Lokale Druckwelle mit nachfolgendem Tal und fallender Gischt.
		float delta = (r-stamp.a)*1.9/max(0.001,1.0-stamp.a);
		float envelope = exp(-1.6*abs(delta))*(1.0-smoothstep(0.44,1.0,age));
		float core = exp(-r*r*14.0)*(1.0-smoothstep(0.20,0.86,age));
		wave = cos(delta*4.3)*envelope*power*1.8-0.65*core*power;
		foam = power*(envelope+1.8*core);
	} else if (stamp.r>0.25) {
		float turbulence = 1.0-smoothstep(0.15,1.0,r);
		wave = -power*0.19*turbulence;
		foam = power*turbulence;
	} else {
		float falloff = (1.0-smoothstep(0.0,1.0,r))*power;
		wave = falloff*cos(p.x*5.2)*0.68;
		foam = falloff*(1.0-0.62*age);
	}
	COLOR = vec4(foam,max(0.0,wave),max(0.0,-wave),1.0);
}
