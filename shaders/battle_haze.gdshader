shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
global uniform float world_size;
global uniform float wetness;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D fog_tex : repeat_disable, filter_linear;
uniform float density = 0.0;
uniform float flare = 0.0;
uniform float phase;
varying vec3 world_pos;

void vertex() {
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	// Auch aus der schrägen Spielkamera bleibt eine flache, räumliche Staubbank.
	vec3 up = mix(vec3(0.0,1.0,0.0), INV_VIEW_MATRIX[1].xyz, 0.64);
	world_pos = MODEL_MATRIX[3].xyz + right*VERTEX.x + up*VERTEX.y;
	VERTEX = world_pos - MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 pos = UV*2.0-1.0;
	float mask = 1.0-smoothstep(0.09,1.0,dot(pos,pos));
	vec2 drift = UV*vec2(0.89,0.32) - TIME*vec2(0.047,-0.018);
	float bank = texture(noise_tex,drift+phase).r;
	float curl = texture(noise_tex,drift*2.35+bank*0.11+vec2(0.0,TIME*0.05)).r;
	float vis = smoothstep(0.25,0.9,texture(fog_tex,world_pos.xz/world_size+0.5).r);
	vec3 tint = mix(vec3(0.18,0.125,0.085),vec3(0.59,0.48,0.33),curl);
	ALBEDO = mix(tint,vec3(0.36,0.41,0.44),wetness) + vec3(0.67,0.22,0.035)*flare*mask*bank;
	ALPHA = vis*mask*density*smoothstep(0.25,0.76,bank*0.55+curl*0.45)*mix(0.52,0.22,wetness);
}
