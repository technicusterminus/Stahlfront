shader_type spatial;
render_mode cull_disabled;
// Die drei komplementären Schnitte werden vor der Bewegung im Modellraum berechnet.
uniform sampler2D paint : source_color, hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform vec3 center;
uniform vec3 extent;
uniform float roof;
instance uniform float section = 0.0;
instance uniform float heat = 1.0;
varying vec3 local_point;

void vertex() {
	local_point = (VERTEX - center) / extent;
}

void fragment() {
	vec3 p = local_point;
	float fissure = 0.025*sin(p.z*17.0 + p.y*11.0) + 0.018*sin(p.z*41.0-p.y*35.0) + 0.008*sin(p.y*131.0+p.z*117.0);
	float seam = p.x+0.28*p.z+0.11*p.y+fissure;
	float joint = p.y-roof+0.17*p.x-0.09*p.z+0.017*sin(p.x*33.0+p.z*11.0)+0.008*sin(p.x*153.0-p.z*67.0);
	float sector = joint>0.0 ? 2.0 : (seam>0.0 ? 1.0 : 0.0);
	if (abs(section-sector)>0.25) { discard; }
	float d = min(abs(joint), abs(seam)+max(joint,0.0));
	float edge = 1.0-smoothstep(0.0,0.022,d);
	float grain = fract(sin(dot(floor(p*53.0),vec3(12.9898,78.233,44.37)))*43758.54);
	vec3 base = texture(paint, UV).rgb * tint;
	ALBEDO = mix(base * (0.5+0.16*grain), vec3(0.028,0.022,0.016), edge);
	EMISSION = vec3(1.7,0.25,0.01) * edge * heat * smoothstep(0.36,0.94,grain);
	ROUGHNESS = 0.89;
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.22; }
}
