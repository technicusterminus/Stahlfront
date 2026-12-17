shader_type spatial;
// Hand off the same instance data to the eyes, brows and mouth.
instance uniform vec4 expression : instance_index(3) = vec4(0.0);
instance uniform vec4 lid_tone : source_color,instance_index(0) = vec4(0.5,0.36,0.27,1.0);
uniform vec4 local_x;
uniform vec4 local_y;
uniform vec3 forward_axis;
uniform float half_width;
uniform bool brow;
uniform bool red;
varying vec2 lip;

void vertex() {
	vec4 p = vec4(VERTEX,1.0);
	float x = dot(local_x,p);
	float y = dot(local_y,p);
	float effort = expression.x;
	float focus = expression.y;
	float pain = expression.z;
	vec3 delta = vec3(0.0);
	if (brow) {
		// The nostrils share the brow material.
		if (y>1.69) {
			float outer = smoothstep(0.014,0.062,abs(x));
			float lift = mix(-0.007,0.0015,outer)*focus + mix(0.006,-0.004,outer)*pain;
			delta.y = lift+0.002*effort+0.001*sign(x)*expression.w;
			delta.x = -sign(x)*0.002*focus*(1.0-outer);
			delta.z = 0.001+0.36*abs(lift);
		}
	} else {
		float t = clamp(x/half_width,-1.0,1.0);
		float seam = 1.63+(red?0.0004:0.0017)*t*t-0.0005*cos(6.283185*t);
		float v = y-seam;
		float arch = max(0.0,1.0-t*t);
		float opening = (0.0035*effort+0.006*pain)*(1.0-0.82*focus);
		float split = smoothstep(-0.0011,0.0011,v);
		delta.y = arch*(opening*(split-0.84)-v*0.22*focus)
			-t*t*(0.001+0.0016*focus+0.003*pain)+0.0008*t*expression.w;
		delta.x = t*(0.001*focus-0.002*effort+0.0015*pain);
		delta.z = 0.0008+arch*(0.0016+0.0007*effort);
		lip = vec2(t,v);
	}
	VERTEX += local_x.xyz*delta.x+local_y.xyz*delta.y+forward_axis*delta.z;
}

void fragment() {
	if (brow) {
		ALBEDO = vec3(0.039,0.023,0.017)*COLOR.rgb;
		ROUGHNESS = 0.86;
	} else {
		float t = lip.x;
		float v = lip.y;
		float lower = 1.0-smoothstep(-0.0007,0.0007,v);
		float split = smoothstep(0.00008,0.00065,abs(v));
		float groove = sin(164.0*t+sin(83.0*t)+v*270.0);
		float edge = smoothstep(0.64,1.0,abs(t));
		vec3 skin = lid_tone.rgb;
		vec3 rose = mix(skin*vec3(0.95,0.70,0.79),vec3(0.30,0.15,0.135),0.23);
		rose *= 0.72+lower*0.23+0.043*groove;
		float rim = smoothstep(0.003,0.0055,abs(v)/max(0.1,1.0-t*t));
		vec3 pigment = mix(vec3(0.045,0.014,0.015),rose,split);
		ALBEDO = mix(pigment,skin*0.76,max(0.72*rim,edge));
		ROUGHNESS = 0.78-0.24*lower*split+0.035*groove;
		SPECULAR = 0.22;
	}
}
