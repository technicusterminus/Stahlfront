shader_type spatial;
global uniform float world_size;
global uniform float wetness;
#include "res://shaders/track_ruts.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D stone_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D slate_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 cliff_tint = vec3(0.218,0.187,0.148);
uniform bool sedimentary = false;
uniform sampler2D soil_tex : repeat_enable, filter_linear_mipmap;
// Von oben gerenderte Bodendecke, Kacheln zu 2,4 m (tools/blender/make_ground.py)
uniform sampler2D turf_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D turf_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D litter_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D earth_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D disturbance : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D ground_scars : hint_default_transparent, filter_linear, repeat_disable;
uniform vec2 crater_shape;
#include "res://shaders/furrow.gdshaderinc"
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform float map_size = 240.0;
uniform sampler2D occ_tex : filter_linear, repeat_disable;
uniform sampler2D zone_tex : filter_linear, repeat_disable;
uniform sampler2D runoff_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D ground_detail : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float snow_y = 999.0;
uniform vec3 bio_a = vec3(-1.0);
uniform vec3 bio_b = vec3(-1.0);
uniform int surface_kind = 0;
uniform sampler2D landmark_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 crater_center;

varying vec3 wpos;
float fog_at(vec2 uv) {
	// Vier bilineare Proben mit 0,4 Texel Abstand glätten die Sichtgrenze.
	vec2 px = vec2(0.8 / world_size);
	vec2 a = (texture(fog_tex, uv + px).rg + texture(fog_tex, uv - px).rg
		+ texture(fog_tex, uv + vec2(px.x, -px.y)).rg + texture(fog_tex, uv + vec2(-px.x, px.y)).rg) * 0.25;
	return mix(mix(0.0, 0.38, a.g), 1.0, smoothstep(0.15, 0.85, a.r));
}
varying vec3 wnrm;
varying vec4 channel;

// Struktur einer Bodentextur als Verhältnis zu ihrem Mittelwert: Der Farbton bleibt beim Biom.
// Zweite, gedrehte und größere Lage gegen sichtbare Wiederholung und für die Spielhöhe.
const mat2 TURN = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));
vec3 cover(sampler2D tex, vec2 xz) {
	vec3 mean = textureLod(tex, vec2(0.5), 10.0).rgb;
	vec3 near = texture(tex, xz * 0.4167).rgb / mean;
	vec3 wide = texture(tex, TURN * xz * 0.121).rgb / mean;
	return near * mix(vec3(1.0), wide, 0.62);
}

// Kleine Splitter zwischen den 3D-Steinen. Die beiden Maßstäbe und die
// versetzten Mittelpunkte lassen schmale, lückenhafte Geröllzungen zu.
vec3 fleck(vec2 p) {
	vec3 h = fract(floor(p).xyx*vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	h = fract((h.xxy+h.yzz)*h.zyx);
	vec2 d = fract(p)-0.5+(h.xy-0.5)*0.46;
	d.y += d.x*(h.y-0.5)*0.81;
	d.x *= 0.73+0.74*h.x;
	float r = length(d)/(0.047+0.16*h.z);
	float body = 1.0-smoothstep(0.62,1.0,r);
	float contour = 1.0-smoothstep(0.79,1.36,r);
	return vec3(body,contour,body*(0.62+h.y*0.91));
}

void vertex() {
	channel = vec4(0.0);
	if (fine_surface) {
		vec2 p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz + 0.5*world_size;
		vec4 base = base_triangle(p);
		channel = furrow_at(p);
		VERTEX.y = max(min(-0.6,base.r), base.r-channel.x+channel.y);
		NORMAL = vec3(base.g,sqrt(max(0.0,1.0-dot(base.gb,base.gb))),base.b);
		COLOR.r = base.a;
	} else {
		vec2 cut = textureLod(ground_scars, UV, 0.0).rg;
		if (VERTEX.y > -0.6) {
			VERTEX.y = max(-0.6,VERTEX.y+dot(cut,crater_shape));
		}
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}

void fragment() {
	float outside = max(abs(wpos.x),abs(wpos.z))-0.5*world_size;
	if (outside<=0.0 && !fine_surface && furrow_grid.z>0.0 && textureLod(fine_cells,wpos.xz/world_size+0.5,0.0).r>0.5) {
		discard;
	}
	float haze = smoothstep(0.0,58.0,outside);
	float inland = 1.0-smoothstep(0.0,5.0,outside);
	float n1 = texture(noise_tex, wpos.xz * 0.018).r;
	float n2 = texture(noise_tex, wpos.xz * 0.13 + vec2(0.37, 0.11)).r;
	float n3 = texture(noise_tex, wpos.xz * 0.6).r;
	vec4 zn = texture(zone_tex, wpos.xz / world_size + 0.5);
	vec3 ga = bio_a.r < 0.0 ? vec3(0.10, 0.17, 0.05) : bio_a;
	vec3 gb = bio_b.r < 0.0 ? vec3(0.24, 0.30, 0.10) : bio_b;
	// Große zusammenhängende Wiesen, feine Variation nur innerhalb der Flächen.
	float meadow = texture(noise_tex, mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*wpos.xz*0.005).r;
	vec3 grass = mix(ga, gb, smoothstep(0.18,0.83,meadow*0.55+n2*0.45));
	vec3 dirt = mix(vec3(0.135,0.097,0.066),vec3(0.31,0.228,0.138),n2);
	// Vegetationszonen: trockene Steppe, Heide/Moor, Waldboden, Fels
	grass = mix(grass, mix(vec3(0.21,0.205,0.077), vec3(0.39,0.34,0.14), n2), zn.r * 0.76);
	grass = mix(grass, mix(vec3(0.071,0.109,0.065), vec3(0.16,0.195,0.095), n2), zn.g * 0.78);
	grass = mix(grass, mix(vec3(0.045, 0.10, 0.04), vec3(0.10, 0.17, 0.06), n2), zn.b * 0.9);
	dirt = mix(dirt, mix(vec3(0.26,0.195,0.11), vec3(0.41,0.34,0.20), n2), zn.r * 0.65);
	dirt = mix(dirt, vec3(0.15, 0.11, 0.09), zn.g * 0.6);
	vec3 rock = mix(vec3(0.15, 0.14, 0.13), vec3(0.27, 0.26, 0.24), n2 * 0.7 + n3 * 0.3);
	vec3 sand = mix(vec3(0.22,0.20,0.155),vec3(0.44,0.39,0.255),n2);
	vec3 normal = normalize(wnrm);
	float slope = 1.0 - normal.y;
	// Gestein von drei Seiten projizieren, damit Klippen nicht verschmieren.
	vec3 w = pow(abs(normal), vec3(4.0));
	w /= max(w.x+w.y+w.z, 0.001);
	vec3 p = wpos * vec3(0.16, 0.22, 0.16);
	float granite = dot(w, vec3(texture(stone_tex,p.zy).g, texture(stone_tex,p.xz).g, texture(stone_tex,p.xy).g));
	float fault = texture(noise_tex, vec2((wpos.x+wpos.z)*0.053,wpos.y*0.06)).r;
	float shelf = wpos.y * 0.76 + dot(wpos.xz, vec2(0.11,0.063)) + n2*0.91 + granite * 0.25 + fault*2.4;
	float seam = smoothstep(0.67, 1.0, cos(shelf*4.2)) * smoothstep(0.16,0.65,fault);
	rock *= (0.23 + granite*1.48) * (1.0 - 0.29 * seam) * mix(vec3(0.75,0.81,0.9), vec3(1.09,0.99,0.86), n1);
	float grit = texture(soil_tex,wpos.xz*0.32 + n2*0.075).g;
	float exposed = smoothstep(0.43,0.77,n1*0.48+meadow*0.36+n2*0.16+(grit-0.4)*0.10+zn.r*0.08-zn.b*0.09);
	float transition = (granite-0.5)*0.20+(grit-0.5)*0.13+(n2-0.5)*0.19;
	float cliff = smoothstep(0.024,0.25,slope+zn.a*0.12+transition);
	vec3 turf = cover(turf_tex, wpos.xz);
	vec3 earth = cover(earth_tex, wpos.xz);
	// Halme stehen über der Erde: der Übergang franst entlang der Struktur aus.
	exposed = smoothstep(0.22, 0.78, exposed + (0.9 - turf.g) * 0.30 * (1.0 - abs(exposed * 2.0 - 1.0)));
	grass *= mix(vec3(turf.g), turf, 0.65);
	// Laub und Nadeln im Waldboden
	float woods = smoothstep(0.42, 0.95, zn.b * 0.75 + (n2 - 0.5) * 1.1 + (n1 - 0.5) * 0.7) * 0.8;
	vec2 cell = wpos.xz+0.5*world_size+0.5+vec2(n2-0.5,n3-0.5)*1.3;
	vec3 catchment = texture(runoff_tex,cell/(world_size+1.0)).rgb*inland;
	vec4 detail = texture(ground_detail,wpos.xz/world_size+0.5)*inland;
	float canopy = smoothstep(0.04,0.87,catchment.g+0.37*(grit-0.5))*(1.0-cliff);
	woods = max(woods,canopy*0.94);
	exposed *= 1.0-0.69*canopy;
	vec3 litter = texture(litter_tex, TURN*wpos.xz*0.33).rgb;
	float moss_patch = smoothstep(0.43,0.75,0.38*n1+0.31*n2+0.29*meadow+0.06*n3+catchment.r*0.21);
	float mulch = smoothstep(0.22,0.73,0.54*grit+0.35*n3+0.21*n1);
	vec3 humus = mix(vec3(0.047,0.028,0.015),vec3(0.155,0.088,0.037),mulch);
	vec3 mossy = mix(vec3(0.041,0.066,0.019),vec3(0.13,0.165,0.043),n3)*turf.g;
	float moss_cover = moss_patch*(sedimentary ? 0.12 : 0.88);
	vec3 duff = mix(humus*earth.g,mossy,moss_cover);
	litter = mix(litter,mix(duff,litter*vec3(1.15,0.87,0.66),0.49+0.31*mulch),canopy);
	grass = mix(grass, litter * mix(vec3(1.0), grass * 8.0, 0.35), woods);
	vec3 col = mix(grass * (0.84 + 0.22*n3), dirt * mix(vec3(earth.g), earth, 0.6) * 1.07, exposed);
	// Zusammenhängende trockene Flecken, kühler Schatten in Felsspalten.
	float drought = smoothstep(0.51,0.72,0.58*n1+0.29*meadow+0.13*n2);
	col *= mix(vec3(0.89,0.97,0.92),vec3(1.23,1.02,0.78),drought*(1.0-wetness));
	float strata = wpos.y*1.8 + dot(wpos.xz,vec2(0.24,-0.09)) + n2*1.8 + granite;
	float fissure = smoothstep(0.72,0.99,sin(strata)) * smoothstep(0.23,0.62,n1+0.24*n3);
	rock *= mix(vec3(0.63,0.73,0.88),vec3(1.08,1.01,0.89),smoothstep(0.26,0.71,n1));
	rock *= 1.0 - 0.36*fissure;
	col = mix(col, rock, cliff);
	col = mix(col, rock * 1.12, zn.a * 0.5);
	float beach = smoothstep(-0.28,1.62 + (n2-0.5)*1.25,wpos.y);
	col = mix(mix(sand,rock,smoothstep(0.33,0.62,grit)*0.62),col,beach);
	float wall = smoothstep(0.075,0.34,slope+transition*0.56);
	float slate = 0.5;
	float cleft = 0.0;
	float ledge = 0.0;
	float runoff = catchment.r;
	if (wall>0.0) {
		// In der Wand verlaufen zwei Kluftsysteme schräg zueinander.
		// Auf senkrechten Flächen bleiben die Texturen in echten Metern lesbar.
		vec3 cut = wpos*vec3(0.137,0.196,0.137);
		cut.y += dot(cut.xz,sedimentary ? vec2(0.077,-0.053) : vec2(-0.31,0.58))+0.27*fault;
		float sx = texture(slate_tex,cut.zy).r;
		float sz = texture(slate_tex,cut.xy).r;
		slate = mix(sz,sx,w.x/max(0.001,w.x+w.z));
		vec2 face = wpos.xz+vec2(-0.22,0.17)*wpos.y;
		float flutes = texture(noise_tex,face*0.051+0.026*vec2(slate,granite)).r;
		float split = abs(flutes-0.51+0.062*(slate-0.5));
		cleft = (1.0-smoothstep(0.004,0.043,split))*smoothstep(0.26,0.59,n2+slate*0.24);
		float bed = cut.y*(sedimentary ? 14.0 : 7.3)+2.24*slate+1.22*granite;
		ledge = smoothstep(0.55,0.99,cos(bed))*(0.37+0.63*fault);
		float strata_light = smoothstep(0.25,0.73,slate*0.53+flutes*0.47);
		vec3 cold = sedimentary ? vec3(0.61,0.47,0.47) : vec3(0.41,0.54,0.74);
		vec3 warm = sedimentary ? vec3(1.34,1.17,0.92) : vec3(1.16,1.12,1.04);
		vec3 mineral = cliff_tint*mix(cold,warm,strata_light);
		vec3 bedrock = mineral*(0.42+granite*0.63+slate*0.54);
		bedrock *= 1.0-0.52*cleft-(sedimentary ? 0.35 : 0.17)*ledge;
		bedrock *= 1.0+0.24*smoothstep(0.69,0.94,slate+0.17*granite);
		// Humus und Flechten bleiben in geschützten Bändern am Hang haften.
		float moss = smoothstep(0.34,0.86,normal.y)*smoothstep(0.49,0.76,n1*0.38+n2*0.37+slate*0.25);
		if (!sedimentary && surface_kind!=2) {
			bedrock = mix(bedrock,vec3(0.078,0.108,0.041)*(0.54+grit),0.64*moss);
		}
		col = mix(col,bedrock,wall);
	}
	float waterline = 1.0-smoothstep(-0.53,0.1,wpos.y+(grit-0.5)*0.29);
	float drain = smoothstep(0.11,0.83,runoff+(n3-0.5)*0.22)*cliff;
	float talus = smoothstep(0.025,0.59,max(catchment.b,detail.b)+0.44*(grit-0.5)+0.28*(n2-0.5))*(1.0-wall);
	vec3 gravel = mix(rock,cliff_tint,0.73)*(0.31+grit*1.22+n3*0.42);
	col = mix(col,gravel,talus*0.84);
	col *= 1.0-drain*(0.29+0.19*wetness);
	col *= mix(vec3(1.0),vec3(0.37,0.45,0.48),waterline);
	col *= mix(0.70,1.0,COLOR.r) * (0.88 + meadow*0.23);
	// Ein Feldweg hat eine unregelmäßige Grasnarbe zwischen den Radspuren.
	float profile = detail.r+(n3-0.5)*0.092+(grit-0.5)*0.125+(n2-0.5)*0.069;
	float way = smoothstep(0.045,0.42,profile)*(1.0-smoothstep(0.09,0.28,slope))*smoothstep(-0.2,0.53,wpos.y);
	float wheels = 1.0-smoothstep(0.054,0.21,abs(profile-0.56));
	float island = smoothstep(0.68,0.98,profile)*smoothstep(0.22,0.68,n1*0.58+n2*0.51);
	vec3 track_soil = mix(vec3(0.18,0.108,0.058),vec3(0.395,0.282,0.153),n2);
	if (sedimentary) {
		track_soil *= vec3(1.19,0.88,0.73);
	}
	track_soil *= (0.46+0.54*earth.g)*(0.72+grit*0.64);
	track_soil = mix(track_soil,gravel*1.38,0.38*smoothstep(0.49,0.77,grit+0.19*n3));
	track_soil *= 1.0-wheels*(0.22+0.24*wetness);
	col = mix(col,track_soil,way*(0.9-0.77*island));
	col *= 1.0-0.53*detail.a;
	// Schneegrenze: ab snow_y Schnee, an Steilhaengen blankes Gestein
	float drift = 0.13*ledge*inland+0.19*runoff+0.18*(slate-0.5)+0.23*(n3-0.5)-0.055*normal.x;
	drift += (n1-0.5)*0.43+(meadow-0.5)*0.26;
	float snow = smoothstep(snow_y-0.32,snow_y+2.35,wpos.y+(n2-0.5)*2.65+(grit-0.5)*1.3);
	snow *= 1.0-smoothstep(0.13,0.47,slope-drift+0.095*haze);
	vec3 crust = mix(vec3(0.40,0.51,0.66),vec3(0.86,0.89,0.92),smoothstep(0.31,0.91,normal.y+drift));
	col = mix(col,crust*(0.87+0.13*n3),snow);
	col *= 0.93 + 0.14 * n3;
	float rough = mix(0.93,0.37,waterline);
	vec3 glow = vec3(0.0);
	if (surface_kind == 1) {
		float tidal = 1.0 - smoothstep(0.2, 3.0, wpos.y + (n2 - 0.5) * 1.7);
		col = mix(col, texture(landmark_tex, wpos.xz * 0.22).rgb, tidal * 0.75);
	} else if (surface_kind == 2) {
		float radial = distance(wpos.xz, crater_center) + (n2 - 0.5) * 3.0;
		float clinker = 1.0 - smoothstep(24.0, 40.0, radial);
		vec3 basalt = texture(landmark_tex, wpos.xz * 0.18).rgb*w.y
			+ texture(landmark_tex, wpos.zy * 0.18).rgb*w.x
			+ texture(landmark_tex, wpos.xy * 0.18).rgb*w.z;
		float ash = smoothstep(0.25,0.82,n1*0.46+granite*0.54)*clinker;
		basalt = mix(basalt,col*vec3(0.64,0.62,0.66),ash*wall*0.67);
		basalt *= 1.0-0.42*cleft*wall;
		col = mix(col, basalt, max(0.26, clinker));
		float pool = (1.0 - smoothstep(3.5, 6.2, radial)) * (1.0 - smoothstep(14.0, 16.5, wpos.y));
		float veins = smoothstep(0.38, 0.67, n2 * 0.7 + n3 * 0.3 + 0.08 * sin(TIME * 1.25 + n1 * 18.0));
		col = mix(col, mix(vec3(0.14, 0.018, 0.008), vec3(0.6, 0.08, 0.01), veins), pool);
		glow = mix(vec3(0.25, 0.025, 0.005), vec3(1.8, 0.36, 0.035), veins) * pool;
		float bounce = (1.0-smoothstep(4.0,12.0,radial))*(1.0-pool);
		glow += vec3(0.29,0.044,0.006)*bounce*(0.39+0.61*granite);
	}

	// Basisboden je Fraktion (aus der Belegungs-Textur, Rand mit Rauschen aufgebrochen)
	vec4 base = texture(occ_tex, wpos.xz / world_size + 0.5)*inland;
	float edge = (n2 - 0.5) * 0.35 + (n3 - 0.5) * 0.15;
	float mw = smoothstep(0.18, 0.72, base.r + edge);
	float mr = smoothstep(0.16, 0.78, base.g + edge);
	float ms = smoothstep(0.06, 0.91, base.b + edge);
	// Westbund: helle Betonplatten 2 m mit Fugen
	vec2 tw = abs(fract(wpos.xz / 2.0) - 0.5);
	float jw = smoothstep(0.475, 0.49, max(tw.x, tw.y));
	vec2 slab = floor(wpos.xz/2.0);
	float patch = fract(dot(slab,vec2(0.321,0.947))+slab.x*slab.y*0.073);
	float aggregate = 0.68 + 0.36*grit + 0.19*n2 + 0.13*(patch-0.5);
	vec3 cw = vec3(0.212,0.239,0.254)*aggregate*(1.0-jw*0.44);
	float paint = smoothstep(0.27,0.52,grit*0.48+n3*0.52);
	float perimeter = 1.0-smoothstep(0.024,0.064,abs(base.r-0.80));
	cw = mix(cw,vec3(0.78,0.54,0.16),perimeter*paint*0.67);
	// Rote Allianz: grobe Platten 4 m, Risse, Ölflecken
	vec2 tr = abs(fract(wpos.xz / 4.0 + 0.5) - 0.5);
	float jr = smoothstep(0.47, 0.49, max(tr.x, tr.y));
	float crack = 1.0-smoothstep(0.0,0.006,abs(n3-0.5));
	vec3 cr = vec3(0.26,0.224,0.184)*aggregate*(1.0-jr*0.44)*(1.0-crack*0.35);
	cr = mix(cr, vec3(0.084,0.071,0.06), smoothstep(0.51,0.78,n1*0.64+n3*0.36)*0.8);
	// Schattenfront: festgefahrene Erde mit Reifenspuren
	float tracks = smoothstep(0.75, 0.95, sin(wpos.x * 1.7 + n1 * 8.0)) * 0.5 + smoothstep(0.75, 0.95, sin(wpos.z * 1.7 + n2 * 8.0)) * 0.5;
	vec3 cs = mix(vec3(0.18,0.113,0.062),vec3(0.36,0.257,0.145),n2)*aggregate*(1.0-tracks*0.29);
	col = mix(col, cw, mw);
	col = mix(col, cr, mr * (1.0 - mw));
	col = mix(col, cs, ms * (1.0 - mw) * (1.0 - mr));
	// Abrieb am Übergang zum gewachsenen Boden und Schatten an den Fundamenten.
	float apron = max(mw,max(mr,ms));
	col *= 1.0-0.27*apron*(1.0-apron)*4.0-0.28*smoothstep(0.08,0.76,base.a);
	rough = mix(rough, 0.78, max(mw, mr));

	// Nasser Uferstreifen: dunklerer, glatter Sand unmittelbar an der Wasserlinie
	float wet_band = 1.0 - smoothstep(-0.7, 0.55 + (n2 - 0.5) * 0.5, wpos.y);
	col = mix(col, col * vec3(0.52, 0.5, 0.48), wet_band * 0.85);
	rough = mix(rough, 0.3, wet_band * 0.75);
	col *= 1.0 - 0.18 * wetness;
	rough = mix(rough, 0.42, wetness);
	float puddle = wetness * smoothstep(0.64, 0.78, n2 + grit*0.12 + 0.11*way*wheels) * (1.0-smoothstep(0.0,0.04,slope)) * (1.0-snow);
	rough = mix(rough,0.16,puddle);
	col = mix(col, col*vec3(0.56,0.64,0.72),puddle);
	// Feiner Schotter im offenen Boden, abgeriebene Kanten an den Platten.
	float near_mask = 1.0-smoothstep(24.0,76.0,length(VERTEX));
	float soil = (1.0-max(mw,mr))*(1.0-snow)*(1.0-cliff)*(1.0-wet_band);
	float chips = smoothstep(0.45,0.65,grit+0.25*(n3-0.5))*near_mask;
	float pebbles = chips*soil*(0.25+0.75*max(exposed,ms));
	col = mix(col,rock*1.45,pebbles*0.68);
	float grit_patch = max(talus,way*0.46*(1.0-wheels))*soil*near_mask*(1.0-puddle);
	float chip_height = 0.0;
	if (grit_patch>0.01) {
		vec2 layer = wpos.xz+vec2(n2,n3)*0.096;
		vec3 bits = max(fleck(layer*3.94),fleck(TURN*layer*7.7)*0.75)*grit_patch;
		vec3 mineral = mix(cliff_tint,rock,0.36)*(1.0-wetness*0.32);
		col *= 1.0-0.53*bits.g;
		col = mix(col,mineral*(0.78+0.66*bits.b),bits.r);
		chip_height = 0.024*bits.r-0.004*bits.g;
	}
	float joint = max(mw*jw,mr*jr);
	float bevel = max(mw*smoothstep(0.45,0.475,max(tw.x,tw.y)),mr*smoothstep(0.45,0.47,max(tr.x,tr.y)));
	col *= 1.0 + near_mask*(bevel-joint)*(0.06+chips*0.17);
	vec2 impact = texture(disturbance, wpos.xz/world_size+0.5).rg;
	// Korn bricht den Umriss der Auswurfdecke auf, auch auf Schnee und Platten.
	vec4 damage = texture(ground_scars, wpos.xz/world_size+0.5);
	float torn = smoothstep(0.08,0.78,damage.a*(0.62+grit+n3*0.37));
	float soot = smoothstep(0.07,0.83,damage.b*(0.61+grit*0.7+n3*0.48));
	float berm = damage.g * (1.0-damage.r);
	vec3 spoil = mix(vec3(0.068,0.042,0.027),vec3(0.245,0.157,0.085),n3)*mix(earth,vec3(1.0),0.22);
	col = mix(col,spoil*(0.52+1.35*grit),torn);
	vec3 charcoal = mix(vec3(0.013,0.009,0.008),vec3(0.088,0.077,0.068),grit*n2*1.6);
	// Ein Saum aus vertrockneten Halmen und helle Aschenester am Brandherd.
	float fire = damage.b*(1.0-torn);
	float straw = smoothstep(0.025,0.29,fire)*(1.0-smoothstep(0.32,0.72,fire));
	col = mix(col,spoil*vec3(1.19,0.94,0.54),straw);
	float flakes = smoothstep(0.56,0.78,0.45*n2+0.32*n3+0.23*grit);
	charcoal += vec3(0.185,0.172,0.153)*flakes*fire;
	col = mix(col,charcoal*(0.60+n3)*(1.0-0.34*damage.r),soot);
	col = mix(col,spoil*(0.80+grit*1.47),berm);
	float scar = impact.r;
	float rim = smoothstep(0.045,0.20,scar)*(1.0-smoothstep(0.21,0.43,scar));
	float pit = smoothstep(0.20,0.88,scar);
	col = mix(col,vec3(0.185,0.112,0.058)*(0.55+grit*1.9),rim*(0.52+0.35*n3));
	col = mix(col, vec3(0.045, 0.031, 0.022) * (0.3 + grit * 1.8), smoothstep(0.0,0.85,scar*(0.62 + n3)));
	col *= 1.0+impact.g*0.17;
	rough = mix(rough,0.94,max(max(pit,soot),torn)*(1.0-wetness));
	// Ein Profil pro Kette. Die Wegphase folgt der Kurve, auch wenn
	// die innere und äußere Kette verschieden lange Strecken abrollen.
	vec4 rut = rut_at(wpos.xz);
	float imprint = 0.0;
	float furrow = 0.0;
	float pixel_span = length(fwidth(wpos.xz));
	if (rut.r > 0.012) {
		vec2 cycle = rut.ba*2.0-rut.rr;
		float pressure = clamp(rut.g/rut.r,0.0,1.0);
		// Feuchte Brocken brechen unregelmäßig aus der Spurkante.
		float clod = textureLod(noise_tex,wpos.xz*1.95,0.0).r-0.5;
		clod *= 1.0-smoothstep(0.06,0.19,pixel_span);
		float edge = rut.r * (0.66+0.42*grit+0.31*n3+0.72*clod);
		edge += (0.064*clod+0.032*(n3-0.5))*smoothstep(0.012,0.07,rut.r);
		float bed = smoothstep(0.17,0.52,edge);
		float bank = smoothstep(0.02,0.19,edge)*(1.0-bed);
		float phase = atan(cycle.y,cycle.x+0.00001)*6.0;
		float ribs = smoothstep(-0.45,0.62,cos(phase + 1.7*edge + 1.3*grit + 0.63*clod));
		ribs = mix(ribs,0.5,smoothstep(0.047,0.18,pixel_span));
		float depth = 0.30+0.70*pressure;
		imprint = (bed+bank*0.86)*(0.72+0.28*pressure);
		vec3 clay = vec3(0.158,0.091,0.043)*(0.52+grit+0.32*n3+0.39*clod)*mix(earth,vec3(1.0),0.38);
		vec3 groove = clay*(0.78-0.39*pressure)*(0.42+0.96*ribs);
		clay = mix(clay,vec3(0.65,0.68,0.72),snow);
		groove = mix(groove,vec3(0.45,0.50,0.57)*(0.8+0.32*ribs),snow);
		col = mix(col,mix(clay*(1.09+0.43*n3+0.48*clod),groove,bed),imprint);
		rough = mix(rough,mix(0.92,0.23,wetness*depth*bed*(1.0-ribs*0.56)),imprint);
		furrow = depth*((0.048+0.045*clod)*bank - bed*(0.108-0.027*ribs))*(0.86+0.33*grit);
	}
	float vis = fog_at(wpos.xz / world_size + 0.5);
	// Nur tiefere Stellen werden überspült. Zwischen den Abdrücken
	// bricht sich das Himmelslicht auf kleinen vom Regen bewegten Wellen.
	float margin = smoothstep(0.001,0.048,channel.x)*(1.0-imprint);
	col = mix(col,vec3(0.093,0.054,0.031)*(0.62+grit+0.3*n3)*mix(earth,vec3(1.0),0.45),margin);
	float pool = smoothstep(0.002,0.018,channel.y+0.009*(grit+n3-0.85)*smoothstep(0.0,0.012,channel.y));
	vec2 ripple = vec2(0.0);
	float ring = 0.0;
	if (pool>0.0) {
		float t = furrow_weather.x;
		vec2 drops = wpos.xz*3.7;
		float seed = fract(sin(dot(floor(drops),vec2(23.1,83.5)))*4511.0);
		vec2 d = fract(drops)-vec2(0.5)+0.26*(vec2(seed,fract(3.21*seed))-0.5);
		float life = fract(t*1.61+seed);
		float dist = length(d);
		float wave = dist-0.37*life;
		ring = (1.0-smoothstep(0.01,0.05,abs(wave)))*(1.0-life)*wetness*near_mask
			*smoothstep(0.04,0.19,life)*(0.27+0.73*seed);
		// Lokale Strömung verschiebt zwei überblendete Wellenfelder. Die
		// Phase bleibt kurz, damit Kurven auch nach langer Spielzeit lesbar sind.
		vec2 current = channel.zw;
		float phase = fract(t*0.87);
		vec2 a = wpos.xz-current*phase;
		vec2 b = wpos.xz-current*fract(phase+0.5);
		float blend = abs(phase*2.0-1.0);
		vec2 wind = vec2(0.05,0.15)*t;
		ripple.x = mix(textureLod(noise_tex,a*0.86+wind,0.0).r,textureLod(noise_tex,b*0.86+wind,0.0).r,blend)-0.5;
		ripple.y = mix(textureLod(noise_tex,a.yx*0.61-wind,0.0).r,textureLod(noise_tex,b.yx*0.61-wind,0.0).r,blend)-0.5;
		ripple *= 1.0+min(1.0,length(current))*0.9;
		ripple += ring*sign(wave)*d/max(dist,0.001);
		float sky = clamp(pow(1.0-max(0.0,dot(NORMAL,VIEW)),2.0)+0.42*ripple.x+0.19*ripple.y,0.0,1.0);
		vec3 silt = mix(col*vec3(0.62,0.56,0.37),vec3(0.032,0.023,0.013),smoothstep(0.005,0.12,channel.y));
		vec3 reflected = mix(vec3(0.09,0.13,0.16),vec3(0.51,0.66,0.78),sky);
		float glint = min(1.0,length(current))*smoothstep(0.13,0.60,ripple.x+ripple.y);
		col = mix(col,mix(silt,reflected,0.21+0.62*sky)+vec3(0.115,0.14,0.16)*(ring+glint),pool);
		rough = mix(rough,0.16+0.07*wetness,pool);
	}
	// Hinter dem Kartenrand sinkt der Kontrast mit der Entfernung.
	col = mix(col,vec3(0.295,0.359,0.425)*(0.78+0.18*normal.y),0.61*haze);
	ALBEDO = col * vis;
	EMISSION = (glow + haze * vec3(0.028,0.035,0.048)) * vis;
	ROUGHNESS = rough;
	SPECULAR = (0.25+0.38*pool)*vis;
	// Das Geländegitter hat keine Tangenten. Das Relief im Sichtraum ableiten.
	float relief = mix(grit*0.015, granite*0.036-seam*0.044, cliff) * (1.0-snow*0.8) * (1.0-puddle) * (1.0-max(mw,mr));
	relief += (pebbles*0.018-joint*0.012*near_mask)*(1.0-puddle)+chip_height*(1.0-torn);
	relief += (rim*(0.08+grit*0.075)-pit*0.26)*(1.0-torn);
	relief += berm*(0.16+grit*0.071) - damage.r*0.42 + torn*(grit*0.026+n3*0.029);
	relief -= fissure*cliff*0.065;
	relief += wall*((slate-0.5)*0.067-0.046*cleft-0.042*ledge)*(1.0-0.78*snow);
	relief += (talus*(grit-0.35)*0.046-drain*0.084)*(1.0-apron)*(1.0-snow);
	relief += (canopy*(0.005*mulch+0.019*moss_cover)-way*(0.038*wheels+0.015*grit))*soil*(1.0-apron)*(1.0-torn);
	relief += furrow*(1.0-0.66*smoothstep(0.0,0.05,channel.x));
	relief = relief*(1.0-0.96*pool) - channel.x + channel.y;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r = cross(dy,NORMAL);
	vec3 s = cross(NORMAL,dx);
	float det = dot(dx,r);
	vec3 gradient = r*dFdx(relief) + s*dFdy(relief);
	vec3 tilt = gradient * sign(det) / max(abs(det),0.00001);
	// Kurze, steile Klüfte werfen sonst einzelne schwarze Bildpunkte.
	tilt *= inversesqrt(1.0+wall*dot(tilt,tilt)*0.71);
	NORMAL = normalize(NORMAL - tilt);
	// Feinrelief der Bodendecke, von oben projiziert (Bildachse v zeigt nach +z).
	float open = soil * beach * (1.0 - max(pit,soot)) * (1.0 - puddle) * (1.0 - imprint);
	vec2 earth_bump = texture(earth_n,wpos.xz*0.4167).rg;
	vec2 bump = mix(texture(turf_n, wpos.xz * 0.4167).rg, earth_bump, exposed) * 2.0 - 1.0;
	vec2 under = (texture(litter_n, TURN * wpos.xz * 0.33).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * TURN;
	bump = mix(bump * vec2(1.0, -1.0), under, woods * (1.0 - exposed)) * open * (1.0 - max(max(mw, mr), ms));
	bump = mix(bump,(earth_bump*2.0-1.0)*vec2(1.0,-1.0)*open,way*(1.0-island)*(1.0-apron));
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(bump.x, 0.0, bump.y) * 0.75);
	vec3 water_normal = mat3(VIEW_MATRIX)*normalize(vec3(ripple.x*0.20,1.0,ripple.y*0.20));
	NORMAL = normalize(mix(NORMAL,water_normal,pool));
}
