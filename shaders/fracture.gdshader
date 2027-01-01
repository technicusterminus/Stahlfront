shader_type spatial;
render_mode cull_disabled;
// Die Schnitte werden im unversehrten Gebäude ausgewertet. Das Gebäude
// kann gedreht sein und das importierte Netz einen eigenen Ursprung haben.
uniform sampler2D paint : source_color, hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform mat4 to_building;
uniform vec3 front;
uniform float roof;
uniform bool vertex_paint = false;
instance uniform float section = 0.0;
instance uniform float heat = 1.0;
varying vec3 local_point;

void vertex() {
	vec3 original = (to_building * vec4(VERTEX,1.0)).xyz;
	local_point = vec3(dot(original,vec3(front.z,0.0,-front.x)),original.y,dot(original,front));
}

void fragment() {
	vec3 p = local_point;
	float fissure = 0.09*sin(dot(p,vec3(3.0,5.1,4.0))) + 0.045*sin(p.z*18.0-p.y*13.0) + 0.018*sin(p.y*35.0+p.z*38.0);
	float seam = p.x+0.12*p.z+fissure;
	float gable = p.y-roof+0.11*p.x-0.06*p.z+0.073*sin(p.x*7.0+p.z*3.0)+0.029*sin(p.x*31.0-p.z*17.0);
	float wall = abs(p.z)-abs(p.x)+fissure;
	float sector = gable>0.0 ? (seam>0.0 ? 4.0 : 5.0) :
		(wall>0.0 ? (p.z>0.0 ? 0.0 : 1.0) : (p.x>0.0 ? 2.0 : 3.0));
	if (abs(section-sector)>0.25 || p.y<0.03) { discard; }
	float d = min(abs(gable),gable>0.0 ? abs(seam) : abs(wall));
	float edge = 1.0-smoothstep(0.0,0.09,d);
	float grain = fract(sin(dot(floor(p*16.0),vec3(12.9898,78.233,44.37)))*43758.54);
	vec3 base = vertex_paint ? pow(COLOR.rgb,vec3(2.2)) : texture(paint, UV).rgb * tint;
	ALBEDO = mix(base * (0.32+0.44*heat+0.12*grain), vec3(0.028,0.022,0.016), edge);
	EMISSION = vec3(1.7,0.25,0.01) * edge * heat * smoothstep(0.36,0.94,grain);
	ROUGHNESS = 0.89;
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.22; }
}
