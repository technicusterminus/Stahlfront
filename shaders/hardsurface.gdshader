shader_type spatial;
// Hard-Surface-Material fuer Einheiten und Gebaeude: triplanar im Objektraum,
// Tarnmuster, Blechfugen, Nieten, Rost, Schmutz, Koernung, Mikro-Normalen.

uniform sampler2D camo : source_color, repeat_enable, filter_nearest_mipmap;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D art_surface : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float art_scale = 1.0;
uniform float art_amount = 0.0;
uniform bool use_camo = true;
uniform float camo_weight : hint_range(0.0, 1.0) = 1.0;
uniform vec3 base_col : source_color = vec3(0.5);
uniform float camo_scale = 0.12;
uniform bool panel_lines = true;
uniform float panel_scale = 1.2;
uniform float panel_width = 0.03;
uniform float rivet = 0.0;
uniform float rust = 0.2;
uniform vec3 rust_col : source_color = vec3(0.32, 0.16, 0.07);
uniform float dirt = 0.4;
uniform float grain = 0.18;
uniform float metallic_v = 0.4;
uniform float rough_v = 0.5;
uniform float normal_depth = 0.8;
uniform float detail_scale = 1.6;
uniform float coating_wear : hint_range(0.0, 1.0) = 0.0;
uniform bool cloth = false;

varying vec3 opos;
varying vec3 onrm;

vec3 triw(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z + 1e-5);
}
vec4 tri_c(vec3 p, vec3 n, float s) {
	vec3 w = triw(n);
	return texture(camo, p.zy * s) * w.x + texture(camo, p.xz * s) * w.y + texture(camo, p.xy * s) * w.z;
}
vec4 tri_g(vec3 p, vec3 n, float s) {
	vec3 w = triw(n);
	return texture(grime, p.zy * s) * w.x + texture(grime, p.xz * s) * w.y + texture(grime, p.xy * s) * w.z;
}
vec4 tri_n(vec3 p, vec3 n, float s) {
	vec3 w = triw(n);
	return texture(detail_n, p.zy * s) * w.x + texture(detail_n, p.xz * s) * w.y + texture(detail_n, p.xy * s) * w.z;
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 an = abs(n);
	vec3 col = use_camo ? mix(base_col, tri_c(opos, n, camo_scale).rgb, camo_weight) : base_col;

	float g = tri_g(opos, n, 0.35).r;           // grobe Flecken
	float g2 = tri_g(opos * 3.7, n, 1.0).r;     // Koernung
	float g3 = tri_g(opos * vec3(9.0, 1.2, 9.0), n, 1.0).r; // Schlieren nach unten

	float line = 0.0;
	float near_line = 0.0;
	float rv = 0.0;
	if (panel_lines) {
		// Schmale Details weich ausblenden, sobald sie kleiner als ein Pixel werden.
		vec3 c = abs(fract(opos * panel_scale + 0.5) - 0.5) / panel_scale;
		vec3 coverage = 1.0 - smoothstep(vec3(panel_width), vec3(panel_width * 3.0), fwidth(opos));
		vec3 seam = (1.0 - smoothstep(vec3(panel_width * 0.35), vec3(panel_width), c)) * (1.0 - an) * coverage;
		line = max(seam.x, max(seam.y, seam.z));
		vec3 near_seam = (1.0 - smoothstep(vec3(panel_width * 2.0), vec3(panel_width * 5.0), c)) * (1.0 - an) * coverage;
		near_line = max(near_seam.x, max(near_seam.y, near_seam.z));
		vec3 q = fract(opos * panel_scale * 7.0) - 0.5;
		q -= dot(q, n) * n;
		rv = rivet * near_line * (1.0 - line) * (1.0 - smoothstep(0.12, 0.2, length(q)));
	}

	// Rost: fleckig, entlang der Fugen und als Laufspuren
	float rmask = smoothstep(1.0 - max(rust,0.001), 1.0, g * 0.7 + g2 * 0.3 + near_line * 0.25 + (g3 - 0.5) * 0.3);
	rmask *= clamp(rust * 3.0, 0.0, 1.0);
	// Schmutz: unten mehr, fleckig
	float low = clamp((1.0 - opos.y) / 1.2, 0.0, 1.0);
	float dmask = clamp(low * dirt * (0.6 + g) + (g3 - 0.6) * dirt * 0.8, 0.0, 0.9);
	float exposed = 0.0;
	float finish_variation = 0.0;
	if (coating_wear > 0.0) {
		float footprint = length(fwidth(opos));
		float visible_detail = 1.0 - smoothstep(0.021, 0.094, footprint);
		if (visible_detail > 0.0) {
			// Kleine Abplatzer folgen groben Verschleißzonen. Laufspuren sind vertikal gestreckt.
			float flakes = tri_g(opos, n, 37.0).r;
			float runnels = tri_g(opos * vec3(28.0, 2.8, 28.0), n, 1.0).r;
			float wear_zone = smoothstep(0.43, 0.69, g2 + near_line * 0.15);
			exposed = smoothstep(0.59, 0.75, flakes) * wear_zone * visible_detail * coating_wear;
			finish_variation = (runnels - 0.48) * visible_detail * coating_wear;
			dmask = clamp(dmask + max(finish_variation, 0.0) * low * 0.21, 0.0, 0.9);
		}
	}

	col *= 1.0 + (g2 - 0.5) * grain * 2.0;
	col = mix(col, rust_col * (0.7 + 0.6 * g2), rmask);
	col = mix(col, vec3(0.15, 0.12, 0.085) * (0.8 + 0.4 * g), dmask);
	col *= 1.0 - line * 0.6;
	col = mix(col, col * 1.35 + 0.04, rv);
	col = mix(col, vec3(0.28, 0.30, 0.30), exposed * 0.59);
	vec3 art_signal = vec3(0.0);
	if (art_amount > 0.0) {
		vec3 p = opos * art_scale;
		vec3 w = triw(n);
		vec3 sample_rgh = texture(art_surface, p.zy).rgb * w.x +
			texture(art_surface, p.xz).rgb * w.y + texture(art_surface, p.xy).rgb * w.z;
		float visibility = 1.0 - smoothstep(0.055, 0.26, length(fwidth(p)));
		art_signal = (sample_rgh - 0.5) * visibility * art_amount;
		col *= 1.0 + art_signal.r * 1.65;
	}

	float relief = 0.0;
	if (cloth) {
		// Querfalten an Knien und Taille laufen mit zunehmender Entfernung weich aus.
		float fold_zone = min(min(abs(opos.y-0.51),abs(opos.y-0.99)),abs(opos.y-1.18)+0.04);
		float fade = (1.0-smoothstep(0.035,0.20,fold_zone))*(1.0-smoothstep(0.009,0.04,fwidth(opos.y)));
		relief = sin(opos.y*111.0+opos.x*13.0+g2*4.0)*fade;
		float weave = sin(400.0*(opos.x+opos.z))*sin(380.0*opos.y);
		float close = 1.0-smoothstep(0.003,0.012,length(fwidth(opos)));
		col *= 1.0+0.21*relief+close*(0.095*weave+art_signal.r*1.8);
		float scuff = smoothstep(0.46,0.73,g2+0.27*art_signal.g)*smoothstep(0.15,0.7,abs(n.z));
		col = mix(col,vec3(0.21,0.165,0.105),0.25*scuff*(1.0-smoothstep(0.32,0.72,opos.y)));
		col = mix(col,vec3(0.17,0.125,0.082),0.34*(1.0-smoothstep(0.09,0.39,opos.y+0.10*g2)));
	} else {
		float lip = near_line*(1.0-line)*smoothstep(0.34,0.72,g2);
		col *= 1.0 + lip*0.22;
		relief = lip-line;
	}
	// Gedämpftes Streulicht unter den Überhängen, Staub an der Unterkante.
	float foot = 1.0-smoothstep(0.02,0.83,opos.y+0.12*(g-0.5));
	col *= (1.0-0.22*foot)*(0.94+0.06*n.y);
	ALBEDO = col;
	METALLIC = mix(metallic_v, 0.68, exposed) * (1.0 - rmask) * (1.0 - dmask * 0.7);
	ROUGHNESS = clamp(rough_v + (g2 - 0.5) * 0.25 + rmask * 0.35 + dmask * 0.3 + line * 0.15 - rv * 0.2 + finish_variation * 0.35 - exposed * 0.18 + art_signal.g * 0.64, 0.05, 1.0);
	NORMAL_MAP = tri_n(opos, n, detail_scale).rgb;
	NORMAL_MAP_DEPTH = clamp(normal_depth + art_signal.b*0.22,0.0,0.75) * (1.0 + rmask * 0.45);
	ROUGHNESS = clamp(ROUGHNESS-0.09*relief,0.05,1.0);
	AO = 1.0 - line * 0.7;
	AO_LIGHT_AFFECT = 0.4;
}
