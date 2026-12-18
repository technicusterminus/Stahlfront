shader_type spatial;
global uniform float world_size;
// Felsen: Koernung, Flechten, Moos auf der Oberseite, Nebel des Krieges.

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_tex : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wpos;
varying vec3 wnrm;
varying vec3 icol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	icol = COLOR.rgb;
}

float tri(sampler2D tex, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(tex, p.zy).g * w.x + texture(tex, p.xz).g * w.y + texture(tex, p.xy).g * w.z;
}

void fragment() {
	vec2 f = texture(fog_tex, wpos.xz / world_size + 0.5).rg;
	float vis = mix(mix(0.0, 0.38, f.g), 1.0, smoothstep(0.1, 0.9, f.r));
	float g1 = tri(noise_tex, wpos * 0.35, wnrm);
	float g2 = tri(noise_tex, wpos * 2.2, wnrm);
	// Gestein: grobe Schichten und feines Korn aus derselben Textur
	float coarse = tri(stone_tex, wpos * vec3(0.17, 0.23, 0.17), wnrm);
	float fine = tri(stone_tex, wpos.zxy * 0.55 + 0.37, wnrm.zxy);
	vec3 col = icol * (0.75 + 0.5 * g1) * (0.12 + coarse * 1.15 + fine * 0.45) * vec3(0.80, 0.80, 0.82);
	// Adern und Flechten
	float vein = 1.0-smoothstep(0.002,0.022,abs(g1-0.5));
	col = mix(col, col * 0.62, vein);
	float lichen = smoothstep(0.60, 0.74, g2 + (fine - 0.45) * 0.35) * 0.22;
	col = mix(col, vec3(0.55, 0.55, 0.42), lichen);
	// Moos oben
	float moss = smoothstep(0.52, 0.86, wnrm.y) * smoothstep(0.42, 0.66, g1 + 0.3 * (g2 - 0.5) + (0.5 - coarse) * 0.5);
	float strata = sin(wpos.y*13.0 + g1*5.0 + dot(wpos.xz,vec2(1.3,0.7)));
	col *= 1.0+0.115*strata*(1.0-abs(wnrm.y));
	col = mix(col, vec3(0.105, 0.155, 0.057) * (0.52 + 0.9 * g2), moss);
	ALBEDO = col * vis;
	ROUGHNESS = 0.9 - moss * 0.05;
	SPECULAR = 0.3 * vis;
	// Relief aus der Gesteinshöhe, im Sichtraum abgeleitet
	float relief = (coarse * 0.055 + fine * 0.007 - vein * 0.012) * (1.0 - moss * 0.7);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r = cross(dy, NORMAL);
	vec3 s = cross(NORMAL, dx);
	float det = dot(dx, r);
	NORMAL = normalize(NORMAL - (r * dFdx(relief) + s * dFdy(relief)) * sign(det) / max(abs(det), 0.00001));
}
