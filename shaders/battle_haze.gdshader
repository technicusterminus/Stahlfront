shader_type spatial;
// Rückseite des Volumens zeichnen. Die undurchsichtige Szene begrenzt
// den Strahl auch dann, wenn Soldaten mitten in der Staubbank stehen.
render_mode cull_front, depth_draw_never, depth_test_disabled, unshaded;
global uniform float world_size;
global uniform float wetness;
#include "res://shaders/gust.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D fog_tex : repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float density = 0.0;
uniform float flare = 0.0;
uniform float phase;
uniform vec3 radii;

void fragment() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 ray = mat3(INV_VIEW_MATRIX) * normalize(VERTEX);
	vec3 origin = (CAMERA_POSITION_WORLD-center)/radii;
	vec3 dir = ray/radii;
	float a = dot(dir,dir);
	float b = dot(origin,dir);
	float disc = b*b-a*(dot(origin,origin)-1.0);
	if (disc <= 0.0 || density < 0.005) { discard; }
	float depth = textureLod(depth_tex,SCREEN_UV,0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth = depth*2.0-1.0;
	#endif
	vec4 opaque = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.0-1.0,depth,1.0);
	float limit = length(opaque.xyz)/max(opaque.w,0.00001);
	float entry = max(0.0,(-b-sqrt(disc))/a);
	float exit_t = min(limit,(-b+sqrt(disc))/a);
	if (entry >= exit_t) { discard; }

	// Sechs Proben im Ellipsoid, mit getrennten Schichten für bodennahen
	// Staub und aufsteigende Wirbel. Jede Probe respektiert die Sichtgrenze.
	float stride = (exit_t-entry)/6.0;
	float mass = 0.0;
	float light = 0.0;
	vec2 gust = gust_at(center.xz,TIME,wetness);
	for (int i=0; i<6; i++) {
		vec3 p = origin + dir*(entry+(float(i)+0.5)*stride);
		vec3 world = center + p*radii;
		vec3 drift = world - vec3(0.86,0.48,0.32)*TIME;
		// In Bodennähe bremst die Reibung, an der Oberkante reißt die Böe Wirbel mit.
		drift.xz -= gust*smoothstep(-0.74,0.85,p.y)*2.1;
		float bank = textureLod(noise_tex,drift.xz*0.055+drift.y*0.061+phase,0.0).r;
		float curl = textureLod(noise_tex,drift.xy*0.125+drift.z*0.078+bank*0.18,0.0).r;
		float vis = smoothstep(0.25,0.9,textureLod(fog_tex,world.xz/world_size+0.5,0.0).r);
		float grain = smoothstep(0.28,0.72,bank*0.6+curl*0.4-p.y*0.16);
		float dust = vis*grain*max(0.0,1.0-dot(p,p))*(1.0-0.38*wetness*smoothstep(-0.2,0.7,p.y));
		mass += dust;
		light += dust*clamp(0.46+p.y*0.5+curl*0.34-bank*0.32,0.0,1.0);
	}
	vec3 tint = mix(vec3(0.08,0.058,0.047),vec3(0.61,0.51,0.37),light/max(mass,0.001));
	ALBEDO = mix(tint,vec3(0.25,0.29,0.32),wetness) + vec3(0.48,0.14,0.024)*flare;
	ALPHA = (1.0-exp(-mass*stride*density*0.17))*mix(0.68,0.32,wetness);
}
